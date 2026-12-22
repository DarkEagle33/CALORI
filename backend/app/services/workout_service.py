"""Service layer for Workout: Exercises, Sessions, Session Exercises, Sets, and Personal Records."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Any

from fastapi import HTTPException, status
from sqlalchemy import and_, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.base import utc_now
from app.models.workout import (
    Exercise,
    WorkoutSession,
    WorkoutSessionExercise,
    WorkoutSet,
)
from app.schemas.workout import (
    ExerciseCreate,
    ExerciseUpdate,
    PersonalRecordResponse,
    WorkoutSessionCompleteRequest,
    WorkoutSessionCreate,
    WorkoutSessionDetailResponse,
    WorkoutSessionExerciseCreate,
    WorkoutSessionExerciseResponse,
    WorkoutSessionExerciseUpdate,
    WorkoutSessionListItemResponse,
    WorkoutSessionUpdate,
    WorkoutSetCreate,
    WorkoutSetResponse,
    WorkoutSetUpdate,
)
from app.services.profile_service import get_or_create_profile


# ==============================================================================
# Metric & Calculation Helpers (Epley Formula & Volume)
# ==============================================================================


def calculate_set_volume(
    weight_kg: Decimal | None,
    reps: int | None,
    is_completed: bool,
) -> Decimal:
    """Calculate external-load volume (weight * reps) in kg for a completed valid set; 0 otherwise.

    Zero-weight or bodyweight sets contribute 0.0 kg to external-load volume.
    Unknown bodyweight is never fabricated.
    """
    if not is_completed or weight_kg is None or reps is None or weight_kg <= 0 or reps <= 0:
        return Decimal("0.0")
    return (weight_kg * reps).quantize(Decimal("0.1"))


def is_valid_completed_set(s: WorkoutSet | WorkoutSetResponse) -> bool:
    """Determine whether a set is a valid completed set.

    A set is considered valid and completed if:
    1. is_completed is True.
    2. It contains valid completed repetitions (reps >= 1) or valid duration (duration_seconds >= 1).
    3. External weight (if provided) is non-negative (>= 0). External weight = 0 or None represents bodyweight.
    4. RPE (if provided) is within valid range [1.0, 10.0].

    Warmup sets marked completed with valid reps/duration count as completed sets.
    Planned sets (is_completed is False) and incomplete sets are excluded.
    """
    if not s.is_completed:
        return False

    has_valid_reps = s.reps is not None and s.reps >= 1
    has_valid_duration = s.duration_seconds is not None and s.duration_seconds >= 1
    if not (has_valid_reps or has_valid_duration):
        return False

    if s.weight_kg is not None and s.weight_kg < 0:
        return False

    if s.rpe is not None and (s.rpe < Decimal("1.0") or s.rpe > Decimal("10.0")):
        return False

    return True


def calculate_estimated_1rm(
    weight_kg: Decimal | None,
    reps: int | None,
    is_completed: bool,
) -> Decimal | None:
    """Calculate estimated 1RM using the Epley formula: weight * (1 + reps / 30).

    Returns None for incomplete, zero-weight, or invalid sets.
    """
    if not is_completed or weight_kg is None or reps is None or weight_kg <= 0 or reps < 1:
        return None
    if reps == 1:
        return weight_kg.quantize(Decimal("0.1"))
    return (weight_kg * (Decimal("1.0") + (Decimal(reps) / Decimal("30.0")))).quantize(Decimal("0.1"))


def build_workout_set_response(s: WorkoutSet) -> WorkoutSetResponse:
    """Convert a WorkoutSet ORM entity into its enriched response schema."""
    vol = calculate_set_volume(s.weight_kg, s.reps, s.is_completed)
    est_1rm = calculate_estimated_1rm(s.weight_kg, s.reps, s.is_completed)
    return WorkoutSetResponse(
        id=s.id,
        workout_session_exercise_id=s.workout_session_exercise_id,
        user_id=s.user_id,
        set_number=s.set_number,
        set_type=s.set_type,
        weight_kg=s.weight_kg,
        reps=s.reps,
        duration_seconds=s.duration_seconds,
        rpe=s.rpe,
        rest_seconds_target=s.rest_seconds_target,
        is_completed=s.is_completed,
        completed_at=s.completed_at,
        volume_kg=vol,
        estimated_1rm_kg=est_1rm,
        created_at=s.created_at,
        updated_at=s.updated_at,
    )


def build_session_exercise_response(ex: WorkoutSessionExercise) -> WorkoutSessionExerciseResponse:
    """Convert a WorkoutSessionExercise ORM entity with sets into enriched response schema."""
    from sqlalchemy.orm import attributes

    state = attributes.instance_state(ex)
    raw_sets = ex.sets if "sets" in state.dict else []

    set_responses = [build_workout_set_response(s) for s in sorted(raw_sets, key=lambda x: x.set_number)]
    completed_sets = sum(1 for s in set_responses if is_valid_completed_set(s))
    total_vol = sum((s.volume_kg for s in set_responses), Decimal("0.0")).quantize(Decimal("0.1"))

    return WorkoutSessionExerciseResponse(
        id=ex.id,
        workout_session_id=ex.workout_session_id,
        user_id=ex.user_id,
        exercise_id=ex.exercise_id,
        exercise_name_en_snapshot=ex.exercise_name_en_snapshot,
        exercise_name_tr_snapshot=ex.exercise_name_tr_snapshot,
        primary_muscle_group_snapshot=ex.primary_muscle_group_snapshot,
        equipment_snapshot=ex.equipment_snapshot,
        order_index=ex.order_index,
        rest_timer_seconds=ex.rest_timer_seconds,
        notes=ex.notes,
        sets=set_responses,
        completed_sets_count=completed_sets,
        total_volume_kg=total_vol,
        created_at=ex.created_at,
        updated_at=ex.updated_at,
    )


def build_session_detail_response(
    session: WorkoutSession,
    personal_records: list[PersonalRecordResponse] | None = None,
) -> WorkoutSessionDetailResponse:
    """Build complete WorkoutSessionDetailResponse with aggregations and PRs."""
    from sqlalchemy.orm import attributes

    state = attributes.instance_state(session)
    raw_exercises = session.session_exercises if "session_exercises" in state.dict else []

    ex_responses = [
        build_session_exercise_response(ex) for ex in sorted(raw_exercises, key=lambda x: x.order_index)
    ]
    completed_exercises = sum(1 for ex in ex_responses if ex.completed_sets_count > 0)
    completed_sets = sum(ex.completed_sets_count for ex in ex_responses)
    total_vol = sum((ex.total_volume_kg for ex in ex_responses), Decimal("0.0")).quantize(Decimal("0.1"))

    return WorkoutSessionDetailResponse(
        id=session.id,
        user_id=session.user_id,
        title=session.title,
        status=session.status,
        started_at=session.started_at,
        completed_at=session.completed_at,
        cancelled_at=session.cancelled_at,
        active_duration_seconds=session.active_duration_seconds,
        estimated_calories_burned_kcal=session.estimated_calories_burned_kcal,
        notes=session.notes,
        exercises=ex_responses,
        completed_exercise_count=completed_exercises,
        completed_set_count=completed_sets,
        total_volume_kg=total_vol,
        personal_records=personal_records or [],
        created_at=session.created_at,
        updated_at=session.updated_at,
    )


# ==============================================================================
# Exercise Catalog Services
# ==============================================================================


async def search_exercises(
    session: AsyncSession,
    user_id: uuid.UUID,
    query: str | None = None,
    muscle_group: str | None = None,
    equipment: str | None = None,
    category: str | None = None,
    limit: int = 50,
    offset: int = 0,
) -> list[Exercise]:
    """Search and browse exercises: global verified exercises plus user's custom exercises."""
    stmt = select(Exercise).where(
        or_(
            Exercise.created_by_user_id.is_(None),
            Exercise.created_by_user_id == user_id,
        )
    )

    if query:
        q_clean = f"%{query.strip()}%"
        stmt = stmt.where(or_(Exercise.name_en.ilike(q_clean), Exercise.name_tr.ilike(q_clean)))

    if muscle_group:
        stmt = stmt.where(Exercise.primary_muscle_group == muscle_group)

    if equipment:
        stmt = stmt.where(Exercise.equipment == equipment)

    if category:
        mapping = {
            "compound": "compound_strength",
            "isolation": "isolation_strength",
            "coreStability": "core_stability",
        }
        category = mapping.get(category, category)
        stmt = stmt.where(Exercise.category == category)

    stmt = stmt.order_by(Exercise.name_en.asc()).offset(offset).limit(limit)
    return list((await session.scalars(stmt)).all())


