"""FastAPI router for Daily Activity Logging."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.schemas.activity import (
    DailyActivityCreate,
    DailyActivityResponse,
    DailyActivitySyncUpsert,
    DailyActivityUpdate,
)
from app.services.activity_service import (
    create_activity_log,
    delete_activity_log,
    get_activity_log,
    list_activity_logs,
    update_activity_log,
    upsert_synced_activity_log,
)

router = APIRouter(prefix="/activities", tags=["activities"])


def _parse_user_uuid(current_user: CurrentUserDep) -> uuid.UUID:
    """Parse authenticated subject claim into a canonical UUID."""
    try:
        return uuid.UUID(current_user.user_id)
    except (ValueError, TypeError, AttributeError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user token does not contain a valid subject UUID.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc


@router.post(
    "",
    response_model=DailyActivityResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create daily activity log",
    description="Record a completed physical activity (lifestyle, resistance, cardio, walking, sport, other).",
)
async def create_activity_endpoint(
    data: DailyActivityCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> DailyActivityResponse:
    user_id = _parse_user_uuid(current_user)
    activity = await create_activity_log(session=session, user_id=user_id, data=data)
    return DailyActivityResponse.model_validate(activity)


@router.post(
    "/sync",
    response_model=DailyActivityResponse,
    status_code=status.HTTP_200_OK,
    summary="Upsert health-synced daily activity",
    description="Idempotently create or update an activity synced from Apple Health/CoreMotion or Google Health Connect.",
)
async def sync_activity_endpoint(
    data: DailyActivitySyncUpsert,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> DailyActivityResponse:
    user_id = _parse_user_uuid(current_user)
    activity = await upsert_synced_activity_log(session=session, user_id=user_id, data=data)
    return DailyActivityResponse.model_validate(activity)


@router.get(
    "",
    response_model=list[DailyActivityResponse],
    summary="List daily activities",
    description="Retrieve activity logs for the authenticated user, optionally filtered by date or date range.",
)
async def list_activities_endpoint(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    log_date: Annotated[
        date | None,
        Query(
            alias="date",
            description="Filter by specific date (YYYY-MM-DD)",
        ),
    ] = None,
    start_date: Annotated[
        date | None,
        Query(
            description="Range filter: start date inclusive (YYYY-MM-DD)",
        ),
    ] = None,
    end_date: Annotated[
        date | None,
        Query(
            description="Range filter: end date inclusive (YYYY-MM-DD)",
        ),
    ] = None,
    category: Annotated[
        str | None,
        Query(
            description="Filter by category (resistance, cardio, walking, sport, other)",
        ),
    ] = None,
    limit: Annotated[int, Query(ge=1, le=500)] = 100,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[DailyActivityResponse]:
    user_id = _parse_user_uuid(current_user)
    activities = await list_activity_logs(
        session=session,
        user_id=user_id,
        log_date=log_date,
        start_date=start_date,
        end_date=end_date,
        category=category,
        limit=limit,
        offset=offset,
    )
    return [DailyActivityResponse.model_validate(act) for act in activities]


@router.get(
    "/{activity_id}",
    response_model=DailyActivityResponse,
    summary="Get daily activity by ID",
    description="Retrieve a single activity log entry. Enforces user ownership.",
)
async def get_activity_endpoint(
    activity_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> DailyActivityResponse:
    user_id = _parse_user_uuid(current_user)
    activity = await get_activity_log(
        session=session,
        user_id=user_id,
        activity_id=activity_id,
    )
    return DailyActivityResponse.model_validate(activity)


@router.patch(
    "/{activity_id}",
    response_model=DailyActivityResponse,
    summary="Update daily activity log",
    description="Update fields on an existing activity log entry. Enforces user ownership.",
)
async def update_activity_endpoint(
    activity_id: uuid.UUID,
    data: DailyActivityUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> DailyActivityResponse:
    user_id = _parse_user_uuid(current_user)
    activity = await update_activity_log(
        session=session,
        user_id=user_id,
        activity_id=activity_id,
        data=data,
    )
    return DailyActivityResponse.model_validate(activity)


@router.delete(
    "/{activity_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete daily activity log",
    description="Delete an activity log entry. Enforces user ownership.",
)
async def delete_activity_endpoint(
    activity_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    user_id = _parse_user_uuid(current_user)
    await delete_activity_log(
        session=session,
        user_id=user_id,
        activity_id=activity_id,
    )
    return Response(status_code=status.HTTP_204_NO_CONTENT)
