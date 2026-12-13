"""Service layer for Onboarding status and multi-step submission."""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.activity import UserActivityProfile, UserActivityProfileSport
from app.models.analytics import WeightMeasurement
from app.models.base import utc_now
from app.models.domain_values import (
    ACTIVITY_LEVELS,
    BIOLOGICAL_SEXES,
    DEFAULT_WEIGHT_LOSS_STRATEGY,
    GOAL_PACES,
    LANGUAGE_CODES,
    PRIMARY_GOALS,
    THEME_MODES,
    THEME_PALETTES,
    WEIGHT_LOSS_STRATEGIES,
)
from app.models.user_profile import BodyMeasurement, FitnessGoal, UserProfile
from app.schemas.activity_profile import (
    ActivityProfileRequest,
    ActivityProfileResponse,
)
from app.schemas.body_measurement import BodyMeasurementResponse
from app.schemas.fitness_goal import FitnessGoalResponse
from app.schemas.onboarding import (
    OnboardingStatusResponse,
    OnboardingSubmitRequest,
)
from app.schemas.profile import ProfileResponse
from app.services.profile_service import (
    get_activity_profile,
    get_or_create_profile,
)

logger = logging.getLogger(__name__)

# Fixed deterministic UUIDv5 namespace for CALORI onboarding baseline measurements.
CALORI_ONBOARDING_MEASUREMENT_NAMESPACE = uuid.UUID(
    "7a54b3d8-3e4b-4b2a-9e1f-8c3b2a1d0e5f"
)


def get_deterministic_baseline_measurement_id(user_id: uuid.UUID) -> uuid.UUID:
    """Return the deterministic UUIDv5 baseline BodyMeasurement ID for a user."""
    return uuid.uuid5(
        CALORI_ONBOARDING_MEASUREMENT_NAMESPACE,
        f"calori:user:{user_id}:baseline_measurement",
    )


def _normalize_utc(dt: datetime) -> datetime:
    """Normalize a datetime to timezone-aware UTC for cross-dialect equality checks."""
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


