"""FastAPI router for Profile, Body Measurements, and Fitness Goals."""

from __future__ import annotations

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.schemas.activity_profile import ActivityProfileResponse
from app.schemas.body_measurement import (
    BodyMeasurementCreate,
    BodyMeasurementResponse,
    BodyMeasurementUpdate,
)
from app.schemas.fitness_goal import FitnessGoalResponse, FitnessGoalUpdate
from app.schemas.profile import (
    AccountDeleteRequest,
    AccountDeleteResponse,
    ProfileResponse,
    ProfileUpdate,
)
from app.services import (
    create_measurement,
    delete_measurement,
    delete_user_account,
    get_activity_profile,
    get_fitness_goal,
    get_latest_measurement,
    get_or_create_fitness_goal,
    get_profile,
    list_measurements,
    update_fitness_goal,
    update_measurement,
    update_profile,
)

router = APIRouter(prefix="/profile", tags=["profile"])


def _parse_user_uuid(current_user: CurrentUserDep) -> uuid.UUID:
    """Parse authenticated subject claim into a canonical UUID."""
    try:
        return uuid.UUID(current_user.user_id)
    except (ValueError, TypeError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user token contains an invalid subject UUID.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc


@router.get("", response_model=ProfileResponse)
async def get_user_profile(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> ProfileResponse:
    """Retrieve the current user's profile, including latest measurement and active goal.

    Pure read-only operation. Returns HTTP 404 if no profile exists for the user.
    Never creates, mutates, or commits records.
    """
    user_id = _parse_user_uuid(current_user)
    profile = await get_profile(session, user_id)
    if profile is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Profile not found for authenticated user.",
        )
    latest_bm = await get_latest_measurement(session, user_id)
    goal = await get_fitness_goal(session, user_id)
    activity_profile = await get_activity_profile(session, user_id)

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
        latest_measurement=BodyMeasurementResponse.model_validate(latest_bm) if latest_bm else None,
        fitness_goal=FitnessGoalResponse.model_validate(goal) if goal else None,
        activity_profile=(
            ActivityProfileResponse.model_validate(activity_profile)
            if activity_profile is not None
            else None
        ),
    )


@router.patch("", response_model=ProfileResponse)
async def update_user_profile(
    payload: ProfileUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> ProfileResponse:
    """Update editable fields on the authenticated user's profile."""
    user_id = _parse_user_uuid(current_user)
    profile = await update_profile(session, user_id, payload)
    latest_bm = await get_latest_measurement(session, user_id)
    goal = await get_fitness_goal(session, user_id)
    activity_profile = await get_activity_profile(session, user_id)
    await session.commit()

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
        latest_measurement=BodyMeasurementResponse.model_validate(latest_bm) if latest_bm else None,
        fitness_goal=FitnessGoalResponse.model_validate(goal) if goal else None,
        activity_profile=(
            ActivityProfileResponse.model_validate(activity_profile)
            if activity_profile is not None
            else None
        ),
    )


@router.delete("", response_model=AccountDeleteResponse)
async def delete_authenticated_user_profile(
    payload: AccountDeleteRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> AccountDeleteResponse:
    """Delete the authenticated user's profile and all cascaded application data.

    Attempts backend-only Supabase Auth identity deletion if SUPABASE_SERVICE_ROLE_KEY is configured,
    and transparently reports the exact status of app data, Auth identity, and storage cleanup.
    """
    if not payload.confirm_deletion:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Explicit confirmation (confirm_deletion=true) is required to delete your account.",
        )

    user_id = _parse_user_uuid(current_user)
    deleted_at = await delete_user_account(session, user_id)
    await session.commit()

    from app.services.supabase_admin_service import get_supabase_admin_client

    admin_client = get_supabase_admin_client()
    auth_result = await admin_client.delete_auth_user(user_id)

    return AccountDeleteResponse(
        deleted=True,
        app_data_deleted=True,
        auth_identity_deleted=auth_result.deleted,
        auth_deletion_status=auth_result.status,
        storage_cleanup_status="not_applicable_zero_image_persistence",
        user_id=user_id,
        deleted_at=deleted_at,
    )


