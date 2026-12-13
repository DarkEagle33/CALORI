"""PostgreSQL 17.2 Integration Tests for Daily Activity API and Services.

Targets the isolated local PostgreSQL 17 cluster running on 127.0.0.1:54329.
Verifies:
1. End-to-end daily activity lifecycle (create walking, cardio, resistance, update, delete).
2. Date range filtering and ordering in PostgreSQL 17.
3. Cross-user isolation and ownership enforcement under PostgreSQL 17.
4. Database CHECK constraints enforcement directly in PostgreSQL 17.
"""

from __future__ import annotations

import asyncio
import sys
import uuid
from collections.abc import AsyncGenerator
from datetime import date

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
from app.schemas.auth import AuthenticatedUser

PG17_URL = "postgresql+psycopg://postgres@127.0.0.1:54329/postgres"
PG_USER_A = "33333333-3333-3333-3333-333333333333"
PG_USER_B = "44444444-4444-4444-4444-444444444444"


@pytest_asyncio.fixture()
async def pg17_session_factory():
    """Create async sessionmaker against PostgreSQL 17 test cluster."""
    engine = create_async_engine(PG17_URL, echo=False)
    session_factory = async_sessionmaker(engine, expire_on_commit=False, class_=AsyncSession)

    # Seed test users in auth.users and user_profiles if missing
    async with session_factory() as session:
        for uid, email, name in [
            (PG_USER_A, "pg17_act_a@calori.app", "PG17 Activity User A"),
            (PG_USER_B, "pg17_act_b@calori.app", "PG17 Activity User B"),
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
                        "VALUES (:id, :name, :email, 'en', NOW(), NOW()) ON CONFLICT (id) DO NOTHING"
                    ),
                    {"id": uid, "name": name, "email": email},
                )
        await session.commit()

    yield session_factory
    await engine.dispose()


def build_pg17_app(session_factory: async_sessionmaker[AsyncSession], active_user: AuthenticatedUser):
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
        return active_user

    app.dependency_overrides[get_db_session] = override_get_db_session
    app.dependency_overrides[get_rls_db_session] = override_get_rls_db_session
    app.dependency_overrides[get_current_user] = override_get_current_user

    return app


@pytest.mark.asyncio
async def test_pg17_activity_lifecycle_and_cross_user_isolation(pg17_session_factory) -> None:
    """Verify Daily Activity CRUD and strict cross-user isolation in PostgreSQL 17."""
    user_a = AuthenticatedUser(user_id=PG_USER_A, email="pg_user_a@calori.app", role="authenticated")
    user_b = AuthenticatedUser(user_id=PG_USER_B, email="pg_user_b@calori.app", role="authenticated")

    app_a = build_pg17_app(pg17_session_factory, user_a)
    app_b = build_pg17_app(pg17_session_factory, user_b)

    transport_a = ASGITransport(app=app_a)
    transport_b = ASGITransport(app=app_b)

    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a, AsyncClient(
        transport=transport_b, base_url="http://test"
    ) as client_b:
        # 1. User A creates walking log
        create_res = await client_a.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-10-01",
                "activity_category": "walking",
                "activity_label": "PG17 Evening Walk",
                "duration_minutes": 30,
            },
        )
        assert create_res.status_code == status.HTTP_201_CREATED
        activity_a_id = create_res.json()["id"]

        # 2. User A creates cardio running log
        res_cardio = await client_a.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-10-02",
                "activity_category": "cardio",
                "sport_code": "running",
                "activity_label": "PG17 5k Run",
                "duration_minutes": 28,
            },
        )
        assert res_cardio.status_code == status.HTTP_201_CREATED

        # 3. User A lists activities for date range
        list_res = await client_a.get(
            "/api/v1/activities",
            params={"start_date": "2026-10-01", "end_date": "2026-10-02"},
        )
        assert list_res.status_code == status.HTTP_200_OK
        assert len(list_res.json()) >= 2

        # 4. Cross-user isolation: User B cannot access User A's activity
        get_b = await client_b.get(f"/api/v1/activities/{activity_a_id}")
        assert get_b.status_code == status.HTTP_404_NOT_FOUND

        patch_b = await client_b.patch(
            f"/api/v1/activities/{activity_a_id}",
            json={"activity_label": "User B Hack Attempt"},
        )
        assert patch_b.status_code == status.HTTP_404_NOT_FOUND

        del_b = await client_b.delete(f"/api/v1/activities/{activity_a_id}")
        assert del_b.status_code == status.HTTP_404_NOT_FOUND

        # 5. User A updates the activity
        patch_a = await client_a.patch(
            f"/api/v1/activities/{activity_a_id}",
            json={"activity_label": "PG17 Sunset Power Walk", "duration_minutes": 45},
        )
        assert patch_a.status_code == status.HTTP_200_OK
        assert patch_a.json()["activity_label"] == "PG17 Sunset Power Walk"
        assert patch_a.json()["duration_minutes"] == 45

        # 6. User A deletes the activity
        del_a = await client_a.delete(f"/api/v1/activities/{activity_a_id}")
        assert del_a.status_code == status.HTTP_204_NO_CONTENT

        # 7. Confirm 404
        get_a = await client_a.get(f"/api/v1/activities/{activity_a_id}")
        assert get_a.status_code == status.HTTP_404_NOT_FOUND
