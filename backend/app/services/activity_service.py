"""Service layer for Daily Activity Logging."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Sequence

from fastapi import HTTPException, status
from sqlalchemy import delete, desc, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import apply_supabase_rls_context
from app.models.activity import DailyActivityLog
from app.models.domain_values import DEFAULT_DEDUP_STATUS
from app.schemas.activity import (
    DailyActivityCreate,
    DailyActivitySyncUpsert,
    DailyActivityUpdate,
)


async def create_activity_log(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: DailyActivityCreate,
) -> DailyActivityLog:
    """Create a new daily activity log entry for the authenticated user."""
    activity = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=user_id,
        log_date=data.log_date,
        activity_category=data.activity_category,
        sport_code=data.sport_code,
        activity_label=data.activity_label,
        duration_minutes=data.duration_minutes,
        started_at=data.started_at,
        ended_at=data.ended_at,
        gross_energy_kcal=data.gross_energy_kcal,
        source=data.source,
        workout_session_id=data.workout_session_id,
        dedup_status=DEFAULT_DEDUP_STATUS,
    )
    session.add(activity)
    await session.commit()
    await session.refresh(activity)
    return activity


async def get_activity_log(
    session: AsyncSession,
    user_id: uuid.UUID,
    activity_id: uuid.UUID,
) -> DailyActivityLog:
    """Retrieve an activity log by ID enforcing user ownership."""
    stmt = select(DailyActivityLog).where(
        DailyActivityLog.id == activity_id,
        DailyActivityLog.user_id == user_id,
    )
    result = await session.execute(stmt)
    activity = result.scalar_one_or_none()
    if activity is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Activity log with id '{activity_id}' not found.",
        )
    return activity


async def list_activity_logs(
    session: AsyncSession,
    user_id: uuid.UUID,
    log_date: date | None = None,
    start_date: date | None = None,
    end_date: date | None = None,
    category: str | None = None,
    limit: int = 100,
    offset: int = 0,
) -> Sequence[DailyActivityLog]:
    """List activity logs for the authenticated user with optional date and category filters."""
    stmt = select(DailyActivityLog).where(DailyActivityLog.user_id == user_id)

    if log_date is not None:
        stmt = stmt.where(DailyActivityLog.log_date == log_date)
    else:
        if start_date is not None:
            stmt = stmt.where(DailyActivityLog.log_date >= start_date)
        if end_date is not None:
            stmt = stmt.where(DailyActivityLog.log_date <= end_date)

    if category is not None:
        stmt = stmt.where(DailyActivityLog.activity_category == category)

    stmt = (
        stmt.order_by(desc(DailyActivityLog.log_date), desc(DailyActivityLog.created_at))
        .limit(min(limit, 500))
        .offset(max(offset, 0))
    )

    result = await session.execute(stmt)
    return result.scalars().all()


async def update_activity_log(
    session: AsyncSession,
    user_id: uuid.UUID,
    activity_id: uuid.UUID,
    data: DailyActivityUpdate,
) -> DailyActivityLog:
    """Update an activity log entry enforcing user ownership and invariants."""
    activity = await get_activity_log(session, user_id, activity_id)

    if data.log_date is not None:
        activity.log_date = data.log_date
    if data.activity_category is not None:
        activity.activity_category = data.activity_category
    if data.sport_code is not None:
        activity.sport_code = data.sport_code
    if data.activity_label is not None:
        activity.activity_label = data.activity_label
    if data.duration_minutes is not None:
        activity.duration_minutes = data.duration_minutes
    if data.started_at is not None:
        activity.started_at = data.started_at
    if data.ended_at is not None:
        activity.ended_at = data.ended_at
    if data.gross_energy_kcal is not None:
        activity.gross_energy_kcal = data.gross_energy_kcal

    # Check timestamps consistency
    if (activity.started_at is not None and activity.ended_at is not None) and activity.ended_at <= activity.started_at:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="ended_at must be strictly greater than started_at.",
        )

    await session.commit()
    await session.refresh(activity)
    return activity


async def delete_activity_log(
    session: AsyncSession,
    user_id: uuid.UUID,
    activity_id: uuid.UUID,
) -> bool:
    """Delete an activity log entry enforcing user ownership."""
    activity = await get_activity_log(session, user_id, activity_id)
    await session.delete(activity)
    await session.commit()
    return True


async def upsert_synced_activity_log(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: DailyActivitySyncUpsert,
) -> DailyActivityLog:
    """Idempotently create or update a health-synced activity log by (user_id, source, external_sync_id)."""
    stmt = select(DailyActivityLog).where(
        DailyActivityLog.user_id == user_id,
        DailyActivityLog.source == data.source,
        DailyActivityLog.external_sync_id == data.external_sync_id,
    )
    result = await session.execute(stmt)
    existing = result.scalar_one_or_none()

    if existing is not None:
        existing.log_date = data.log_date
        existing.activity_category = data.activity_category
        existing.sport_code = data.sport_code
        existing.activity_label = data.activity_label
        existing.duration_minutes = data.duration_minutes
        existing.started_at = data.started_at
        existing.ended_at = data.ended_at
        existing.gross_energy_kcal = data.gross_energy_kcal
        existing.external_origin = data.external_origin
        existing.source_deleted_at = None
        await session.commit()
        await session.refresh(existing)
        return existing

    activity = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=user_id,
        log_date=data.log_date,
        activity_category=data.activity_category,
        sport_code=data.sport_code,
        activity_label=data.activity_label,
        duration_minutes=data.duration_minutes,
        started_at=data.started_at,
        ended_at=data.ended_at,
        gross_energy_kcal=data.gross_energy_kcal,
        source=data.source,
        external_sync_id=data.external_sync_id,
        external_origin=data.external_origin,
        dedup_status=DEFAULT_DEDUP_STATUS,
    )
    session.add(activity)
    try:
        await session.commit()
        await session.refresh(activity)
        return activity
    except IntegrityError:
        await session.rollback()
        await apply_supabase_rls_context(session=session, user_id=str(user_id))
        retry_result = await session.execute(stmt)
        existing = retry_result.scalar_one_or_none()
        if existing is None:
            raise
        existing.log_date = data.log_date
        existing.activity_category = data.activity_category
        existing.sport_code = data.sport_code
        existing.activity_label = data.activity_label
        existing.duration_minutes = data.duration_minutes
        existing.started_at = data.started_at
        existing.ended_at = data.ended_at
        existing.gross_energy_kcal = data.gross_energy_kcal
        existing.external_origin = data.external_origin
        existing.source_deleted_at = None
        await session.commit()
        await session.refresh(existing)
        return existing
