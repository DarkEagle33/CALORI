"""FastAPI router for Workout: Exercise Catalog, Sessions, Session Exercises, Sets, and Personal Records."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.schemas.workout import (
    ExerciseCreate,
    ExerciseResponse,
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
from app.services import (
    add_session_exercise,
    add_workout_set,
    build_session_detail_response,
    calculate_user_personal_records,
    complete_workout_session,
    create_custom_exercise,
    delete_custom_exercise,
    delete_session_exercise,
    delete_workout_session,
    delete_workout_set,
    discard_workout_session,
    get_exercise,
    get_workout_session,
    list_workout_sessions,
    search_exercises,
    start_workout_session,
    update_custom_exercise,
    update_session_exercise,
    update_workout_session,
    update_workout_set,
)
from app.services.workout_service import (
    build_session_exercise_response,
    build_workout_set_response,
)

router = APIRouter(prefix="/workouts", tags=["workouts"])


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


# ==============================================================================
# Exercise Catalog Endpoints
# ==============================================================================


@router.get("/exercises", response_model=list[ExerciseResponse])
async def list_exercises(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    query: Annotated[str | None, Query(description="Search by EN or TR name")] = None,
    muscle_group: Annotated[str | None, Query(description="Filter by primary muscle group")] = None,
    equipment: Annotated[str | None, Query(description="Filter by equipment")] = None,
    category: Annotated[str | None, Query(description="Filter by category")] = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[ExerciseResponse]:
    """Search and browse exercises: verified global catalog items and owned custom exercises."""
    user_id = _parse_user_uuid(current_user)
    items = await search_exercises(
        session=session,
        user_id=user_id,
        query=query,
        muscle_group=muscle_group,
        equipment=equipment,
        category=category,
        limit=limit,
        offset=offset,
    )
    return [ExerciseResponse.model_validate(item) for item in items]


@router.get("/exercises/{exercise_id}", response_model=ExerciseResponse)
async def get_exercise_item(
    exercise_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> ExerciseResponse:
    """Retrieve details for a single accessible exercise."""
    user_id = _parse_user_uuid(current_user)
    item = await get_exercise(session, user_id, exercise_id)
    return ExerciseResponse.model_validate(item)


@router.post("/exercises", response_model=ExerciseResponse, status_code=status.HTTP_201_CREATED)
async def create_exercise_item(
    payload: ExerciseCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> ExerciseResponse:
    """Create a user-owned custom exercise item."""
    user_id = _parse_user_uuid(current_user)
    item = await create_custom_exercise(session, user_id, payload)
    await session.commit()
    return ExerciseResponse.model_validate(item)


@router.patch("/exercises/{exercise_id}", response_model=ExerciseResponse)
async def update_exercise_item(
    exercise_id: uuid.UUID,
    payload: ExerciseUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> ExerciseResponse:
    """Update a user-owned custom exercise. Global catalog exercises cannot be modified."""
    user_id = _parse_user_uuid(current_user)
    item = await update_custom_exercise(session, user_id, exercise_id, payload)
    await session.commit()
    return ExerciseResponse.model_validate(item)


@router.delete("/exercises/{exercise_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_exercise_item(
    exercise_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete a user-owned custom exercise. Global catalog exercises cannot be deleted."""
    user_id = _parse_user_uuid(current_user)
    await delete_custom_exercise(session, user_id, exercise_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ==============================================================================
# Workout Session Endpoints
# ==============================================================================


@router.get("/sessions", response_model=list[WorkoutSessionListItemResponse])
async def list_sessions(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    status_filter: Annotated[str | None, Query(alias="status", description="Filter by status")] = None,
    from_date: Annotated[date | None, Query(description="Filter from started_at date YYYY-MM-DD")] = None,
    to_date: Annotated[date | None, Query(description="Filter to started_at date YYYY-MM-DD")] = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[WorkoutSessionListItemResponse]:
    """List workout sessions for the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    return await list_workout_sessions(
        session=session,
        user_id=user_id,
        status_filter=status_filter,
        from_date=from_date,
        to_date=to_date,
        limit=limit,
        offset=offset,
    )


@router.get("/sessions/{session_id}", response_model=WorkoutSessionDetailResponse)
async def get_session_item(
    session_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSessionDetailResponse:
    """Retrieve full workout session details including exercises, sets, volume, and PRs."""
    user_id = _parse_user_uuid(current_user)
    session_obj = await get_workout_session(session, user_id, session_id)
    prs = await calculate_user_personal_records(session, user_id)
    return build_session_detail_response(session_obj, prs)


@router.post("/sessions", response_model=WorkoutSessionDetailResponse, status_code=status.HTTP_201_CREATED)
async def start_session(
    payload: WorkoutSessionCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSessionDetailResponse:
    """Start a new in-progress workout session. Only one active session is allowed per user."""
    user_id = _parse_user_uuid(current_user)
    session_obj = await start_workout_session(session, user_id, payload)
    resp = build_session_detail_response(session_obj)
    await session.commit()
    return resp


@router.patch("/sessions/{session_id}", response_model=WorkoutSessionDetailResponse)
async def update_session(
    session_id: uuid.UUID,
    payload: WorkoutSessionUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSessionDetailResponse:
    """Update title, duration, or notes on an in-progress workout session."""
    user_id = _parse_user_uuid(current_user)
    session_obj = await update_workout_session(session, user_id, session_id, payload)
    resp = build_session_detail_response(session_obj)
    await session.commit()
    return resp


@router.post("/sessions/{session_id}/complete", response_model=WorkoutSessionDetailResponse)
async def complete_session(
    session_id: uuid.UUID,
    payload: WorkoutSessionCompleteRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSessionDetailResponse:
    """Complete an in-progress workout session, finalizing duration and personal records."""
    user_id = _parse_user_uuid(current_user)
    session_obj, prs = await complete_workout_session(session, user_id, session_id, payload)
    resp = build_session_detail_response(session_obj, prs)
    await session.commit()
    return resp


@router.post("/sessions/{session_id}/discard", response_model=WorkoutSessionDetailResponse)
async def discard_session(
    session_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSessionDetailResponse:
    """Discard an in-progress workout session, marking it cancelled."""
    user_id = _parse_user_uuid(current_user)
    session_obj = await discard_workout_session(session, user_id, session_id)
    resp = build_session_detail_response(session_obj)
    await session.commit()
    return resp


@router.delete("/sessions/{session_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_session_item(
    session_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete a workout session (in-progress, completed, or cancelled) owned by the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    await delete_workout_session(session, user_id, session_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ==============================================================================
# Workout Exercise Endpoints
# ==============================================================================


@router.post("/sessions/{session_id}/exercises", response_model=WorkoutSessionExerciseResponse, status_code=status.HTTP_201_CREATED)
async def add_exercise_to_session(
    session_id: uuid.UUID,
    payload: WorkoutSessionExerciseCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSessionExerciseResponse:
    """Add an exercise block with snapshots to an active workout session."""
    user_id = _parse_user_uuid(current_user)
    ex_obj = await add_session_exercise(session, user_id, session_id, payload)
    resp = build_session_exercise_response(ex_obj)
    await session.commit()
    return resp


@router.patch("/session-exercises/{session_exercise_id}", response_model=WorkoutSessionExerciseResponse)
async def update_exercise_in_session(
    session_exercise_id: uuid.UUID,
    payload: WorkoutSessionExerciseUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSessionExerciseResponse:
    """Update order index, rest timer, or notes on an exercise block."""
    user_id = _parse_user_uuid(current_user)
    ex_obj = await update_session_exercise(session, user_id, session_exercise_id, payload)
    resp = build_session_exercise_response(ex_obj)
    await session.commit()
    return resp


@router.delete("/session-exercises/{session_exercise_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_exercise_from_session(
    session_exercise_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete an exercise block from an active workout session."""
    user_id = _parse_user_uuid(current_user)
    await delete_session_exercise(session, user_id, session_exercise_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ==============================================================================
# Workout Set Endpoints
# ==============================================================================


@router.post("/session-exercises/{session_exercise_id}/sets", response_model=WorkoutSetResponse, status_code=status.HTTP_201_CREATED)
async def add_set_to_exercise(
    session_exercise_id: uuid.UUID,
    payload: WorkoutSetCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSetResponse:
    """Add a workout set to a session exercise block."""
    user_id = _parse_user_uuid(current_user)
    set_obj = await add_workout_set(session, user_id, session_exercise_id, payload)
    resp = build_workout_set_response(set_obj)
    await session.commit()
    return resp


@router.patch("/sets/{set_id}", response_model=WorkoutSetResponse)
async def update_set(
    set_id: uuid.UUID,
    payload: WorkoutSetUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> WorkoutSetResponse:
    """Update metrics, reps, weight, or completion status of a workout set."""
    user_id = _parse_user_uuid(current_user)
    set_obj = await update_workout_set(session, user_id, set_id, payload)
    resp = build_workout_set_response(set_obj)
    await session.commit()
    return resp


@router.delete("/sets/{set_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_set(
    set_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete a workout set from an active workout session."""
    user_id = _parse_user_uuid(current_user)
    await delete_workout_set(session, user_id, set_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ==============================================================================
# Personal Records Endpoint
# ==============================================================================


@router.get("/personal-records", response_model=list[PersonalRecordResponse])
async def list_personal_records(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> list[PersonalRecordResponse]:
    """Retrieve all-time personal records across completed workout sessions."""
    user_id = _parse_user_uuid(current_user)
    return await calculate_user_personal_records(session, user_id)