@router.get("/measurements", response_model=list[BodyMeasurementResponse])
async def list_body_measurements(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[BodyMeasurementResponse]:
    """List historical body measurements for the authenticated user in descending date order."""
    user_id = _parse_user_uuid(current_user)
    measurements = await list_measurements(session, user_id, limit=limit, offset=offset)
    return [BodyMeasurementResponse.model_validate(m) for m in measurements]


@router.post("/measurements", response_model=BodyMeasurementResponse, status_code=status.HTTP_201_CREATED)
async def record_body_measurement(
    payload: BodyMeasurementCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> BodyMeasurementResponse:
    """Record a new body measurement and synchronize the daily weight trend record."""
    user_id = _parse_user_uuid(current_user)
    measurement = await create_measurement(session, user_id, payload)
    await session.commit()
    return BodyMeasurementResponse.model_validate(measurement)


@router.patch("/measurements/{measurement_id}", response_model=BodyMeasurementResponse)
async def update_body_measurement(
    measurement_id: uuid.UUID,
    payload: BodyMeasurementUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> BodyMeasurementResponse:
    """Update an existing body measurement belonging to the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    measurement = await update_measurement(session, user_id, measurement_id, payload)
    await session.commit()
    return BodyMeasurementResponse.model_validate(measurement)


@router.delete("/measurements/{measurement_id}", status_code=status.HTTP_204_NO_CONTENT)
async def remove_body_measurement(
    measurement_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete a body measurement belonging to the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    await delete_measurement(session, user_id, measurement_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/goals", response_model=FitnessGoalResponse)
async def get_user_fitness_goals(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> FitnessGoalResponse:
    """Retrieve the active fitness goal and macro targets for the authenticated user.

    Performs lazy record initialization only if no fitness goal exists yet.
    Avoids unnecessary database writes and commits on repeated reads.
    """
    user_id = _parse_user_uuid(current_user)
    goal = await get_fitness_goal(session, user_id)
    if goal is None:
        goal = await get_or_create_fitness_goal(session, user_id)
        await session.commit()
    return FitnessGoalResponse.model_validate(goal)


@router.patch("/goals", response_model=FitnessGoalResponse)
async def update_user_fitness_goals(
    payload: FitnessGoalUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> FitnessGoalResponse:
    """Update active fitness goals, progression pace, and optional confirmed macro targets."""
    user_id = _parse_user_uuid(current_user)
    goal = await update_fitness_goal(session, user_id, payload)
    await session.commit()
    return FitnessGoalResponse.model_validate(goal)


@router.get("/export")
async def export_authenticated_user_data(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> dict[str, object]:
    """Export the authenticated user's profile, measurements, goals, activity profile, and settings as JSON."""
    from datetime import datetime, timezone

    from app.schemas.settings import UserSettingsResponse
    from app.services import get_settings as get_user_settings

    user_id = _parse_user_uuid(current_user)
    profile = await get_profile(session, user_id)
    if profile is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Profile not found for authenticated user.",
        )

    measurements = await list_measurements(session, user_id, limit=100, offset=0)
    goal = await get_fitness_goal(session, user_id)
    activity_profile = await get_activity_profile(session, user_id)
    user_settings = await get_user_settings(session, user_id)

    return {
        "schema_version": "1.0",
        "exported_at": datetime.now(timezone.utc).isoformat(),
        "user_id": str(user_id),
        "profile": {
            "email": profile.email,
            "display_name": profile.display_name,
            "birth_year": profile.birth_year,
            "date_of_birth": profile.date_of_birth.isoformat() if profile.date_of_birth else None,
            "biological_sex": profile.biological_sex,
            "preferred_language": profile.preferred_language,
            "preferred_theme_palette": profile.preferred_theme_palette,
            "preferred_theme_mode": profile.preferred_theme_mode,
            "onboarding_completed_at": (
                profile.onboarding_completed_at.isoformat()
                if profile.onboarding_completed_at
                else None
            ),
        },
        "fitness_goal": (
            FitnessGoalResponse.model_validate(goal).model_dump(mode="json")
            if goal is not None
            else None
        ),
        "activity_profile": (
            ActivityProfileResponse.model_validate(activity_profile).model_dump(mode="json")
            if activity_profile is not None
            else None
        ),
        "measurements": [
            BodyMeasurementResponse.model_validate(m).model_dump(mode="json")
            for m in measurements
        ],
        "settings": (
            UserSettingsResponse.model_validate(user_settings).model_dump(mode="json")
            if user_settings is not None
            else None
        ),
    }