async def get_exercise(
    session: AsyncSession,
    user_id: uuid.UUID,
    exercise_id: uuid.UUID,
) -> Exercise:
    """Retrieve a single exercise accessible to the user."""
    stmt = select(Exercise).where(
        Exercise.id == exercise_id,
        or_(
            Exercise.created_by_user_id.is_(None),
            Exercise.created_by_user_id == user_id,
        ),
    )
    exercise = await session.scalar(stmt)
    if exercise is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Exercise not found or not accessible.",
        )
    return exercise


async def create_custom_exercise(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: ExerciseCreate,
) -> Exercise:
    """Create a user-owned custom exercise item."""
    await get_or_create_profile(session, user_id)

    exercise = Exercise(
        name_en=data.name_en,
        name_tr=data.name_tr,
        primary_muscle_group=data.primary_muscle_group,
        secondary_muscle_groups_json=data.secondary_muscle_groups,
        equipment=data.equipment,
        category=data.category,
        instructions_en=data.instructions_en,
        instructions_tr=data.instructions_tr,
        image_asset_path=data.image_asset_path,
        code=data.code,
        is_mock_catalog_item=False,
        created_by_user_id=user_id,
    )
    session.add(exercise)
    await session.flush()
    return exercise


async def update_custom_exercise(
    session: AsyncSession,
    user_id: uuid.UUID,
    exercise_id: uuid.UUID,
    data: ExerciseUpdate,
) -> Exercise:
    """Update a user-owned custom exercise. Global catalog exercises cannot be modified."""
    stmt = select(Exercise).where(Exercise.id == exercise_id)
    exercise = await session.scalar(stmt)
    if exercise is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Exercise not found.",
        )

    if exercise.created_by_user_id is None:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Global catalog exercises cannot be modified.",
        )

    if exercise.created_by_user_id != user_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Exercise not found or not owned by user.",
        )

    updates = data.model_dump(exclude_unset=True)
    if "secondary_muscle_groups" in updates:
        exercise.secondary_muscle_groups_json = updates.pop("secondary_muscle_groups")

    for field, val in updates.items():
        setattr(exercise, field, val)

    await session.flush()
    return exercise


