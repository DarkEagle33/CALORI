"""Service layer for User Profiles, Body Measurements, and Fitness Goals."""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from decimal import Decimal

from fastapi import HTTPException, status
from sqlalchemy import delete, desc, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.activity import UserActivityProfile
from app.models.analytics import WeightMeasurement
from app.models.base import utc_now
from app.models.domain_values import (
    ACTIVITY_LEVELS,
    BIOLOGICAL_SEXES,
    DEFAULT_WEIGHT_LOSS_STRATEGY,
    GOAL_PACES,
    LANGUAGE_CODES,
    PRIMARY_GOALS,
    TARGET_STATUSES,
    THEME_MODES,
    THEME_PALETTES,
    WEIGHT_LOSS_STRATEGIES,
)
from app.models.user_profile import BodyMeasurement, FitnessGoal, UserProfile
from app.schemas.body_measurement import (
    BodyMeasurementCreate,
    BodyMeasurementUpdate,
)
from app.schemas.fitness_goal import FitnessGoalUpdate
from app.schemas.profile import ProfileUpdate


async def get_or_create_profile(
    session: AsyncSession,
    user_id: uuid.UUID,
    email: str | None = None,
) -> UserProfile:
    """Retrieve an existing UserProfile or create a default one for the authenticated user."""
    stmt = select(UserProfile).where(UserProfile.id == user_id)
    profile = await session.scalar(stmt)
    if profile is None:
        profile = UserProfile(
            id=user_id,
            email=email,
        )
        try:
            async with session.begin_nested():
                session.add(profile)
                await session.flush()
        except IntegrityError:
            profile = await session.scalar(stmt)
            if profile is None:
                raise
    elif email and profile.email != email:
        profile.email = email
        await session.flush()
    return profile


async def get_profile(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> UserProfile | None:
    """Retrieve an existing UserProfile for the authenticated user."""
    stmt = select(UserProfile).where(UserProfile.id == user_id)
    return await session.scalar(stmt)


async def get_latest_measurement(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> BodyMeasurement | None:
    """Retrieve the latest BodyMeasurement for the authenticated user."""
    stmt = (
        select(BodyMeasurement)
        .where(BodyMeasurement.user_id == user_id)
        .order_by(desc(BodyMeasurement.measured_at), desc(BodyMeasurement.created_at))
        .limit(1)
    )
    return await session.scalar(stmt)


async def get_activity_profile(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> UserActivityProfile | None:
    """Retrieve the structured weekly activity profile (with sports) for the authenticated user."""
    stmt = (
        select(UserActivityProfile)
        .where(UserActivityProfile.user_id == user_id)
        .options(selectinload(UserActivityProfile.other_sports))
    )
    return await session.scalar(stmt)


async def update_profile(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: ProfileUpdate,
) -> UserProfile:
    """Update editable fields on the authenticated user's profile."""
    profile = await get_or_create_profile(session, user_id)

    updates = data.model_dump(exclude_unset=True)
    if "display_name" in updates:
        profile.display_name = updates["display_name"]

    if "birth_year" in updates:
        profile.birth_year = updates["birth_year"]

    if "date_of_birth" in updates:
        dob_val = updates["date_of_birth"]
        profile.date_of_birth = dob_val
        if dob_val is not None:
            profile.birth_year = dob_val.year

    if "biological_sex" in updates:
        val = updates["biological_sex"]
        if val is not None and val not in BIOLOGICAL_SEXES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid biological_sex '{val}'. Must be one of: {list(BIOLOGICAL_SEXES)} or null.",
            )
        profile.biological_sex = val

    if "preferred_language" in updates:
        val = updates["preferred_language"]
        if val not in LANGUAGE_CODES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid preferred_language '{val}'. Must be one of: {list(LANGUAGE_CODES)}.",
            )
        profile.preferred_language = val

    if "preferred_theme_palette" in updates:
        val = updates["preferred_theme_palette"]
        if val not in THEME_PALETTES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid preferred_theme_palette '{val}'. Must be one of: {list(THEME_PALETTES)}.",
            )
        profile.preferred_theme_palette = val

    if "preferred_theme_mode" in updates:
        val = updates["preferred_theme_mode"]
        if val not in THEME_MODES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid preferred_theme_mode '{val}'. Must be one of: {list(THEME_MODES)}.",
            )
        profile.preferred_theme_mode = val

    await session.flush()
    return profile


async def list_measurements(
    session: AsyncSession,
    user_id: uuid.UUID,
    limit: int = 50,
    offset: int = 0,
) -> list[BodyMeasurement]:
    """List historical body measurements for the authenticated user."""
    stmt = (
        select(BodyMeasurement)
        .where(BodyMeasurement.user_id == user_id)
        .order_by(desc(BodyMeasurement.measured_at), desc(BodyMeasurement.created_at))
        .offset(offset)
        .limit(min(limit, 100))
    )
    result = await session.scalars(stmt)
    return list(result.all())


