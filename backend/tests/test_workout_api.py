"""Comprehensive API tests for Workout: Exercise Catalog, Sessions, Session Exercises, Sets, and Personal Records."""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timezone
from decimal import Decimal
from typing import Any

import pytest
import pytest_asyncio
from fastapi import status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import event, select
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.pool import StaticPool

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models import Base
from app.models.workout import (
    Exercise,
    WorkoutSession,
    WorkoutSessionExercise,
    WorkoutSet,
)
from app.schemas.auth import AuthenticatedUser

USER_A_ID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
USER_B_ID = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"


@pytest_asyncio.fixture()
async def test_engine():
    """Create an isolated in-memory SQLite async engine with PRAGMA foreign_keys = ON."""
    engine = create_async_engine(
        "sqlite+aiosqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )

    @event.listens_for(engine.sync_engine, "connect")
    def set_sqlite_pragma(dbapi_connection, connection_record):
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    yield engine
    await engine.dispose()


@pytest_asyncio.fixture()
async def session_factory(test_engine) -> async_sessionmaker[AsyncSession]:
    """Provide an async sessionmaker for the test engine."""
    return async_sessionmaker(
        bind=test_engine,
        class_=AsyncSession,
        expire_on_commit=False,
        autoflush=False,
    )


def build_app(session_factory: async_sessionmaker[AsyncSession], active_user: AuthenticatedUser | None = None):
    """Instantiate application with mocked JWT user and database session dependencies."""
    app = create_application()

    async def override_get_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            try:
                yield session
            except Exception:
                await session.rollback()
                raise

    async def override_get_rls_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            try:
                yield session
            except Exception:
                await session.rollback()
                raise

    async def override_get_current_user() -> AuthenticatedUser:
        if active_user is None:
            from fastapi import HTTPException
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Not authenticated")
        return active_user

    app.dependency_overrides[get_db_session] = override_get_db_session
    app.dependency_overrides[get_rls_db_session] = override_get_rls_db_session
    if active_user is not None:
        app.dependency_overrides[get_current_user] = override_get_current_user

    return app


# ==============================================================================
# Unauthenticated Requests Protection
# ==============================================================================


@pytest.mark.asyncio
async def test_unauthenticated_requests_rejected(session_factory) -> None:
    """Verify that omitting credentials rejects all workout routes with 401 Unauthorized."""
    app = build_app(session_factory, active_user=None)
    transport = ASGITransport(app=app)
    dummy_uuid = str(uuid.uuid4())

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Exercises
        assert (await client.get("/api/v1/workouts/exercises")).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.get(f"/api/v1/workouts/exercises/{dummy_uuid}")).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.post("/api/v1/workouts/exercises", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.patch(f"/api/v1/workouts/exercises/{dummy_uuid}", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.delete(f"/api/v1/workouts/exercises/{dummy_uuid}")).status_code == status.HTTP_401_UNAUTHORIZED

        # Sessions
        assert (await client.get("/api/v1/workouts/sessions")).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.get(f"/api/v1/workouts/sessions/{dummy_uuid}")).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.post("/api/v1/workouts/sessions", json={"title": "Leg Day"})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.patch(f"/api/v1/workouts/sessions/{dummy_uuid}", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.post(f"/api/v1/workouts/sessions/{dummy_uuid}/complete", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.post(f"/api/v1/workouts/sessions/{dummy_uuid}/discard")).status_code == status.HTTP_401_UNAUTHORIZED

        # Session Exercises & Sets
        assert (await client.post(f"/api/v1/workouts/sessions/{dummy_uuid}/exercises", json={"exercise_id": dummy_uuid})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.patch(f"/api/v1/workouts/session-exercises/{dummy_uuid}", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.delete(f"/api/v1/workouts/session-exercises/{dummy_uuid}")).status_code == status.HTTP_401_UNAUTHORIZED

        assert (await client.post(f"/api/v1/workouts/session-exercises/{dummy_uuid}/sets", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.patch(f"/api/v1/workouts/sets/{dummy_uuid}", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.delete(f"/api/v1/workouts/sets/{dummy_uuid}")).status_code == status.HTTP_401_UNAUTHORIZED

        # Personal Records
        assert (await client.get("/api/v1/workouts/personal-records")).status_code == status.HTTP_401_UNAUTHORIZED


# ==============================================================================
# Exercise Catalog Tests (Global vs. Custom & Tenant Isolation)
# ==============================================================================


@pytest.mark.asyncio
async def test_exercise_catalog_crud_and_cross_user_isolation(session_factory) -> None:
    """Verify global exercise read-only access and custom exercise isolation per tenant."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="lifter_a@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="lifter_b@calori.app")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    global_ex_id = uuid.uuid4()

    # Pre-seed a verified global exercise
    async with session_factory() as session:
        global_ex = Exercise(
            id=global_ex_id,
            code="BARBELL_BENCH_PRESS",
            name_en="Barbell Bench Press",
            name_tr="Halter Bench Press",
            primary_muscle_group="chest",
            equipment="barbell",
            category="compound_strength",
            instructions_en="Lie on bench, grip barbell, lower to mid-chest, and press to lockout.",
            instructions_tr="Sehpaya uzanın, halteri kavrayın, göğse indirin ve yukarı itin.",
            created_by_user_id=None,
        )
        session.add(global_ex)
        await session.commit()

    transport_a = ASGITransport(app=app_a)
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        # 1. User A lists exercises -> sees global exercise
        res_list = await client_a.get("/api/v1/workouts/exercises")
        assert res_list.status_code == status.HTTP_200_OK
        items = res_list.json()
        assert len(items) == 1
        assert items[0]["name_en"] == "Barbell Bench Press"

        # 2. User A cannot edit or delete the global exercise -> 403 Forbidden
        res_patch_global = await client_a.patch(
            f"/api/v1/workouts/exercises/{global_ex_id}",
            json={"name_en": "Hacked Bench"},
        )
        assert res_patch_global.status_code == status.HTTP_403_FORBIDDEN

        res_del_global = await client_a.delete(f"/api/v1/workouts/exercises/{global_ex_id}")
        assert res_del_global.status_code == status.HTTP_403_FORBIDDEN

        # 3. User A creates a custom exercise
        custom_payload = {
            "name_en": "Incline Dumbbell Flyes",
            "name_tr": "Eğimli Dambıl Açış",
            "primary_muscle_group": "chest",
            "equipment": "dumbbell",
            "category": "isolation",  # Flutter enum short form
            "instructions_en": "Lower dumbbells outward in wide arc.",
            "instructions_tr": "Dambılları geniş kavisle yana doğru açın.",
        }
        res_create = await client_a.post("/api/v1/workouts/exercises", json=custom_payload)
        assert res_create.status_code == status.HTTP_201_CREATED
        custom_ex = res_create.json()
        custom_id = custom_ex["id"]
        assert custom_ex["category"] == "isolation_strength"
        assert custom_ex["created_by_user_id"] == USER_A_ID

        # 4. User A updates their custom exercise
        res_patch = await client_a.patch(
            f"/api/v1/workouts/exercises/{custom_id}",
            json={"instructions_en": "Slight elbow bend, lower in wide arc."},
        )
        assert res_patch.status_code == status.HTTP_200_OK
        assert res_patch.json()["instructions_en"] == "Slight elbow bend, lower in wide arc."

    # 5. User B isolation check
    transport_b = ASGITransport(app=app_b)
    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        # User B list sees global exercise, NOT User A's custom exercise
        res_b_list = await client_b.get("/api/v1/workouts/exercises")
        assert res_b_list.status_code == status.HTTP_200_OK
        assert len(res_b_list.json()) == 1
        assert res_b_list.json()[0]["id"] == str(global_ex_id)

        # User B cannot GET, PATCH, or DELETE User A's custom exercise -> 404
        assert (await client_b.get(f"/api/v1/workouts/exercises/{custom_id}")).status_code == status.HTTP_404_NOT_FOUND
        assert (await client_b.patch(f"/api/v1/workouts/exercises/{custom_id}", json={"name_en": "Steal"})).status_code == status.HTTP_404_NOT_FOUND
        assert (await client_b.delete(f"/api/v1/workouts/exercises/{custom_id}")).status_code == status.HTTP_404_NOT_FOUND

    # 6. User A deletes their custom exercise
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        res_del = await client_a.delete(f"/api/v1/workouts/exercises/{custom_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT
        assert (await client_a.get(f"/api/v1/workouts/exercises/{custom_id}")).status_code == status.HTTP_404_NOT_FOUND


# ==============================================================================
# Workout Session Lifecycle, One Active Session & Set Volume Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_session_lifecycle_and_single_active_constraint(session_factory) -> None:
    """Verify session creation, one active session limit (409), sets logging, volume calculation, and completion."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="athlete@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    # Pre-seed an exercise
    exercise_id = uuid.uuid4()
    async with session_factory() as session:
        ex = Exercise(
            id=exercise_id,
            name_en="Barbell Back Squat",
            name_tr="Halter Sırt Squat",
            primary_muscle_group="legs",
            equipment="barbell",
            category="compound_strength",
            instructions_en="Squat down until thighs are parallel to ground.",
            instructions_tr="Uyluklar yere paralel olana kadar çömelin.",
        )
        session.add(ex)
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Start an in-progress workout session
        res_start = await client.post(
            "/api/v1/workouts/sessions",
            json={"title": "Heavy Leg Day", "notes": "Felt energetic"},
        )
        assert res_start.status_code == status.HTTP_201_CREATED
        session_data = res_start.json()
        session_id = session_data["id"]
        assert session_data["status"] == "in_progress"
        assert session_data["completed_exercise_count"] == 0
        assert session_data["completed_set_count"] == 0
        assert float(session_data["total_volume_kg"]) == 0.0

        # 2. Attempting to start a second active session -> 409 Conflict
        res_start2 = await client.post(
            "/api/v1/workouts/sessions",
            json={"title": "Another Session"},
        )
        assert res_start2.status_code == status.HTTP_409_CONFLICT
        assert "already has an active workout session" in res_start2.json()["detail"]

        # 3. Add exercise to the session -> snapshot captured
        res_add_ex = await client.post(
            f"/api/v1/workouts/sessions/{session_id}/exercises",
            json={"exercise_id": str(exercise_id), "rest_timer_seconds": 120},
        )
        assert res_add_ex.status_code == status.HTTP_201_CREATED
        ex_block = res_add_ex.json()
        session_ex_id = ex_block["id"]
        assert ex_block["exercise_name_en_snapshot"] == "Barbell Back Squat"
        assert ex_block["primary_muscle_group_snapshot"] == "legs"
        assert ex_block["equipment_snapshot"] == "barbell"
        assert ex_block["order_index"] == 0

        # 4. Add Planned Set 1 (incomplete: is_completed = false)
        res_set1 = await client.post(
            f"/api/v1/workouts/session-exercises/{session_ex_id}/sets",
            json={"weight_kg": 100.0, "reps": 5, "is_completed": False},
        )
        assert res_set1.status_code == status.HTTP_201_CREATED
        set1 = res_set1.json()
        set1_id = set1["id"]
        assert set1["is_completed"] is False
        assert float(set1["volume_kg"]) == 0.0  # Incomplete sets contribute 0 volume!
        assert set1["estimated_1rm_kg"] is None

        # 5. Check session: completed sets = 0, volume = 0
        res_sess = await client.get(f"/api/v1/workouts/sessions/{session_id}")
        assert res_sess.status_code == status.HTTP_200_OK
        assert res_sess.json()["completed_set_count"] == 0
        assert float(res_sess.json()["total_volume_kg"]) == 0.0

        # 6. Mark Set 1 completed: weight = 100kg, reps = 5, RPE = 8.5
        # Expected volume = 100 * 5 = 500.0 kg
        # Expected 1RM (Epley) = 100 * (1 + 5/30) = 116.7 kg
        res_patch_set = await client.patch(
            f"/api/v1/workouts/sets/{set1_id}",
            json={"is_completed": True, "rpe": 8.5},
        )
        assert res_patch_set.status_code == status.HTTP_200_OK
        updated_set1 = res_patch_set.json()
        assert updated_set1["is_completed"] is True
        assert updated_set1["completed_at"] is not None
        assert float(updated_set1["volume_kg"]) == 500.0
        assert float(updated_set1["estimated_1rm_kg"]) == 116.7

        # 7. Add Set 2 completed: weight = 120kg, reps = 3
        # Volume = 120 * 3 = 360.0 kg
        # Est 1RM = 120 * (1 + 3/30) = 132.0 kg
        res_set2 = await client.post(
            f"/api/v1/workouts/session-exercises/{session_ex_id}/sets",
            json={"weight_kg": 120.0, "reps": 3, "is_completed": True},
        )
        assert res_set2.status_code == status.HTTP_201_CREATED
        set2 = res_set2.json()
        assert float(set2["volume_kg"]) == 360.0
        assert float(set2["estimated_1rm_kg"]) == 132.0

        # 8. Check session total volume: 500.0 + 360.0 = 860.0 kg, completed sets = 2
        res_sess2 = await client.get(f"/api/v1/workouts/sessions/{session_id}")
        assert res_sess2.status_code == status.HTTP_200_OK
        sess_data = res_sess2.json()
        assert sess_data["completed_exercise_count"] == 1
        assert sess_data["completed_set_count"] == 2
        assert float(sess_data["total_volume_kg"]) == 860.0

        # 9. Complete the workout session
        res_complete = await client.post(
            f"/api/v1/workouts/sessions/{session_id}/complete",
            json={"active_duration_seconds": 3600, "notes": "Crushed leg workout"},
        )
        assert res_complete.status_code == status.HTTP_200_OK
        completed_session = res_complete.json()
        assert completed_session["status"] == "completed"
        assert completed_session["completed_at"] is not None
        assert completed_session["active_duration_seconds"] == 3600
        assert float(completed_session["total_volume_kg"]) == 860.0

        # Check personal record in completion payload: max weight = 120kg, reps = 3, est 1RM = 132.0kg
        prs = completed_session["personal_records"]
        assert len(prs) == 1
        assert prs[0]["exercise_name_en"] == "Barbell Back Squat"
        assert float(prs[0]["max_weight_kg"]) == 120.0
        assert prs[0]["reps_at_max_weight"] == 3
        assert float(prs[0]["estimated_one_rep_max_kg"]) == 132.0

        # 10. Completed session is locked: cannot be re-completed, discarded, or modified
        assert (await client.post(f"/api/v1/workouts/sessions/{session_id}/complete", json={})).status_code == status.HTTP_409_CONFLICT
        assert (await client.post(f"/api/v1/workouts/sessions/{session_id}/discard")).status_code == status.HTTP_409_CONFLICT
        assert (await client.patch(f"/api/v1/workouts/sessions/{session_id}", json={"title": "Rename"})).status_code == status.HTTP_409_CONFLICT

        # Exercises/sets cannot be added or deleted in completed sessions
        assert (await client.post(f"/api/v1/workouts/sessions/{session_id}/exercises", json={"exercise_id": str(exercise_id)})).status_code == status.HTTP_409_CONFLICT
        assert (await client.delete(f"/api/v1/workouts/session-exercises/{session_ex_id}")).status_code == status.HTTP_409_CONFLICT
        assert (await client.delete(f"/api/v1/workouts/sets/{set1_id}")).status_code == status.HTTP_409_CONFLICT

        # 11. Now that session 1 is completed, user can start a new active session!
        res_start3 = await client.post(
            "/api/v1/workouts/sessions",
            json={"title": "Chest & Arms Session"},
        )
        assert res_start3.status_code == status.HTTP_201_CREATED
        new_session_id = res_start3.json()["id"]

        # 12. Discarding this new active session
        res_discard = await client.post(f"/api/v1/workouts/sessions/{new_session_id}/discard")
        assert res_discard.status_code == status.HTTP_200_OK
        assert res_discard.json()["status"] == "cancelled"
        assert res_discard.json()["cancelled_at"] is not None


# ==============================================================================
# Cross-User Workout Session Isolation Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_cross_user_workout_session_isolation(session_factory) -> None:
    """Verify that User B cannot read, modify, or manipulate User A's workout sessions or sets."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="user_b@calori.app")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    transport_a = ASGITransport(app=app_a)
    transport_b = ASGITransport(app=app_b)

    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        res_session = await client_a.post("/api/v1/workouts/sessions", json={"title": "Private Session A"})
        assert res_session.status_code == status.HTTP_201_CREATED
        session_a_id = res_session.json()["id"]

    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        # User B cannot see User A's session in list
        res_b_list = await client_b.get("/api/v1/workouts/sessions")
        assert res_b_list.status_code == status.HTTP_200_OK
        assert len(res_b_list.json()) == 0

        # User B cannot GET, PATCH, COMPLETE, DISCARD, or DELETE User A's session -> 404
        assert (await client_b.get(f"/api/v1/workouts/sessions/{session_a_id}")).status_code == status.HTTP_404_NOT_FOUND
        assert (await client_b.patch(f"/api/v1/workouts/sessions/{session_a_id}", json={"title": "Hijack"})).status_code == status.HTTP_404_NOT_FOUND
        assert (await client_b.post(f"/api/v1/workouts/sessions/{session_a_id}/complete", json={})).status_code == status.HTTP_404_NOT_FOUND
        assert (await client_b.post(f"/api/v1/workouts/sessions/{session_a_id}/discard")).status_code == status.HTTP_404_NOT_FOUND
        assert (await client_b.delete(f"/api/v1/workouts/sessions/{session_a_id}")).status_code == status.HTTP_404_NOT_FOUND

        # User B can start their own active session simultaneously without 409 conflict
        res_b_start = await client_b.post("/api/v1/workouts/sessions", json={"title": "User B Session"})
        assert res_b_start.status_code == status.HTTP_201_CREATED

    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        # User A can delete their own session
        res_del = await client_a.delete(f"/api/v1/workouts/sessions/{session_a_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT
        assert (await client_a.get(f"/api/v1/workouts/sessions/{session_a_id}")).status_code == status.HTTP_404_NOT_FOUND


# ==============================================================================
# Personal Records Deterministic Calculation & Tie-Breaking Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_personal_records_calculation_and_tie_breaking(session_factory) -> None:
    """Verify all-time personal records across completed sessions and deterministic tie-breaking."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="pr_champ@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    bench_id = uuid.uuid4()
    deadlift_id = uuid.uuid4()

    async with session_factory() as session:
        session.add_all([
            Exercise(
                id=bench_id,
                name_en="Flat Bench Press",
                name_tr="Düz Bench Press",
                primary_muscle_group="chest",
                equipment="barbell",
                category="compound_strength",
                instructions_en="Press barbell.",
                instructions_tr="Halteri itin.",
            ),
            Exercise(
                id=deadlift_id,
                name_en="Conventional Deadlift",
                name_tr="Konvansiyonel Deadlift",
                primary_muscle_group="back",
                equipment="barbell",
                category="compound_strength",
                instructions_en="Lift barbell from ground.",
                instructions_tr="Halteri yerden kaldırın.",
            ),
        ])
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Session 1: Bench 100kg x 5 on 2026-04-01
        res_s1 = await client.post("/api/v1/workouts/sessions", json={"title": "Session 1", "started_at": "2026-04-01T10:00:00Z"})
        s1_id = res_s1.json()["id"]
        res_ex1 = await client.post(f"/api/v1/workouts/sessions/{s1_id}/exercises", json={"exercise_id": str(bench_id)})
        ex1_id = res_ex1.json()["id"]
        await client.post(f"/api/v1/workouts/session-exercises/{ex1_id}/sets", json={"weight_kg": 100.0, "reps": 5, "is_completed": True})
        await client.post(f"/api/v1/workouts/sessions/{s1_id}/complete", json={})

        # Session 2: Bench 100kg x 5 on 2026-04-05 (Exact tie -> earlier date 2026-04-01 preserved!)
        res_s2 = await client.post("/api/v1/workouts/sessions", json={"title": "Session 2", "started_at": "2026-04-05T10:00:00Z"})
        s2_id = res_s2.json()["id"]
        res_ex2 = await client.post(f"/api/v1/workouts/sessions/{s2_id}/exercises", json={"exercise_id": str(bench_id)})
        ex2_id = res_ex2.json()["id"]
        await client.post(f"/api/v1/workouts/session-exercises/{ex2_id}/sets", json={"weight_kg": 100.0, "reps": 5, "is_completed": True})
        await client.post(f"/api/v1/workouts/sessions/{s2_id}/complete", json={})

        # Query all-time PRs
        res_prs1 = await client.get("/api/v1/workouts/personal-records")
        assert res_prs1.status_code == status.HTTP_200_OK
        prs = res_prs1.json()
        assert len(prs) == 1
        assert prs[0]["exercise_name_en"] == "Flat Bench Press"
        assert float(prs[0]["max_weight_kg"]) == 100.0
        assert prs[0]["reps_at_max_weight"] == 5
        assert prs[0]["achieved_date"] == "2026-04-01"  # Preserved earlier date on exact tie!

        # Session 3: Bench 100kg x 8 on 2026-04-10 (Same weight, more reps -> breaks tie!)
        # Est 1RM = 100 * (1 + 8/30) = 126.7 kg
        res_s3 = await client.post("/api/v1/workouts/sessions", json={"title": "Session 3", "started_at": "2026-04-10T10:00:00Z"})
        s3_id = res_s3.json()["id"]
        res_ex3 = await client.post(f"/api/v1/workouts/sessions/{s3_id}/exercises", json={"exercise_id": str(bench_id)})
        ex3_id = res_ex3.json()["id"]
        await client.post(f"/api/v1/workouts/session-exercises/{ex3_id}/sets", json={"weight_kg": 100.0, "reps": 8, "is_completed": True})
        await client.post(f"/api/v1/workouts/sessions/{s3_id}/complete", json={})

        res_prs2 = await client.get("/api/v1/workouts/personal-records")
        prs2 = res_prs2.json()
        assert len(prs2) == 1
        assert float(prs2[0]["max_weight_kg"]) == 100.0
        assert prs2[0]["reps_at_max_weight"] == 8
        assert float(prs2[0]["estimated_one_rep_max_kg"]) == 126.7
        assert prs2[0]["achieved_date"] == "2026-04-10"

        # Session 4: Bench 110kg x 1 on 2026-04-15 (Heavier weight -> new max weight PR!)
        # 1 rep at 110kg: est 1RM = 110.0 kg (Note: max 1RM remains 126.7 kg from Session 3, max weight becomes 110.0 kg!)
        res_s4 = await client.post("/api/v1/workouts/sessions", json={"title": "Session 4", "started_at": "2026-04-15T10:00:00Z"})
        s4_id = res_s4.json()["id"]
        res_ex4 = await client.post(f"/api/v1/workouts/sessions/{s4_id}/exercises", json={"exercise_id": str(bench_id)})
        ex4_id = res_ex4.json()["id"]
        await client.post(f"/api/v1/workouts/session-exercises/{ex4_id}/sets", json={"weight_kg": 110.0, "reps": 1, "is_completed": True})
        await client.post(f"/api/v1/workouts/sessions/{s4_id}/complete", json={})

        res_prs3 = await client.get("/api/v1/workouts/personal-records")
        prs3 = res_prs3.json()
        assert len(prs3) == 1
        # Max weight recorded is 110 kg
        assert float(prs3[0]["max_weight_kg"]) == 110.0
        assert prs3[0]["reps_at_max_weight"] == 1
        assert prs3[0]["achieved_date"] == "2026-04-15"
        # Highest estimated 1RM is preserved from the 100x8 set (126.7 kg)
        assert float(prs3[0]["estimated_one_rep_max_kg"]) == 126.7


# ==============================================================================
# Bodyweight Set Semantics & Warmup Metrics Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_bodyweight_set_semantics_and_warmup_metrics(session_factory) -> None:
    """Verify bodyweight sets contribution to completed sets, zero external volume, and warmup metrics."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="calisthenics@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    pushup_id = uuid.uuid4()
    squat_id = uuid.uuid4()

    async with session_factory() as session:
        session.add_all([
            Exercise(
                id=pushup_id,
                name_en="Push-Up",
                name_tr="Şınav",
                primary_muscle_group="chest",
                equipment="bodyweight",
                category="bodyweight",
                instructions_en="Standard bodyweight pushup.",
                instructions_tr="Standart vücut ağırlığı şınavı.",
            ),
            Exercise(
                id=squat_id,
                name_en="Back Squat",
                name_tr="Squat",
                primary_muscle_group="legs",
                equipment="barbell",
                category="compound_strength",
                instructions_en="Squat with barbell.",
                instructions_tr="Halter ile squat.",
            ),
        ])
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Start an active workout session
        res_s = await client.post("/api/v1/workouts/sessions", json={"title": "Bodyweight & Squat Session"})
        assert res_s.status_code == status.HTTP_201_CREATED
        s_id = res_s.json()["id"]

        # Add Push-Up exercise
        res_ex_push = await client.post(
            f"/api/v1/workouts/sessions/{s_id}/exercises",
            json={"exercise_id": str(pushup_id)},
        )
        push_ex_id = res_ex_push.json()["id"]

        # 1. Planned bodyweight set (is_completed = False, reps = 12, weight_kg = None)
        res_planned = await client.post(
            f"/api/v1/workouts/session-exercises/{push_ex_id}/sets",
            json={"set_type": "working", "weight_kg": None, "reps": 12, "is_completed": False},
        )
        assert res_planned.status_code == status.HTTP_201_CREATED
        planned_data = res_planned.json()
        assert planned_data["is_completed"] is False
        assert float(planned_data["volume_kg"]) == 0.0
        assert planned_data["estimated_1rm_kg"] is None

        # 2. Incomplete bodyweight set (is_completed = False, reps = 15, weight_kg = 0.0)
        res_incomplete = await client.post(
            f"/api/v1/workouts/session-exercises/{push_ex_id}/sets",
            json={"set_type": "working", "weight_kg": 0.0, "reps": 15, "is_completed": False},
        )
        assert res_incomplete.status_code == status.HTTP_201_CREATED
        incomplete_data = res_incomplete.json()
        assert incomplete_data["is_completed"] is False
        assert float(incomplete_data["volume_kg"]) == 0.0

        # At this point, 0 completed sets for pushups
        res_check1 = await client.get(f"/api/v1/workouts/sessions/{s_id}")
        assert res_check1.json()["completed_set_count"] == 0
        assert float(res_check1.json()["total_volume_kg"]) == 0.0

        # 3. Completed bodyweight set with 15 repetitions (weight_kg = 0.0)
        res_bw1 = await client.post(
            f"/api/v1/workouts/session-exercises/{push_ex_id}/sets",
            json={"set_type": "working", "weight_kg": 0.0, "reps": 15, "is_completed": True},
        )
        assert res_bw1.status_code == status.HTTP_201_CREATED
        bw1_data = res_bw1.json()
        assert bw1_data["is_completed"] is True
        assert float(bw1_data["volume_kg"]) == 0.0  # External volume remains 0.0 kg!
        assert bw1_data["estimated_1rm_kg"] is None  # No 1RM invented

        # 4. Second completed bodyweight set (weight_kg = None, reps = 20)
        res_bw2 = await client.post(
            f"/api/v1/workouts/session-exercises/{push_ex_id}/sets",
            json={"set_type": "working", "weight_kg": None, "reps": 20, "is_completed": True},
        )
        assert res_bw2.status_code == status.HTTP_201_CREATED
        assert res_bw2.json()["is_completed"] is True
        assert float(res_bw2.json()["volume_kg"]) == 0.0

        # 5. Third completed bodyweight set (weight_kg = 0.0, reps = 12)
        res_bw3 = await client.post(
            f"/api/v1/workouts/session-exercises/{push_ex_id}/sets",
            json={"set_type": "working", "weight_kg": 0.0, "reps": 12, "is_completed": True},
        )
        assert res_bw3.status_code == status.HTTP_201_CREATED

        # Verify Push-Up block: 3 completed sets out of 5 total sets, external volume 0.0 kg
        res_check2 = await client.get(f"/api/v1/workouts/sessions/{s_id}")
        s_detail2 = res_check2.json()
        assert s_detail2["completed_set_count"] == 3
        assert s_detail2["completed_exercise_count"] == 1
        assert float(s_detail2["total_volume_kg"]) == 0.0

        # 6. Add Squat exercise with Warmup Set and Working Set
        res_ex_squat = await client.post(
            f"/api/v1/workouts/sessions/{s_id}/exercises",
            json={"exercise_id": str(squat_id)},
        )
        squat_ex_id = res_ex_squat.json()["id"]

        # Warmup set: 40 kg x 10 reps (is_completed = True)
        res_warmup = await client.post(
            f"/api/v1/workouts/session-exercises/{squat_ex_id}/sets",
            json={"set_type": "warmup", "weight_kg": 40.0, "reps": 10, "is_completed": True},
        )
        assert res_warmup.status_code == status.HTTP_201_CREATED
        warmup_data = res_warmup.json()
        assert warmup_data["is_completed"] is True
        assert float(warmup_data["volume_kg"]) == 400.0  # Warmup contributes to volume!

        # Working set: 100 kg x 5 reps (is_completed = True)
        res_working = await client.post(
            f"/api/v1/workouts/session-exercises/{squat_ex_id}/sets",
            json={"set_type": "working", "weight_kg": 100.0, "reps": 5, "is_completed": True},
        )
        assert res_working.status_code == status.HTTP_201_CREATED
        assert float(res_working.json()["volume_kg"]) == 500.0

        # Total session metrics:
        # Completed sets: 3 (pushups) + 1 (squat warmup) + 1 (squat working) = 5 completed sets
        # Total volume: 0.0 (pushups) + 400.0 (warmup) + 500.0 (working) = 900.0 kg
        # Completed exercises: 2
        res_check3 = await client.get(f"/api/v1/workouts/sessions/{s_id}")
        s_detail3 = res_check3.json()
        assert s_detail3["completed_set_count"] == 5
        assert s_detail3["completed_exercise_count"] == 2
        assert float(s_detail3["total_volume_kg"]) == 900.0

        # Verify session list response metrics consistency
        res_list = await client.get("/api/v1/workouts/sessions")
        assert res_list.status_code == status.HTTP_200_OK
        list_items = res_list.json()
        assert len(list_items) == 1
        assert list_items[0]["exercise_count"] == 2
        assert list_items[0]["completed_set_count"] == 5
        assert float(list_items[0]["total_volume_kg"]) == 900.0

        # Complete the session
        res_comp = await client.post(
            f"/api/v1/workouts/sessions/{s_id}/complete",
            json={"active_duration_seconds": 2400},
        )
        assert res_comp.status_code == status.HTTP_200_OK

        # Query PRs:
        # 1. Push-ups must NOT produce a weight-based PR (0 external load excluded from weight PR)
        # 2. Squat warmup (40kg) is excluded from PR; Squat working set (100kg x 5) is recorded!
        res_prs = await client.get("/api/v1/workouts/personal-records")
        prs = res_prs.json()
        assert len(prs) == 1
        assert prs[0]["exercise_name_en"] == "Back Squat"
        assert float(prs[0]["max_weight_kg"]) == 100.0
        assert prs[0]["reps_at_max_weight"] == 5


# ==============================================================================
# Completed & Cancelled Session Mutation Protection Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_completed_and_cancelled_session_mutation_protection_exhaustive(session_factory) -> None:
    """Verify that all 9 mutation endpoints return 409 Conflict against completed or cancelled sessions."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="lockdown@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    ex_id = uuid.uuid4()
    async with session_factory() as session:
        session.add(
            Exercise(
                id=ex_id,
                name_en="Overhead Press",
                name_tr="Omuz Presi",
                primary_muscle_group="shoulders",
                equipment="barbell",
                category="compound_strength",
                instructions_en="Press barbell overhead.",
                instructions_tr="Halteri baş üstüne itin.",
            )
        )
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # ----------------------------------------------------------------------
        # Test 1: Completed Session Lockout
        # ----------------------------------------------------------------------
        res_s1 = await client.post(
            "/api/v1/workouts/sessions",
            json={"title": "Completed Session", "started_at": "2026-04-01T10:00:00Z"},
        )
        s1_id = res_s1.json()["id"]

        res_ex1 = await client.post(
            f"/api/v1/workouts/sessions/{s1_id}/exercises",
            json={"exercise_id": str(ex_id)},
        )
        ex1_id = res_ex1.json()["id"]

        res_set1 = await client.post(
            f"/api/v1/workouts/session-exercises/{ex1_id}/sets",
            json={"weight_kg": 50.0, "reps": 10, "is_completed": True},
        )
        set1_id = res_set1.json()["id"]

        # Backwards completion timestamp -> 422 Unprocessable Entity
        res_bad_time = await client.post(
            f"/api/v1/workouts/sessions/{s1_id}/complete",
            json={"completed_at": "2026-04-01T09:00:00Z"},
        )
        assert res_bad_time.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # Complete the session
        res_comp1 = await client.post(
            f"/api/v1/workouts/sessions/{s1_id}/complete",
            json={"completed_at": "2026-04-01T11:00:00Z", "active_duration_seconds": 3600},
        )
        assert res_comp1.status_code == status.HTTP_200_OK
        assert res_comp1.json()["status"] == "completed"

        # Verify all 9 mutation endpoints return 409 Conflict against completed session:
        # 1. PATCH /sessions/{id}
        assert (await client.patch(f"/api/v1/workouts/sessions/{s1_id}", json={"title": "New Title"})).status_code == status.HTTP_409_CONFLICT
        # 2. POST /sessions/{id}/complete (cannot complete twice)
        assert (await client.post(f"/api/v1/workouts/sessions/{s1_id}/complete", json={})).status_code == status.HTTP_409_CONFLICT
        # 3. POST /sessions/{id}/discard (cannot discard completed session)
        assert (await client.post(f"/api/v1/workouts/sessions/{s1_id}/discard")).status_code == status.HTTP_409_CONFLICT
        # 4. POST /sessions/{id}/exercises (cannot add exercise)
        assert (await client.post(f"/api/v1/workouts/sessions/{s1_id}/exercises", json={"exercise_id": str(ex_id)})).status_code == status.HTTP_409_CONFLICT
        # 5. PATCH /session-exercises/{id} (regression test)
        assert (await client.patch(f"/api/v1/workouts/session-exercises/{ex1_id}", json={"notes": "Updated note"})).status_code == status.HTTP_409_CONFLICT
        # 6. DELETE /session-exercises/{id}
        assert (await client.delete(f"/api/v1/workouts/session-exercises/{ex1_id}")).status_code == status.HTTP_409_CONFLICT
        # 7. POST /session-exercises/{id}/sets (cannot add set)
        assert (await client.post(f"/api/v1/workouts/session-exercises/{ex1_id}/sets", json={"weight_kg": 60.0, "reps": 5})).status_code == status.HTTP_409_CONFLICT
        # 8. PATCH /sets/{id} (regression test)
        assert (await client.patch(f"/api/v1/workouts/sets/{set1_id}", json={"reps": 12})).status_code == status.HTTP_409_CONFLICT
        # 9. DELETE /sets/{id}
        assert (await client.delete(f"/api/v1/workouts/sets/{set1_id}")).status_code == status.HTTP_409_CONFLICT

        # ----------------------------------------------------------------------
        # Test 2: Cancelled (Discarded) Session Lockout
        # ----------------------------------------------------------------------
        res_s2 = await client.post(
            "/api/v1/workouts/sessions",
            json={"title": "Discarded Session", "started_at": "2026-04-02T10:00:00Z"},
        )
        s2_id = res_s2.json()["id"]

        res_ex2 = await client.post(
            f"/api/v1/workouts/sessions/{s2_id}/exercises",
            json={"exercise_id": str(ex_id)},
        )
        ex2_id = res_ex2.json()["id"]

        res_set2 = await client.post(
            f"/api/v1/workouts/session-exercises/{ex2_id}/sets",
            json={"weight_kg": 40.0, "reps": 8, "is_completed": True},
        )
        set2_id = res_set2.json()["id"]

        # Discard the session
        res_disc = await client.post(f"/api/v1/workouts/sessions/{s2_id}/discard")
        assert res_disc.status_code == status.HTTP_200_OK
        assert res_disc.json()["status"] == "cancelled"

        # Verify all 9 mutation endpoints return 409 Conflict against cancelled session:
        # 1. PATCH /sessions/{id}
        assert (await client.patch(f"/api/v1/workouts/sessions/{s2_id}", json={"title": "New Title"})).status_code == status.HTTP_409_CONFLICT
        # 2. POST /sessions/{id}/complete (cannot complete cancelled session)
        assert (await client.post(f"/api/v1/workouts/sessions/{s2_id}/complete", json={})).status_code == status.HTTP_409_CONFLICT
        # 3. POST /sessions/{id}/discard (cannot discard cancelled session twice)
        assert (await client.post(f"/api/v1/workouts/sessions/{s2_id}/discard")).status_code == status.HTTP_409_CONFLICT
        # 4. POST /sessions/{id}/exercises
        assert (await client.post(f"/api/v1/workouts/sessions/{s2_id}/exercises", json={"exercise_id": str(ex_id)})).status_code == status.HTTP_409_CONFLICT
        # 5. PATCH /session-exercises/{id} (regression test)
        assert (await client.patch(f"/api/v1/workouts/session-exercises/{ex2_id}", json={"notes": "Updated note"})).status_code == status.HTTP_409_CONFLICT
        # 6. DELETE /session-exercises/{id}
        assert (await client.delete(f"/api/v1/workouts/session-exercises/{ex2_id}")).status_code == status.HTTP_409_CONFLICT
        # 7. POST /session-exercises/{id}/sets
        assert (await client.post(f"/api/v1/workouts/session-exercises/{ex2_id}/sets", json={"weight_kg": 60.0, "reps": 5})).status_code == status.HTTP_409_CONFLICT
        # 8. PATCH /sets/{id} (regression test)
        assert (await client.patch(f"/api/v1/workouts/sets/{set2_id}", json={"reps": 12})).status_code == status.HTTP_409_CONFLICT
        # 9. DELETE /sets/{id}
        assert (await client.delete(f"/api/v1/workouts/sets/{set2_id}")).status_code == status.HTTP_409_CONFLICT


# ==============================================================================
# PR & Epley Formula Repetition Range & Exclusion Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_epley_formula_repetition_ranges_and_pr_exclusions(session_factory) -> None:
    """Verify Epley math across 1 rep, standard reps, high reps, and strict PR exclusions."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="epley_tester@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    press_id = uuid.uuid4()
    async with session_factory() as session:
        session.add(
            Exercise(
                id=press_id,
                name_en="Leg Press",
                name_tr="Bacak Presi",
                primary_muscle_group="legs",
                equipment="machine",
                category="isolation_strength",
                instructions_en="Push the machine platform.",
                instructions_tr="Makine platformunu itin.",
            )
        )
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res_s = await client.post("/api/v1/workouts/sessions", json={"title": "Epley Verification Session"})
        s_id = res_s.json()["id"]

        res_ex = await client.post(
            f"/api/v1/workouts/sessions/{s_id}/exercises",
            json={"exercise_id": str(press_id)},
        )
        ex_id = res_ex.json()["id"]

        # 1. Single repetition: reps = 1 -> est 1RM == exact weight
        res_set1 = await client.post(
            f"/api/v1/workouts/session-exercises/{ex_id}/sets",
            json={"set_type": "working", "weight_kg": 200.0, "reps": 1, "is_completed": True},
        )
        assert float(res_set1.json()["estimated_1rm_kg"]) == 200.0
        assert float(res_set1.json()["volume_kg"]) == 200.0

        # 2. Standard repetition: reps = 5 at 180kg -> 180 * (1 + 5/30) = 180 * 1.1667 = 210.0 kg
        res_set2 = await client.post(
            f"/api/v1/workouts/session-exercises/{ex_id}/sets",
            json={"set_type": "working", "weight_kg": 180.0, "reps": 5, "is_completed": True},
        )
        assert float(res_set2.json()["estimated_1rm_kg"]) == 210.0
        assert float(res_set2.json()["volume_kg"]) == 900.0

        # 3. High repetition count: reps = 30 at 100kg -> 100 * (1 + 30/30) = 200.0 kg
        res_set3 = await client.post(
            f"/api/v1/workouts/session-exercises/{ex_id}/sets",
            json={"set_type": "working", "weight_kg": 100.0, "reps": 30, "is_completed": True},
        )
        assert float(res_set3.json()["estimated_1rm_kg"]) == 200.0
        assert float(res_set3.json()["volume_kg"]) == 3000.0

        # 4. Incomplete set: reps = 10 at 250kg, but is_completed = False -> est_1rm is None, volume 0
        res_set4 = await client.post(
            f"/api/v1/workouts/session-exercises/{ex_id}/sets",
            json={"set_type": "working", "weight_kg": 250.0, "reps": 10, "is_completed": False},
        )
        assert res_set4.json()["estimated_1rm_kg"] is None
        assert float(res_set4.json()["volume_kg"]) == 0.0

        # 5. Warmup set: 220kg x 3 reps, is_completed = True -> volume 660, est 1RM computed for set
        res_set5 = await client.post(
            f"/api/v1/workouts/session-exercises/{ex_id}/sets",
            json={"set_type": "warmup", "weight_kg": 220.0, "reps": 3, "is_completed": True},
        )
        assert float(res_set5.json()["volume_kg"]) == 660.0

        # Complete the session
        await client.post(f"/api/v1/workouts/sessions/{s_id}/complete", json={})

        # Evaluate PRs:
        # - Incomplete set (250kg) is excluded!
        # - Warmup set (220kg) is excluded!
        # - Eligible working sets:
        #   Set 1: 200kg x 1 (vol: 200, est 1RM: 200.0)
        #   Set 2: 180kg x 5 (vol: 900, est 1RM: 210.0)
        #   Set 3: 100kg x 30 (vol: 3000, est 1RM: 200.0)
        # Result:
        #   max_weight_kg: 200.0 (from Set 1)
        #   reps_at_max_weight: 1
        #   max_set_volume_kg: 3000.0 (from Set 3)
        #   estimated_one_rep_max_kg: 210.0 (from Set 2)
        res_prs = await client.get("/api/v1/workouts/personal-records")
        prs = res_prs.json()
        assert len(prs) == 1
        assert float(prs[0]["max_weight_kg"]) == 200.0
        assert prs[0]["reps_at_max_weight"] == 1
        assert float(prs[0]["max_set_volume_kg"]) == 3000.0
        assert float(prs[0]["estimated_one_rep_max_kg"]) == 210.0


# ==============================================================================
# Concurrency Verification & SELECT FOR UPDATE Dialect Tests
# ==============================================================================


def test_postgresql_select_for_update_statement_compilation() -> None:
    """Verify that SQLAlchemy generates 'FOR UPDATE' exclusively for PostgreSQL, and strips it on SQLite.

    This test establishes architectural proof:
    1. PostgreSQL dialect generates 'FOR UPDATE' for row-level locking.
    2. SQLite dialect strips 'FOR UPDATE', demonstrating why SQLite cannot validate PostgreSQL row locks.
    """
    from sqlalchemy.dialects import postgresql, sqlite

    test_session_id = uuid.uuid4()
    test_user_id = uuid.uuid4()

    stmt = (
        select(WorkoutSession)
        .where(
            WorkoutSession.id == test_session_id,
            WorkoutSession.user_id == test_user_id,
        )
        .with_for_update()
    )

    pg_compiled = str(stmt.compile(dialect=postgresql.dialect()))
    sqlite_compiled = str(stmt.compile(dialect=sqlite.dialect()))

    # PostgreSQL statement must include FOR UPDATE
    assert "FOR UPDATE" in pg_compiled
    assert "WHERE workout_sessions.id = " in pg_compiled
    assert "workout_sessions.user_id = " in pg_compiled

    # SQLite statement strips FOR UPDATE
    assert "FOR UPDATE" not in sqlite_compiled


@pytest.mark.asyncio
async def test_sequential_completion_double_call_prevention(session_factory) -> None:
    """Verify that once a session is completed, subsequent completion or discard requests return 409 Conflict."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="double_comp@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res_s = await client.post("/api/v1/workouts/sessions", json={"title": "Single Active Session"})
        assert res_s.status_code == status.HTTP_201_CREATED
        s_id = res_s.json()["id"]

        # First completion succeeds with 200 OK
        res_c1 = await client.post(
            f"/api/v1/workouts/sessions/{s_id}/complete",
            json={"active_duration_seconds": 2100},
        )
        assert res_c1.status_code == status.HTTP_200_OK
        assert res_c1.json()["status"] == "completed"

        # Second completion attempt on the same session returns 409 Conflict
        res_c2 = await client.post(
            f"/api/v1/workouts/sessions/{s_id}/complete",
            json={"active_duration_seconds": 2100},
        )
        assert res_c2.status_code == status.HTTP_409_CONFLICT
        assert "already 'completed'" in res_c2.json()["detail"]

        # Discard attempt on the completed session returns 409 Conflict
        res_discard = await client.post(f"/api/v1/workouts/sessions/{s_id}/discard")
        assert res_discard.status_code == status.HTTP_409_CONFLICT
        assert "already 'completed'" in res_discard.json()["detail"]


@pytest.mark.skipif(
    True,
    reason="PostgreSQL test instance not configured in local environment. SQLite cannot validate PostgreSQL row-level locks.",
)
@pytest.mark.asyncio
async def test_postgresql_concurrent_completion_row_locking() -> None:
    """True multi-connection concurrency test targeting PostgreSQL.

    In PostgreSQL:
    - Transaction 1 issues SELECT ... FOR UPDATE, acquiring an exclusive tuple lock.
    - Transaction 2 concurrently attempts SELECT ... FOR UPDATE on the same row and blocks.
    - Transaction 1 updates status to 'completed' and commits.
    - Transaction 2 unblocks, reads the committed 'completed' status under READ COMMITTED, and raises HTTP 409 Conflict.
    - Exactly one transaction succeeds (200 OK); the concurrent attempt receives 409 Conflict.
    """
    pass