async def delete_custom_exercise(
    session: AsyncSession,
    user_id: uuid.UUID,
    exercise_id: uuid.UUID,
) -> None:
    """Delete a user-owned custom exercise. Global catalog exercises cannot be deleted."""
    stmt = select(Exercise).where(Exercise.id == exercise_id)
    exercise = await session.scalar(stmt)
    if exercise is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Exercise not found.",
        )

    if exercise.created_by_user_id is None:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Global catalog exercises cannot be deleted.",
        )

    if exercise.created_by_user_id != user_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Exercise not found or not owned by user.",
        )

    await session.delete(exercise)
    await session.flush()


# ==============================================================================
# Workout Session Services
# ==============================================================================


async def start_workout_session(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: WorkoutSessionCreate,
) -> WorkoutSession:
    """Start a new active workout session, enforcing at most one in_progress session per user."""
    await get_or_create_profile(session, user_id)

    # Check for existing active session
    active_stmt = select(WorkoutSession.id).where(
        WorkoutSession.user_id == user_id,
        WorkoutSession.status == "in_progress",
    )
    if await session.scalar(active_stmt) is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="User already has an active workout session in progress.",
        )

    new_session = WorkoutSession(
        user_id=user_id,
        title=data.title,
        status="in_progress",
        started_at=data.started_at or utc_now(),
        notes=data.notes,
    )
    new_session.session_exercises = []

    try:
        async with session.begin_nested():
            session.add(new_session)
            await session.flush()
    except IntegrityError:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Concurrent request detected: user already has an active workout session.",
        )

    return new_session