async def get_measurement(
    session: AsyncSession,
    user_id: uuid.UUID,
    measurement_id: uuid.UUID,
) -> BodyMeasurement | None:
    """Retrieve a specific body measurement belonging to the authenticated user."""
    stmt = select(BodyMeasurement).where(
        BodyMeasurement.id == measurement_id,
        BodyMeasurement.user_id == user_id,
    )
    return await session.scalar(stmt)


async def create_measurement(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: BodyMeasurementCreate,
) -> BodyMeasurement:
    """Record a new body measurement and synchronize the daily weight record."""
    await get_or_create_profile(session, user_id)
    await session.execute(
        select(UserProfile).where(UserProfile.id == user_id).with_for_update()
    )

    measured_at = data.measured_at or utc_now()
    measurement = BodyMeasurement(
        user_id=user_id,
        origin="manual",
        measured_at=measured_at,
        height_cm=data.height_cm,
        weight_kg=data.weight_kg,
        body_fat_percentage=data.body_fat_percentage,
        waist_cm=data.waist_cm,
        hip_cm=data.hip_cm,
        chest_cm=data.chest_cm,
        neck_cm=data.neck_cm,
        arm_cm=data.arm_cm,
        thigh_cm=data.thigh_cm,
    )
    session.add(measurement)

    # Synchronize daily WeightMeasurement for analytics
    # Rule: do not duplicate, and do NOT overwrite manual weight entries.
    log_date = measured_at.date()
    weight_stmt = select(WeightMeasurement).where(
        WeightMeasurement.user_id == user_id,
        WeightMeasurement.log_date == log_date,
    )
    existing_weight = await session.scalar(weight_stmt)
    if existing_weight is None:
        new_weight = WeightMeasurement(
            user_id=user_id,
            log_date=log_date,
            measured_at=measured_at,
            weight_kg=data.weight_kg,
            body_fat_percentage=data.body_fat_percentage,
            source="profile_sync",
        )
        session.add(new_weight)
    elif existing_weight.source == "profile_sync":
        existing_weight.weight_kg = data.weight_kg
        existing_weight.measured_at = measured_at
        existing_weight.body_fat_percentage = data.body_fat_percentage
    # If existing_weight is 'manual', 'smart_scale', or 'onboarding', do NOT overwrite!

    await session.flush()
    return measurement


async def update_measurement(
    session: AsyncSession,
    user_id: uuid.UUID,
    measurement_id: uuid.UUID,
    data: BodyMeasurementUpdate,
) -> BodyMeasurement:
    """Update an existing body measurement belonging to the authenticated user."""
    measurement = await get_measurement(session, user_id, measurement_id)
    if not measurement:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Body measurement not found.",
        )

    old_date = measurement.measured_at.date()

    updates = data.model_dump(exclude_unset=True)
    for field, val in updates.items():
        setattr(measurement, field, val)

    new_date = measurement.measured_at.date()

    # Sync weight record if weight_kg, measured_at, or body_fat_percentage changed
    if "weight_kg" in updates or "measured_at" in updates or "body_fat_percentage" in updates:
        if old_date != new_date:
            # 1. Clean up old date if it was profile_sync and no other measurements remain
            old_weight_stmt = select(WeightMeasurement).where(
                WeightMeasurement.user_id == user_id,
                WeightMeasurement.log_date == old_date,
                WeightMeasurement.source == "profile_sync",
            )
            old_synced_weight = await session.scalar(old_weight_stmt)
            if old_synced_weight:
                start_old = datetime.combine(old_date, datetime.min.time(), tzinfo=timezone.utc)
                end_old = datetime.combine(old_date, datetime.max.time(), tzinfo=timezone.utc)
                other_on_old = await session.scalar(
                    select(BodyMeasurement.id).where(
                        BodyMeasurement.user_id == user_id,
                        BodyMeasurement.id != measurement.id,
                        BodyMeasurement.measured_at >= start_old,
                        BodyMeasurement.measured_at <= end_old,
                    ).limit(1)
                )
                if not other_on_old:
                    await session.delete(old_synced_weight)

            # 2. Add or update on new date (without overwriting manual weight entries)
            new_weight_stmt = select(WeightMeasurement).where(
                WeightMeasurement.user_id == user_id,
                WeightMeasurement.log_date == new_date,
            )
            new_weight = await session.scalar(new_weight_stmt)
            if new_weight is None:
                session.add(
                    WeightMeasurement(
                        user_id=user_id,
                        log_date=new_date,
                        measured_at=measurement.measured_at,
                        weight_kg=measurement.weight_kg,
                        body_fat_percentage=measurement.body_fat_percentage,
                        source="profile_sync",
                    )
                )
            elif new_weight.source == "profile_sync":
                new_weight.weight_kg = measurement.weight_kg
                new_weight.measured_at = measurement.measured_at
                new_weight.body_fat_percentage = measurement.body_fat_percentage
        else:
            # Date did not change: update existing weight only if source == profile_sync
            weight_stmt = select(WeightMeasurement).where(
                WeightMeasurement.user_id == user_id,
                WeightMeasurement.log_date == new_date,
            )
            existing_weight = await session.scalar(weight_stmt)
            if existing_weight and existing_weight.source == "profile_sync":
                existing_weight.weight_kg = measurement.weight_kg
                existing_weight.measured_at = measurement.measured_at
                existing_weight.body_fat_percentage = measurement.body_fat_percentage
            elif existing_weight is None:
                session.add(
                    WeightMeasurement(
                        user_id=user_id,
                        log_date=new_date,
                        measured_at=measurement.measured_at,
                        weight_kg=measurement.weight_kg,
                        body_fat_percentage=measurement.body_fat_percentage,
                        source="profile_sync",
                    )
                )

    await session.flush()
    return measurement


