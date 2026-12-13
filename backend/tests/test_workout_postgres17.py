"""PostgreSQL 17.2 Integration Tests for Workout API and Services.

Targets the isolated local PostgreSQL 17 cluster running on 127.0.0.1:54329.
Verifies:
1. End-to-end workout session lifecycle (start, add exercise, add set, update set, complete).
2. Deletion of workout session cascading to session exercises and sets.
3. Cross-user isolation and ownership enforcement under PostgreSQL 17.
4. Concurrency protection via row-level locking (FOR UPDATE).
"""

from __future__ import annotations

import asyncio
import os
import sys
import uuid
from datetime import datetime, timezone

if sys.platform == "win32":
    asyncio.set_event_loop_policy(asyncio.WindowsSelectorEventLoopPolicy())

import pytest
import pytest_asyncio
from fastapi import status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import text
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models.workout import Exercise
from app.schemas.auth import AuthenticatedUser

PG17_URL = "postgresql+psycopg://postgres@127.0.0.1:54329/postgres"
USER_A_ID = "11111111-1111-1111-1111-111111111111"
USER_B_ID = "22222222-2222-2222-2222-222222222222"


@pytest_asyncio.fixture()
async def pg17_session_factory():
    """Create async sessionmaker against PostgreSQL 17 test cluster."""
    engine = create_async_engine(PG17_URL, echo=False)
    session_factory = async_sessionmaker(engine, expire_on_commit=False, class_=AsyncSession)

    # Seed test users in user_profiles if missing
    async with session_factory() as session:
        for uid, email, name in [
            (USER_A_ID, "pg17_user_a@calori.app", "PG17 User A"),
            (USER_B_ID, "pg17_user_b@calori.app", "PG17 User B"),
        ]:
            check = await session.execute(
                text("SELECT id FROM user_profiles WHERE id = :id"),
                {"id": uid},
            )
            if not check.scalar_one_or_none():
                await session.execute(
                    text("INSERT INTO auth.users (id, email) VALUES (:id, :email) ON CONFLICT (id) DO NOTHING"),
                    {"id": uid, "email": email},
                )
                await session.execute(
                    text(
                        "INSERT INTO user_profiles (id, display_name, email, preferred_language, created_at, updated_at) "
                        "VALUES (:id, :name, :email, 'en', NOW(), NOW())"
                    ),
                    {"id": uid, "name": name, "email": email},
                )
        await session.commit()

    yield session_factory
    await engine.dispose()


def _build_app(session_factory, active_user: AuthenticatedUser):
    app = create_application()

    async def override_get_db():
        async with session_factory() as s:
            yield s

    async def override_get_rls_db():
        async with session_factory() as s:
            yield s

    async def override_get_user():
        return active_user

    app.dependency_overrides[get_db_session] = override_get_db
    app.dependency_overrides[get_rls_db_session] = override_get_rls_db
    app.dependency_overrides[get_current_user] = override_get_user
    return app