async def get_workout_session(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_id: uuid.UUID,
    for_update: bool = False,
) -> WorkoutSession:
    """Retrieve a workout session ensuring user ownership."""
    stmt = select(WorkoutSession).where(
        WorkoutSession.id == session_id,
        WorkoutSession.user_id == user_id,
    )
    if for_update:
        stmt = stmt.with_for_update()

    session_obj = await session.scalar(stmt)
    if session_obj is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Workout session not found or not owned by user.",
        )
    return session_obj


async def list_workout_sessions(
    session: AsyncSession,
    user_id: uuid.UUID,
    status_filter: str | None = None,
    from_date: date | None = None,
    to_date: date | None = None,
    limit: int = 50,
    offset: int = 0,
) -> list[WorkoutSessionListItemResponse]:
    """List workout sessions for user with aggregated metrics and date filtering."""
    stmt = (
        select(WorkoutSession)
        .where(WorkoutSession.user_id == user_id)
        .options(
            selectinload(WorkoutSession.session_exercises).selectinload(WorkoutSessionExercise.sets),
        )
    )

    if status_filter:
        if status_filter not in ("in_progress", "completed", "cancelled"):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid status '{status_filter}'.",
            )
        stmt = stmt.where(WorkoutSession.status == status_filter)

    if from_date:
        stmt = stmt.where(func.date(WorkoutSession.started_at) >= from_date)

    if to_date:
        stmt = stmt.where(func.date(WorkoutSession.started_at) <= to_date)

    stmt = stmt.order_by(WorkoutSession.started_at.desc()).offset(offset).limit(limit)
    sessions = list((await session.scalars(stmt)).all())

    items = []
    for s in sessions:
        ex_count = len(s.session_exercises)
        completed_sets = 0
        vol = Decimal("0.0")
        for ex in s.session_exercises:
            for st in ex.sets:
                if is_valid_completed_set(st):
                    completed_sets += 1
                    vol += calculate_set_volume(st.weight_kg, st.reps, st.is_completed)

        items.append(
            WorkoutSessionListItemResponse(
                id=s.id,
                user_id=s.user_id,
                title=s.title,
                status=s.status,
                started_at=s.started_at,
                completed_at=s.completed_at,
                cancelled_at=s.cancelled_at,
                active_duration_seconds=s.active_duration_seconds,
                estimated_calories_burned_kcal=s.estimated_calories_burned_kcal,
                exercise_count=ex_count,
                completed_set_count=completed_sets,
                total_volume_kg=vol.quantize(Decimal("0.1")),
                created_at=s.created_at,
                updated_at=s.updated_at,
            )
        )
    return items


async def update_workout_session(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_id: uuid.UUID,
    data: WorkoutSessionUpdate,
) -> WorkoutSession:
    """Update title, notes, or active duration of an active workout session."""
    session_obj = await get_workout_session(session, user_id, session_id, for_update=True)

    if session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Workout session is already '{session_obj.status}' and cannot be modified.",
        )

    updates = data.model_dump(exclude_unset=True)
    for field, val in updates.items():
        setattr(session_obj, field, val)

    await session.flush()
    return session_obj