async def delete_measurement(
    session: AsyncSession,
    user_id: uuid.UUID,
    measurement_id: uuid.UUID,
) -> None:
    """Delete a body measurement belonging to the authenticated user.

    If an associated WeightMeasurement on that date was created via profile_sync,
    and no other body measurements exist on that date, remove it.
    Never delete manual or smart_scale weight measurements!
    """
    measurement = await get_measurement(session, user_id, measurement_id)
    if not measurement:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Body measurement not found.",
        )

    profile = await get_profile(session, user_id)
    if profile is not None and profile.initial_measurement_id == measurement.id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail={
                "code": "baseline_measurement_referenced",
                "message": "Cannot delete the onboarding baseline measurement while it is referenced by the user profile.",
            },
        )

    meas_date = measurement.measured_at.date()
    await session.delete(measurement)
    await session.flush()

    # Check if a synced weight measurement exists on meas_date
    weight_stmt = select(WeightMeasurement).where(
        WeightMeasurement.user_id == user_id,
        WeightMeasurement.log_date == meas_date,
        WeightMeasurement.source == "profile_sync",
    )
    synced_weight = await session.scalar(weight_stmt)
    if synced_weight:
        start_d = datetime.combine(meas_date, datetime.min.time(), tzinfo=timezone.utc)
        end_d = datetime.combine(meas_date, datetime.max.time(), tzinfo=timezone.utc)
        other_meas = await session.scalar(
            select(BodyMeasurement.id).where(
                BodyMeasurement.user_id == user_id,
                BodyMeasurement.measured_at >= start_d,
                BodyMeasurement.measured_at <= end_d,
            ).limit(1)
        )
        if not other_meas:
            await session.delete(synced_weight)
            await session.flush()


async def get_fitness_goal(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> FitnessGoal | None:
    """Retrieve the active fitness goal for the authenticated user."""
    stmt = select(FitnessGoal).where(FitnessGoal.user_id == user_id)
    return await session.scalar(stmt)


async def get_or_create_fitness_goal(
    session: AsyncSession,
    user_id: uuid.UUID,
    primary_goal: str = "lose_weight",
    activity_level: str | None = None,
    goal_pace: str = "steady",
) -> FitnessGoal:
    """Retrieve existing FitnessGoal or create an uninitialized default one."""
    goal = await get_fitness_goal(session, user_id)
    if goal is None:
        await get_or_create_profile(session, user_id)
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal=primary_goal,
            activity_level=activity_level,
            goal_pace=goal_pace,
            targets_status="not_set",
        )
        session.add(goal)
        await session.flush()
    return goal