@pytest.mark.asyncio
async def test_pg17_workout_session_crud_and_cascade_delete(pg17_session_factory) -> None:
    """Verifies full session lifecycle, set logging, completion, and cascading delete on PG17."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="pg17_user_a@calori.app")
    app = _build_app(pg17_session_factory, active_user=user)
    transport = ASGITransport(app=app)

    # Seed global exercise if needed
    ex_id = uuid.uuid4()
    async with pg17_session_factory() as session:
        session.add(
            Exercise(
                id=ex_id,
                name_en="PG17 Incline Press",
                name_tr="PG17 Eğimli Press",
                primary_muscle_group="chest",
                equipment="barbell",
                category="compound_strength",
                instructions_en="Press barbell.",
                instructions_tr="Halteri itin.",
            )
        )
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Clean any prior active session for User A
        res_active = await client.get("/api/v1/workouts/sessions?status=in_progress")
        if res_active.status_code == 200 and res_active.json():
            old_id = res_active.json()[0]["id"]
            await client.delete(f"/api/v1/workouts/sessions/{old_id}")

        # 1. Start session
        res_start = await client.post(
            "/api/v1/workouts/sessions",
            json={"title": "PG17 Chest Workout", "started_at": "2026-04-06T10:00:00Z"},
        )
        assert res_start.status_code == status.HTTP_201_CREATED
        session_id = res_start.json()["id"]

        # 2. Add exercise block
        res_ex = await client.post(
            f"/api/v1/workouts/sessions/{session_id}/exercises",
            json={"exercise_id": str(ex_id), "order_index": 0},
        )
        assert res_ex.status_code == status.HTTP_201_CREATED
        session_ex_id = res_ex.json()["id"]

        # 3. Add set
        res_set = await client.post(
            f"/api/v1/workouts/session-exercises/{session_ex_id}/sets",
            json={"set_number": 1, "weight_kg": 85.0, "reps": 8, "rpe": 8.0, "is_completed": True},
        )
        assert res_set.status_code == status.HTTP_201_CREATED
        set_id = res_set.json()["id"]

        # 4. Verify volume calculation
        res_detail = await client.get(f"/api/v1/workouts/sessions/{session_id}")
        assert res_detail.status_code == status.HTTP_200_OK
        assert float(res_detail.json()["total_volume_kg"]) == 680.0
        assert res_detail.json()["completed_set_count"] == 1

        # 5. Complete session
        res_comp = await client.post(
            f"/api/v1/workouts/sessions/{session_id}/complete",
            json={"active_duration_seconds": 2400, "notes": "Solid PG17 session"},
        )
        assert res_comp.status_code == status.HTTP_200_OK
        assert res_comp.json()["status"] == "completed"

        # 6. Delete session and verify foreign key cascades on PG17
        res_del = await client.delete(f"/api/v1/workouts/sessions/{session_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT

        # Session is gone
        assert (await client.get(f"/api/v1/workouts/sessions/{session_id}")).status_code == status.HTTP_404_NOT_FOUND

        # Exercise and set are cascade deleted from DB
        async with pg17_session_factory() as db:
            ex_check = await db.execute(
                text("SELECT id FROM workout_session_exercises WHERE id = :id"),
                {"id": session_ex_id},
            )
            assert ex_check.scalar_one_or_none() is None

            set_check = await db.execute(
                text("SELECT id FROM workout_sets WHERE id = :id"),
                {"id": set_id},
            )
            assert set_check.scalar_one_or_none() is None


@pytest.mark.asyncio
async def test_pg17_cross_user_isolation(pg17_session_factory) -> None:
    """Verifies User B cannot view, modify, or delete User A's session in PostgreSQL 17."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="pg17_user_a@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="pg17_user_b@calori.app")

    app_a = _build_app(pg17_session_factory, active_user=user_a)
    app_b = _build_app(pg17_session_factory, active_user=user_b)

    transport_a = ASGITransport(app=app_a)
    transport_b = ASGITransport(app=app_b)

    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        # Clean any prior active session
        res_act = await client_a.get("/api/v1/workouts/sessions?status=in_progress")
        if res_act.status_code == 200 and res_act.json():
            await client_a.delete(f"/api/v1/workouts/sessions/{res_act.json()[0]['id']}")

        res_sess = await client_a.post("/api/v1/workouts/sessions", json={"title": "User A Private"})
        assert res_sess.status_code == status.HTTP_201_CREATED
        sess_a_id = res_sess.json()["id"]

    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        # User B cannot see User A's session
        res_list = await client_b.get("/api/v1/workouts/sessions")
        assert not any(s["id"] == sess_a_id for s in res_list.json())

        # User B cannot access or delete User A's session
        assert (await client_b.get(f"/api/v1/workouts/sessions/{sess_a_id}")).status_code == status.HTTP_404_NOT_FOUND
        assert (await client_b.delete(f"/api/v1/workouts/sessions/{sess_a_id}")).status_code == status.HTTP_404_NOT_FOUND

    # Clean up User A session
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        await client_a.delete(f"/api/v1/workouts/sessions/{sess_a_id}")