async def complete_workout_session(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_id: uuid.UUID,
    data: WorkoutSessionCompleteRequest,
) -> tuple[WorkoutSession, list[PersonalRecordResponse]]:
    """Complete an in-progress workout session and evaluate personal records."""
    session_obj = await get_workout_session(session, user_id, session_id, for_update=True)

    if session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Workout session is already '{session_obj.status}' and cannot be completed.",
        )

    now = data.completed_at or utc_now()
    if session_obj.started_at:
        from datetime import timezone
        now_cmp = now if now.tzinfo is not None else now.replace(tzinfo=timezone.utc)
        started_cmp = (
            session_obj.started_at
            if session_obj.started_at.tzinfo is not None
            else session_obj.started_at.replace(tzinfo=timezone.utc)
        )
        if now_cmp < started_cmp:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Session completion timestamp cannot be earlier than session start timestamp.",
            )

    session_obj.status = "completed"
    session_obj.completed_at = now

    if data.active_duration_seconds is not None:
        session_obj.active_duration_seconds = max(0, data.active_duration_seconds)

    if data.notes is not None:
        session_obj.notes = data.notes

    await session.flush()

    # Calculate all-time PRs for user
    prs = await calculate_user_personal_records(session, user_id)
    return session_obj, prs


async def discard_workout_session(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_id: uuid.UUID,
) -> WorkoutSession:
    """Discard an in-progress workout session, marking it cancelled."""
    session_obj = await get_workout_session(session, user_id, session_id, for_update=True)

    if session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Workout session is already '{session_obj.status}' and cannot be discarded.",
        )

    session_obj.status = "cancelled"
    session_obj.cancelled_at = utc_now()
    await session.flush()
    return session_obj


async def delete_workout_session(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_id: uuid.UUID,
) -> None:
    """Delete a workout session owned by user. Cascades to exercises and sets."""
    session_obj = await get_workout_session(session, user_id, session_id, for_update=True)
    await session.delete(session_obj)
    await session.flush()


# ==============================================================================
# Workout Exercise Services
# ==============================================================================


async def add_session_exercise(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_id: uuid.UUID,
    data: WorkoutSessionExerciseCreate,
) -> WorkoutSessionExercise:
    """Add an exercise block with snapshots to an in-progress workout session."""
    session_obj = await get_workout_session(session, user_id, session_id, for_update=True)

    if session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cannot add exercises: workout session is already '{session_obj.status}'.",
        )

    exercise = await get_exercise(session, user_id, data.exercise_id)

    # Determine order index
    if data.order_index is not None:
        target_order = data.order_index
    else:
        max_order_stmt = select(func.coalesce(func.max(WorkoutSessionExercise.order_index), -1)).where(
            WorkoutSessionExercise.workout_session_id == session_id
        )
        target_order = (await session.scalar(max_order_stmt)) + 1

    session_exercise = WorkoutSessionExercise(
        workout_session_id=session_id,
        user_id=user_id,
        exercise_id=exercise.id,
        exercise_name_en_snapshot=exercise.name_en,
        exercise_name_tr_snapshot=exercise.name_tr,
        primary_muscle_group_snapshot=exercise.primary_muscle_group,
        equipment_snapshot=exercise.equipment,
        order_index=target_order,
        rest_timer_seconds=data.rest_timer_seconds,
        notes=data.notes,
    )
    session.add(session_exercise)
    await session.flush()
    return session_exercise


async def update_session_exercise(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_exercise_id: uuid.UUID,
    data: WorkoutSessionExerciseUpdate,
) -> WorkoutSessionExercise:
    """Update order, rest timer, or notes on an exercise in an active session."""
    stmt = (
        select(WorkoutSessionExercise)
        .join(WorkoutSession, WorkoutSessionExercise.workout_session_id == WorkoutSession.id)
        .where(
            WorkoutSessionExercise.id == session_exercise_id,
            WorkoutSessionExercise.user_id == user_id,
        )
        .options(selectinload(WorkoutSessionExercise.sets))
    )
    session_exercise = await session.scalar(stmt)
    if session_exercise is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Workout session exercise not found or not owned by user.",
        )

    session_obj = await session.get(WorkoutSession, session_exercise.workout_session_id, with_for_update=True)
    if session_obj is None or session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Cannot update exercise: parent workout session is not in progress.",
        )

    updates = data.model_dump(exclude_unset=True)
    for field, val in updates.items():
        setattr(session_exercise, field, val)

    await session.flush()
    return session_exercise