async def update_fitness_goal(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: FitnessGoalUpdate,
) -> FitnessGoal:
    """Update goals, pace, and optional confirmed macro targets."""
    await get_or_create_profile(session, user_id)
    goal = await get_or_create_fitness_goal(session, user_id)

    updates = data.model_dump(exclude_unset=True)

    if "primary_goal" in updates:
        val = updates["primary_goal"]
        if val not in PRIMARY_GOALS:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid primary_goal '{val}'. Must be one of: {list(PRIMARY_GOALS)}.",
            )
        goal.primary_goal = val

    if "activity_level" in updates:
        val = updates["activity_level"]
        if val is not None and val not in ACTIVITY_LEVELS:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid activity_level '{val}'. Must be one of: {list(ACTIVITY_LEVELS)}.",
            )
        goal.activity_level = val

    if "goal_pace" in updates:
        val = updates["goal_pace"]
        if val not in GOAL_PACES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid goal_pace '{val}'. Must be one of: {list(GOAL_PACES)}.",
            )
        goal.goal_pace = val

    if "weight_loss_strategy" in updates and updates["weight_loss_strategy"] is not None:
        val = updates["weight_loss_strategy"]
        if val not in WEIGHT_LOSS_STRATEGIES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid weight_loss_strategy '{val}'. Must be one of: {list(WEIGHT_LOSS_STRATEGIES)}.",
            )
        goal.weight_loss_strategy = val

    if goal.primary_goal != "lose_weight":
        goal.weight_loss_strategy = DEFAULT_WEIGHT_LOSS_STRATEGY

    if "target_weight_kg" in updates:
        goal.target_weight_kg = updates["target_weight_kg"]

    if "target_date" in updates:
        goal.target_date = updates["target_date"]

    if "use_adaptive_energy_model" in updates:
        goal.use_adaptive_energy_model = bool(updates["use_adaptive_energy_model"])

    if "include_logged_workouts_in_expenditure" in updates:
        goal.include_logged_workouts_in_expenditure = bool(updates["include_logged_workouts_in_expenditure"])

    # Nutritional targets handling:
    # If the user provides a calorie target, update targets and mark as 'user_set' with confirmation timestamp.
    target_fields = {
        "daily_calorie_target_kcal",
        "daily_protein_target_grams",
        "daily_carbs_target_grams",
        "daily_fat_target_grams",
        "daily_water_target_ml",
    }
    has_target_updates = bool(target_fields.intersection(updates.keys()))

    if has_target_updates:
        if "daily_calorie_target_kcal" in updates:
            goal.daily_calorie_target_kcal = updates["daily_calorie_target_kcal"]
        if "daily_protein_target_grams" in updates:
            goal.daily_protein_target_grams = updates["daily_protein_target_grams"]
        if "daily_carbs_target_grams" in updates:
            goal.daily_carbs_target_grams = updates["daily_carbs_target_grams"]
        if "daily_fat_target_grams" in updates:
            goal.daily_fat_target_grams = updates["daily_fat_target_grams"]
        if "daily_water_target_ml" in updates:
            goal.daily_water_target_ml = updates["daily_water_target_ml"]

        if goal.daily_calorie_target_kcal is not None:
            goal.targets_status = "user_set"
            goal.targets_confirmed_at = utc_now()
        else:
            goal.targets_status = "not_set"
            goal.targets_confirmed_at = None

    await session.flush()
    return goal


async def accept_calorie_recommendation(
    session: AsyncSession,
    user_id: uuid.UUID,
    recommendation_id: uuid.UUID,
) -> FitnessGoal:
    """Accept an AI/adaptive recommendation and apply its macro targets to the user's active goal.

    Separation of Concerns & Security:
    - Dedicated recommendation acceptance operation (boundary for future Analytics API).
    - Verifies recommendation belongs to user_id (cross-user isolation).
    - Verifies recommendation status is 'pending' and not expired.
    - Sets targets_status = 'recommendation_accepted'.
    - Updates recommendation status to 'accepted' with decided_at timestamp.
    """
    from app.models.analytics import CalorieTargetRecommendation

    rec_stmt = select(CalorieTargetRecommendation).where(
        CalorieTargetRecommendation.id == recommendation_id,
        CalorieTargetRecommendation.user_id == user_id,
    )
    rec = await session.scalar(rec_stmt)
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Calorie target recommendation not found or not owned by user.",
        )
    if rec.status != "pending":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Recommendation is already '{rec.status}' and cannot be accepted.",
        )

    now = utc_now()
    goal = await get_or_create_fitness_goal(session, user_id)
    goal.daily_calorie_target_kcal = rec.recommended_calorie_target_kcal
    goal.daily_protein_target_grams = rec.recommended_protein_grams
    goal.daily_carbs_target_grams = rec.recommended_carbs_grams
    goal.daily_fat_target_grams = rec.recommended_fat_grams
    goal.targets_status = "recommendation_accepted"
    goal.targets_confirmed_at = now

    rec.status = "accepted"
    rec.responded_at = now

    await session.flush()
    return goal


async def delete_user_account(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> datetime:
    """Permanently delete the authenticated user's profile and cascade all owned records.

    Breaks the circular `user_profiles.initial_measurement_id -> body_measurements` FK
    before issuing DELETE so PostgreSQL and SQLite cascade cleanly without integrity errors.
    """
    profile = await get_profile(session, user_id)
    if profile is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Profile not found for authenticated user.",
        )

    if profile.initial_measurement_id is not None:
        profile.initial_measurement_id = None
        await session.flush()

    await session.delete(profile)
    await session.flush()
    return utc_now()