async def get_onboarding_status(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> OnboardingStatusResponse:
    """Check the onboarding status and completeness of required domain records."""
    stmt_profile = select(UserProfile).where(UserProfile.id == user_id)
    profile = await session.scalar(stmt_profile)

    stmt_measurement = (
        select(BodyMeasurement.id)
        .where(BodyMeasurement.user_id == user_id)
        .limit(1)
    )
    measurement_id = await session.scalar(stmt_measurement)

    stmt_goal = select(FitnessGoal).where(FitnessGoal.user_id == user_id)
    goal = await session.scalar(stmt_goal)

    activity_profile = await get_activity_profile(session, user_id)

    has_profile = profile is not None and bool(profile.display_name and profile.birth_year)
    has_measurements = measurement_id is not None
    has_fitness_goals = goal is not None
    has_activity_profile = activity_profile is not None
    is_completed = bool(profile and profile.onboarding_completed_at is not None)

    return OnboardingStatusResponse(
        is_completed=is_completed,
        completed_at=profile.onboarding_completed_at if profile else None,
        has_profile=has_profile,
        has_measurements=has_measurements,
        has_fitness_goals=has_fitness_goals,
        has_activity_profile=has_activity_profile,
        initial_measurement_id=profile.initial_measurement_id if profile else None,
        weight_loss_strategy=goal.weight_loss_strategy if goal else None,
        activity_profile=(
            ActivityProfileResponse.model_validate(activity_profile)
            if activity_profile
            else None
        ),
    )


async def _resolve_or_create_baseline_measurement(
    session: AsyncSession,
    profile: UserProfile,
    user_id: uuid.UUID,
    data: OnboardingSubmitRequest,
    was_previously_completed: bool,
    now: datetime,
) -> BodyMeasurement:
    """Resolve or create the user's onboarding baseline BodyMeasurement safely.

    Hierarchy (Architecture Report v2.2.1 §2):
    - Tier 1: Explicit ``profile.initial_measurement_id`` owned by ``user_id``.
    - Tier 2: Deterministic UUIDv5 record owned by ``user_id``.
    - Zero-measurements fast path: Insert deterministic UUIDv5 baseline.
    - Tier 3: Strict legacy fingerprint (``was_previously_completed`` AND exact microsecond
      + weight match with a ``WeightMeasurement(source='onboarding')`` row, unique match).
    - D3 Option A (ambiguous legacy or pre-onboarding manual measurements): Never overwrite
      or delete any existing measurement; insert a new deterministic UUIDv5 baseline and link it.
    """
    target: BodyMeasurement | None = None

    # Tier 1: Explicit pointer on UserProfile
    if profile.initial_measurement_id is not None:
        stmt_t1 = select(BodyMeasurement).where(
            BodyMeasurement.id == profile.initial_measurement_id,
            BodyMeasurement.user_id == user_id,
        )
        target = await session.scalar(stmt_t1)

    det_id = get_deterministic_baseline_measurement_id(user_id)

    # Tier 2: Deterministic UUIDv5 record
    if target is None:
        stmt_t2 = select(BodyMeasurement).where(
            BodyMeasurement.id == det_id,
            BodyMeasurement.user_id == user_id,
        )
        target = await session.scalar(stmt_t2)

    if target is not None:
        target.height_cm = data.height_cm
        target.weight_kg = data.current_weight_kg
        target.body_fat_percentage = data.body_fat_percentage
        target.waist_cm = data.waist_cm
        target.hip_cm = data.hip_cm
        target.neck_cm = data.neck_cm
        target.origin = "onboarding"
        target.measured_at = now
        await session.flush()
        profile.initial_measurement_id = target.id
        return target

    # Inspect existing measurements for this user
    all_measurements = list(
        (
            await session.scalars(
                select(BodyMeasurement).where(BodyMeasurement.user_id == user_id)
            )
        ).all()
    )

    # Tier 3: Strict legacy fingerprint when user previously completed onboarding
    if len(all_measurements) > 0 and was_previously_completed:
        onboarding_weights = list(
            (
                await session.scalars(
                    select(WeightMeasurement).where(
                        WeightMeasurement.user_id == user_id,
                        WeightMeasurement.source == "onboarding",
                    )
                )
            ).all()
        )
        matched_candidates: list[BodyMeasurement] = []
        for bm in all_measurements:
            bm_ts = _normalize_utc(bm.measured_at)
            if any(
                _normalize_utc(wm.measured_at) == bm_ts and wm.weight_kg == bm.weight_kg
                for wm in onboarding_weights
            ):
                matched_candidates.append(bm)

        if len(matched_candidates) == 1:
            legacy_target = matched_candidates[0]
            legacy_target.height_cm = data.height_cm
            legacy_target.weight_kg = data.current_weight_kg
            legacy_target.body_fat_percentage = data.body_fat_percentage
            legacy_target.waist_cm = data.waist_cm
            legacy_target.hip_cm = data.hip_cm
            legacy_target.neck_cm = data.neck_cm
            # A13: Set origin='onboarding' on exact single legacy candidate
            legacy_target.origin = "onboarding"
            legacy_target.measured_at = now
            await session.flush()
            profile.initial_measurement_id = legacy_target.id
            return legacy_target

        # D3 Option A: Ambiguous legacy candidates -> touch NO existing row
        logger.warning(
            "onboarding.baseline_resolution=ambiguous_legacy user_id=%s candidate_count=%d",
            user_id,
            len(matched_candidates),
        )

    # Insert deterministic UUIDv5 baseline measurement (Zero measurements, F1 pre-onboarding manual, or D3 Option A)
    new_baseline = BodyMeasurement(
        id=det_id,
        user_id=user_id,
        origin="onboarding",
        measured_at=now,
        height_cm=data.height_cm,
        weight_kg=data.current_weight_kg,
        body_fat_percentage=data.body_fat_percentage,
        waist_cm=data.waist_cm,
        hip_cm=data.hip_cm,
        neck_cm=data.neck_cm,
    )
    session.add(new_baseline)
    await session.flush()
    profile.initial_measurement_id = new_baseline.id
    return new_baseline


async def _upsert_activity_profile(
    session: AsyncSession,
    user_id: uuid.UUID,
    payload: ActivityProfileRequest,
) -> UserActivityProfile:
    """Create or update a user's structured weekly activity profile and child sports."""
    stmt = (
        select(UserActivityProfile)
        .where(UserActivityProfile.user_id == user_id)
        .options(selectinload(UserActivityProfile.other_sports))
    )
    activity_profile = await session.scalar(stmt)

    if activity_profile is None:
        activity_profile = UserActivityProfile(
            user_id=user_id,
            lifestyle_activity_level=payload.lifestyle_activity_level,
            sports_experience_level=payload.sports_experience_level,
            resistance_days_per_week=payload.resistance_days_per_week,
            resistance_minutes_per_session=payload.resistance_minutes_per_session,
            cardio_sessions_per_week=payload.cardio_sessions_per_week,
            cardio_minutes_per_session=payload.cardio_minutes_per_session,
            walking_days_per_week=payload.walking_days_per_week,
            walking_minutes_per_walking_day=payload.walking_minutes_per_walking_day,
        )
        session.add(activity_profile)
        await session.flush()
    else:
        activity_profile.lifestyle_activity_level = payload.lifestyle_activity_level
        activity_profile.sports_experience_level = payload.sports_experience_level
        activity_profile.resistance_days_per_week = payload.resistance_days_per_week
        activity_profile.resistance_minutes_per_session = (
            payload.resistance_minutes_per_session
        )
        activity_profile.cardio_sessions_per_week = payload.cardio_sessions_per_week
        activity_profile.cardio_minutes_per_session = payload.cardio_minutes_per_session
        activity_profile.walking_days_per_week = payload.walking_days_per_week
        activity_profile.walking_minutes_per_walking_day = (
            payload.walking_minutes_per_walking_day
        )
        await session.flush()

    # Full replacement of other_sports preserving stable item IDs (by id or natural key)
    def _sport_natural_key(sport_code: str, custom_label: str | None) -> tuple[str, str | None]:
        if sport_code == "other" and custom_label is not None:
            return (sport_code, custom_label.strip().lower())
        return (sport_code, None)

    existing_sports = list(
        (
            await session.scalars(
                select(UserActivityProfileSport).where(
                    UserActivityProfileSport.activity_profile_id == activity_profile.id,
                    UserActivityProfileSport.user_id == user_id,
                )
            )
        ).all()
    )
    existing_by_id = {s.id: s for s in existing_sports}
    existing_by_key = {_sport_natural_key(s.sport_code, s.custom_label): s for s in existing_sports}

    matched_existing_ids: set[uuid.UUID] = set()
    resolved_pairs: list[tuple[UserActivityProfileSport | None, Any]] = []
    for item in payload.other_sports:
        matched: UserActivityProfileSport | None = None
        if item.id is not None and item.id in existing_by_id:
            matched = existing_by_id[item.id]
        else:
            key = _sport_natural_key(item.sport_code, item.custom_label)
            candidate = existing_by_key.get(key)
            if candidate is not None and candidate.id not in matched_existing_ids:
                matched = candidate
        if matched is not None:
            matched_existing_ids.add(matched.id)
        resolved_pairs.append((matched, item))

    # 1. Remove items not present in incoming payload
    ids_to_delete = set(existing_by_id.keys()) - matched_existing_ids
    if ids_to_delete:
        await session.execute(
            delete(UserActivityProfileSport).where(
                UserActivityProfileSport.activity_profile_id == activity_profile.id,
                UserActivityProfileSport.user_id == user_id,
                UserActivityProfileSport.id.in_(ids_to_delete),
            )
        )
        await session.flush()

    # 2. Update kept items or insert new items
    for matched, item in resolved_pairs:
        if matched is not None:
            matched.sport_code = item.sport_code
            matched.custom_label = item.custom_label
            matched.sessions_per_week = item.sessions_per_week
            matched.minutes_per_session = item.minutes_per_session
        else:
            new_sport = UserActivityProfileSport(
                id=item.id or uuid.uuid4(),
                activity_profile_id=activity_profile.id,
                user_id=user_id,
                sport_code=item.sport_code,
                custom_label=item.custom_label,
                sessions_per_week=item.sessions_per_week,
                minutes_per_session=item.minutes_per_session,
            )
            session.add(new_sport)

    await session.flush()

    # Reload with ordered other_sports relationship
    await session.refresh(activity_profile, attribute_names=["other_sports"])
    return activity_profile


async def submit_onboarding(
    session: AsyncSession,
    user_id: uuid.UUID,
    email: str | None,
    data: OnboardingSubmitRequest,
) -> ProfileResponse:
    """Atomically persist complete onboarding data and mark onboarding completed.

    Idempotent: repeating the submission updates the baseline records without
    overwriting subsequent manual measurements or confirmed macro targets.
    """
    # 0. 18+ Application Eligibility Gate
    current_year = datetime.now(timezone.utc).year
    if (current_year - data.birth_year) < 18:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="CALORI is strictly available to users aged 18 and older.",
        )

    # 1. Validate domain values against canonical constraints
    if data.biological_sex and data.biological_sex not in BIOLOGICAL_SEXES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid biological_sex '{data.biological_sex}'. Must be one of: {list(BIOLOGICAL_SEXES)} or null.",
        )

    if data.primary_goal not in PRIMARY_GOALS:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid primary_goal '{data.primary_goal}'. Must be one of: {list(PRIMARY_GOALS)}.",
        )

    if data.activity_level is not None and data.activity_level not in ACTIVITY_LEVELS:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid activity_level '{data.activity_level}'. Must be one of: {list(ACTIVITY_LEVELS)}.",
        )

    if data.preferred_pace not in GOAL_PACES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid preferred_pace '{data.preferred_pace}'. Must be one of: {list(GOAL_PACES)}.",
        )

    if data.weight_loss_strategy not in WEIGHT_LOSS_STRATEGIES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid weight_loss_strategy '{data.weight_loss_strategy}'. Must be one of: {list(WEIGHT_LOSS_STRATEGIES)}.",
        )

    if data.preferred_language not in LANGUAGE_CODES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid preferred_language '{data.preferred_language}'. Must be one of: {list(LANGUAGE_CODES)}.",
        )

    if data.preferred_theme_palette not in THEME_PALETTES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid preferred_theme_palette '{data.preferred_theme_palette}'. Must be one of: {list(THEME_PALETTES)}.",
        )

    if data.preferred_theme_mode not in THEME_MODES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid preferred_theme_mode '{data.preferred_theme_mode}'. Must be one of: {list(THEME_MODES)}.",
        )

    now = utc_now()

    # 2. Ensure UserProfile exists and lock row with SELECT ... FOR UPDATE
    await get_or_create_profile(session, user_id, email=email)
    stmt_lock = (
        select(UserProfile)
        .where(UserProfile.id == user_id)
        .with_for_update()
    )
    profile = (await session.execute(stmt_lock)).scalar_one()

    was_previously_completed = profile.onboarding_completed_at is not None
    profile.display_name = data.display_name
    profile.birth_year = data.birth_year
    if data.date_of_birth is not None:
        profile.date_of_birth = data.date_of_birth
    profile.biological_sex = data.biological_sex
    profile.preferred_language = data.preferred_language
    profile.preferred_theme_palette = data.preferred_theme_palette
    profile.preferred_theme_mode = data.preferred_theme_mode
    # D7: Preserve the first onboarding_completed_at timestamp
    if profile.onboarding_completed_at is None:
        profile.onboarding_completed_at = now
    else:
        profile.onboarding_completed_at = _normalize_utc(profile.onboarding_completed_at)

    # 3. Resolve or create baseline BodyMeasurement without touching manual progress rows
    measurement = await _resolve_or_create_baseline_measurement(
        session=session,
        profile=profile,
        user_id=user_id,
        data=data,
        was_previously_completed=was_previously_completed,
        now=now,
    )

    # 4. Sync WeightMeasurement with strict source guard
    log_date = now.date()
    weight_stmt = select(WeightMeasurement).where(
        WeightMeasurement.user_id == user_id,
        WeightMeasurement.log_date == log_date,
    )
    existing_weight = await session.scalar(weight_stmt)
    if existing_weight is None:
        new_weight = WeightMeasurement(
            user_id=user_id,
            log_date=log_date,
            measured_at=now,
            weight_kg=data.current_weight_kg,
            body_fat_percentage=data.body_fat_percentage,
            source="onboarding",
        )
        session.add(new_weight)
    elif existing_weight.source in ("onboarding", "profile_sync"):
        existing_weight.weight_kg = data.current_weight_kg
        existing_weight.measured_at = now
        existing_weight.body_fat_percentage = data.body_fat_percentage
        existing_weight.source = "onboarding"
    # If existing_weight was entered as 'manual' or 'smart_scale', do NOT overwrite!

    # 5. Upsert FitnessGoal (preserving confirmed targets and normalizing weight_loss_strategy)
    effective_strategy = (
        data.weight_loss_strategy
        if data.primary_goal == "lose_weight"
        else DEFAULT_WEIGHT_LOSS_STRATEGY
    )

    stmt_goal = select(FitnessGoal).where(FitnessGoal.user_id == user_id)
    goal = await session.scalar(stmt_goal)
    if goal is None:
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal=data.primary_goal,
            activity_level=data.activity_level,
            goal_pace=data.preferred_pace,
            weight_loss_strategy=effective_strategy,
            target_weight_kg=data.target_weight_kg,
            target_date=data.target_date,
            targets_status="not_set",
            daily_calorie_target_kcal=None,
            daily_protein_target_grams=None,
            daily_carbs_target_grams=None,
            daily_fat_target_grams=None,
            daily_water_target_ml=None,
            targets_confirmed_at=None,
        )
        session.add(goal)
    else:
        goal.primary_goal = data.primary_goal
        if data.activity_level is not None:
            goal.activity_level = data.activity_level
        goal.goal_pace = data.preferred_pace
        goal.weight_loss_strategy = effective_strategy
        goal.target_weight_kg = data.target_weight_kg
        goal.target_date = data.target_date
        if goal.targets_status not in ("user_set", "recommendation_accepted"):
            goal.targets_status = "not_set"
            goal.daily_calorie_target_kcal = None
            goal.daily_protein_target_grams = None
            goal.daily_carbs_target_grams = None
            goal.daily_fat_target_grams = None
            goal.daily_water_target_ml = None
            goal.targets_confirmed_at = None

    # 6. Optional structured activity profile (A12: when omitted, existing profile stays untouched)
    activity_profile_obj: UserActivityProfile | None
    if data.activity_profile is not None:
        activity_profile_obj = await _upsert_activity_profile(
            session=session,
            user_id=user_id,
            payload=data.activity_profile,
        )
    else:
        activity_profile_obj = await get_activity_profile(session, user_id)

    await session.flush()

    return ProfileResponse(
        id=profile.id,
        email=profile.email,
        display_name=profile.display_name,
        birth_year=profile.birth_year,
        date_of_birth=profile.date_of_birth,
        biological_sex=profile.biological_sex,
        preferred_language=profile.preferred_language,
        preferred_theme_palette=profile.preferred_theme_palette,
        preferred_theme_mode=profile.preferred_theme_mode,
        initial_measurement_id=profile.initial_measurement_id,
        onboarding_completed_at=profile.onboarding_completed_at,
        created_at=profile.created_at,
        updated_at=profile.updated_at,
        latest_measurement=BodyMeasurementResponse.model_validate(measurement),
        fitness_goal=FitnessGoalResponse.model_validate(goal),
        activity_profile=(
            ActivityProfileResponse.model_validate(activity_profile_obj)
            if activity_profile_obj
            else None
        ),
    )