async def delete_session_exercise(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_exercise_id: uuid.UUID,
) -> None:
    """Delete an exercise block from an active workout session."""
    stmt = select(WorkoutSessionExercise).where(
        WorkoutSessionExercise.id == session_exercise_id,
        WorkoutSessionExercise.user_id == user_id,
    )
    session_exercise = await session.scalar(stmt)
    if session_exercise is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Workout session exercise not found or not owned by user.",
        )

    session_obj = await session.get(WorkoutSession, session_exercise.workout_session_id, with_for_update=True)
    if session_obj is None or session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Cannot delete exercise: parent workout session is not in progress.",
        )

    await session.delete(session_exercise)
    await session.flush()


# ==============================================================================
# Workout Set Services
# ==============================================================================


async def add_workout_set(
    session: AsyncSession,
    user_id: uuid.UUID,
    session_exercise_id: uuid.UUID,
    data: WorkoutSetCreate,
) -> WorkoutSet:
    """Add a workout set to a session exercise in an in-progress workout session."""
    ex_stmt = select(WorkoutSessionExercise).where(
        WorkoutSessionExercise.id == session_exercise_id,
        WorkoutSessionExercise.user_id == user_id,
    )
    session_exercise = await session.scalar(ex_stmt)
    if session_exercise is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Workout session exercise not found or not owned by user.",
        )

    session_obj = await session.get(WorkoutSession, session_exercise.workout_session_id, with_for_update=True)
    if session_obj is None or session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Cannot add set: parent workout session is not in progress.",
        )

    # Determine set number
    if data.set_number is not None:
        target_set_num = data.set_number
    else:
        max_set_stmt = select(func.coalesce(func.max(WorkoutSet.set_number), 0)).where(
            WorkoutSet.workout_session_exercise_id == session_exercise_id
        )
        target_set_num = (await session.scalar(max_set_stmt)) + 1

    completed_at = utc_now() if data.is_completed else None

    workout_set = WorkoutSet(
        workout_session_exercise_id=session_exercise_id,
        user_id=user_id,
        set_number=target_set_num,
        set_type=data.set_type,
        weight_kg=data.weight_kg,
        reps=data.reps,
        duration_seconds=data.duration_seconds,
        rpe=data.rpe,
        rest_seconds_target=data.rest_seconds_target,
        is_completed=data.is_completed,
        completed_at=completed_at,
    )
    session.add(workout_set)
    await session.flush()
    return workout_set


async def update_workout_set(
    session: AsyncSession,
    user_id: uuid.UUID,
    set_id: uuid.UUID,
    data: WorkoutSetUpdate,
) -> WorkoutSet:
    """Update metrics, repetitions, or completion state of a workout set."""
    stmt = (
        select(WorkoutSet, WorkoutSessionExercise.workout_session_id)
        .join(WorkoutSessionExercise, WorkoutSet.workout_session_exercise_id == WorkoutSessionExercise.id)
        .where(
            WorkoutSet.id == set_id,
            WorkoutSet.user_id == user_id,
        )
    )
    row = (await session.execute(stmt)).one_or_none()
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Workout set not found or not owned by user.",
        )

    workout_set, parent_session_id = row
    session_obj = await session.get(WorkoutSession, parent_session_id, with_for_update=True)
    if session_obj is None or session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Cannot modify set: parent workout session is not in progress.",
        )

    updates = data.model_dump(exclude_unset=True)

    if "is_completed" in updates:
        new_status = updates["is_completed"]
        if new_status and not workout_set.is_completed:
            workout_set.completed_at = utc_now()
        elif not new_status:
            workout_set.completed_at = None
        workout_set.is_completed = new_status
        updates.pop("is_completed")

    for field, val in updates.items():
        setattr(workout_set, field, val)

    await session.flush()
    return workout_set


async def delete_workout_set(
    session: AsyncSession,
    user_id: uuid.UUID,
    set_id: uuid.UUID,
) -> None:
    """Delete a workout set from an active session exercise."""
    stmt = (
        select(WorkoutSet, WorkoutSessionExercise.workout_session_id)
        .join(WorkoutSessionExercise, WorkoutSet.workout_session_exercise_id == WorkoutSessionExercise.id)
        .where(
            WorkoutSet.id == set_id,
            WorkoutSet.user_id == user_id,
        )
    )
    row = (await session.execute(stmt)).one_or_none()
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Workout set not found or not owned by user.",
        )

    workout_set, parent_session_id = row
    session_obj = await session.get(WorkoutSession, parent_session_id, with_for_update=True)
    if session_obj is None or session_obj.status != "in_progress":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Cannot delete set: parent workout session is not in progress.",
        )

    await session.delete(workout_set)
    await session.flush()


# ==============================================================================
# Personal Records Engine
# ==============================================================================


async def calculate_user_personal_records(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> list[PersonalRecordResponse]:
    """Calculate all-time Personal Records across completed sessions for the user.

    Uses Epley formula for estimated 1RM, directly recorded heaviest weight, and max single-set volume.
    Excludes warmup sets, incomplete sets, and zero external-load sets.
    Ties preserve earlier achievements deterministically.
    """
    stmt = (
        select(WorkoutSet, WorkoutSessionExercise, WorkoutSession)
        .join(WorkoutSessionExercise, WorkoutSet.workout_session_exercise_id == WorkoutSessionExercise.id)
        .join(WorkoutSession, WorkoutSessionExercise.workout_session_id == WorkoutSession.id)
        .where(
            WorkoutSet.user_id == user_id,
            WorkoutSession.status == "completed",
            WorkoutSet.is_completed.is_(True),
            WorkoutSet.set_type != "warmup",
            WorkoutSet.weight_kg.is_not(None),
            WorkoutSet.weight_kg > 0,
            WorkoutSet.reps.is_not(None),
            WorkoutSet.reps >= 1,
        )
        .order_by(WorkoutSession.started_at.asc(), WorkoutSet.set_number.asc())
    )
    rows = (await session.execute(stmt)).all()

    records_map: dict[uuid.UUID, PersonalRecordResponse] = {}

    for st, ex, s in rows:
        s_date = s.started_at.date()
        ex_id = ex.exercise_id or ex.id
        name_en = ex.exercise_name_en_snapshot
        name_tr = ex.exercise_name_tr_snapshot

        w = st.weight_kg
        r = st.reps
        set_vol = (w * r).quantize(Decimal("0.1"))
        if r == 1:
            est_1rm = w.quantize(Decimal("0.1"))
        else:
            est_1rm = (w * (Decimal("1.0") + (Decimal(r) / Decimal("30.0")))).quantize(Decimal("0.1"))

        if ex_id not in records_map:
            records_map[ex_id] = PersonalRecordResponse(
                exercise_id=ex_id,
                exercise_name_en=name_en,
                exercise_name_tr=name_tr,
                max_weight_kg=w,
                reps_at_max_weight=r,
                max_set_volume_kg=set_vol,
                estimated_one_rep_max_kg=est_1rm,
                achieved_date=s_date,
            )
        else:
            cur = records_map[ex_id]
            # Deterministic weight tie-breaking: only beat if heavier or same weight with more reps
            is_heavier = (w > cur.max_weight_kg) or (w == cur.max_weight_kg and r > cur.reps_at_max_weight)
            next_weight = w if is_heavier else cur.max_weight_kg
            next_reps = r if is_heavier else cur.reps_at_max_weight
            next_date = s_date if is_heavier else cur.achieved_date

            next_vol = max(set_vol, cur.max_set_volume_kg)
            next_1rm = max(est_1rm, cur.estimated_one_rep_max_kg)

            records_map[ex_id] = PersonalRecordResponse(
                exercise_id=ex_id,
                exercise_name_en=name_en,
                exercise_name_tr=name_tr,
                max_weight_kg=next_weight,
                reps_at_max_weight=next_reps,
                max_set_volume_kg=next_vol,
                estimated_one_rep_max_kg=next_1rm,
                achieved_date=next_date,
            )

    return sorted(list(records_map.values()), key=lambda x: x.exercise_name_en)
