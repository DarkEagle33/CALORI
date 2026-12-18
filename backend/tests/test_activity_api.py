"""Comprehensive API tests for Daily Activity Logging: CRUD, Validation, Date Filtering, and Multi-Tenant Isolation."""

from __future__ import annotations

import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timezone
from decimal import Decimal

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
from app.models.activity import DailyActivityLog
from app.models.user_profile import UserProfile
from app.schemas.auth import AuthenticatedUser

USER_A_ID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
USER_B_ID = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"


@pytest_asyncio.fixture()
async def test_engine():
    """Create an isolated in-memory SQLite async engine with foreign keys enabled."""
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
    """Provide an async sessionmaker for the test engine and seed test user profiles."""
    maker = async_sessionmaker(
        bind=test_engine,
        class_=AsyncSession,
        expire_on_commit=False,
        autoflush=False,
    )
    async with maker() as session:
        for uid in [USER_A_ID, USER_B_ID]:
            profile = UserProfile(id=uuid.UUID(uid), email=f"{uid[:8]}@calori.app")
            session.add(profile)
        await session.commit()
    return maker


def build_app(
    session_factory: async_sessionmaker[AsyncSession],
    active_user: AuthenticatedUser | None = None,
):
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

            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Not authenticated",
            )
        return active_user

    app.dependency_overrides[get_db_session] = override_get_db_session
    app.dependency_overrides[get_rls_db_session] = override_get_rls_db_session
    if active_user is not None:
        app.dependency_overrides[get_current_user] = override_get_current_user

    return app


# ==============================================================================
# 1. Unauthenticated Requests Protection
# ==============================================================================


@pytest.mark.asyncio
async def test_unauthenticated_requests_rejected(session_factory) -> None:
    """Verify that omitting credentials rejects all activity routes with 401."""
    app = build_app(session_factory, active_user=None)
    transport = ASGITransport(app=app)
    dummy_uuid = str(uuid.uuid4())

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        assert (await client.get("/api/v1/activities")).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.post("/api/v1/activities", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.get(f"/api/v1/activities/{dummy_uuid}")).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.patch(f"/api/v1/activities/{dummy_uuid}", json={})).status_code == status.HTTP_401_UNAUTHORIZED
        assert (await client.delete(f"/api/v1/activities/{dummy_uuid}")).status_code == status.HTTP_401_UNAUTHORIZED


# ==============================================================================
# 2. Activity CRUD Lifecycle
# ==============================================================================


@pytest.mark.asyncio
async def test_create_and_read_activity_lifecycle(session_factory) -> None:
    """Verify creating distinct activities (walking, cardio, resistance, sport, other) and reading them."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Walking activity
        walking_payload = {
            "log_date": "2026-05-10",
            "activity_category": "walking",
            "activity_label": "Morning Brisk Walk",
            "duration_minutes": 35,
        }
        res_walk = await client.post("/api/v1/activities", json=walking_payload)
        assert res_walk.status_code == status.HTTP_201_CREATED
        walk_data = res_walk.json()
        assert walk_data["activity_category"] == "walking"
        assert walk_data["duration_minutes"] == 35
        assert walk_data["activity_label"] == "Morning Brisk Walk"
        assert walk_data["source"] == "manual"
        assert walk_data["user_id"] == USER_A_ID
        walk_id = walk_data["id"]

        # 2. Cardio activity with sport code
        cardio_payload = {
            "log_date": "2026-05-10",
            "activity_category": "cardio",
            "sport_code": "running",
            "activity_label": "Outdoor Trail Running",
            "duration_minutes": 45,
            "gross_energy_kcal": 420.50,
        }
        res_cardio = await client.post("/api/v1/activities", json=cardio_payload)
        assert res_cardio.status_code == status.HTTP_201_CREATED
        cardio_data = res_cardio.json()
        assert cardio_data["activity_category"] == "cardio"
        assert cardio_data["sport_code"] == "running"
        assert float(cardio_data["gross_energy_kcal"]) == 420.50

        # 3. Sport activity (e.g. basketball)
        sport_payload = {
            "log_date": "2026-05-11",
            "activity_category": "sport",
            "sport_code": "basketball",
            "activity_label": "Full-Court Pick-up Game",
            "duration_minutes": 60,
        }
        res_sport = await client.post("/api/v1/activities", json=sport_payload)
        assert res_sport.status_code == status.HTTP_201_CREATED

        # 4. Lifestyle movement / Other
        other_payload = {
            "log_date": "2026-05-11",
            "activity_category": "other",
            "activity_label": "Gardening & Yard Work",
            "duration_minutes": 50,
        }
        res_other = await client.post("/api/v1/activities", json=other_payload)
        assert res_other.status_code == status.HTTP_201_CREATED

        # 5. Get by ID
        res_get = await client.get(f"/api/v1/activities/{walk_id}")
        assert res_get.status_code == status.HTTP_200_OK
        assert res_get.json()["id"] == walk_id


# ==============================================================================
# 3. Date and Category Filtering
# ==============================================================================


@pytest.mark.asyncio
async def test_date_and_category_filtering(session_factory) -> None:
    """Verify listing activities filtered by specific date, date ranges, and categories."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Create activities across different dates
        dates_and_cats = [
            ("2026-06-01", "walking", 30),
            ("2026-06-01", "cardio", 45),
            ("2026-06-02", "resistance", 50),
            ("2026-06-03", "sport", 60),
            ("2026-06-05", "other", 25),
        ]
        for log_d, cat, dur in dates_and_cats:
            await client.post(
                "/api/v1/activities",
                json={
                    "log_date": log_d,
                    "activity_category": cat,
                    "activity_label": f"Test {cat}",
                    "duration_minutes": dur,
                },
            )

        # Exact date filter (2026-06-01 -> 2 items)
        res_exact = await client.get("/api/v1/activities", params={"date": "2026-06-01"})
        assert res_exact.status_code == status.HTTP_200_OK
        exact_items = res_exact.json()
        assert len(exact_items) == 2
        assert all(it["log_date"] == "2026-06-01" for it in exact_items)

        # Date range filter (2026-06-01 to 2026-06-03 -> 4 items)
        res_range = await client.get(
            "/api/v1/activities",
            params={"start_date": "2026-06-01", "end_date": "2026-06-03"},
        )
        assert res_range.status_code == status.HTTP_200_OK
        assert len(res_range.json()) == 4

        # Category filter (walking -> 1 item)
        res_cat = await client.get("/api/v1/activities", params={"category": "walking"})
        assert res_cat.status_code == status.HTTP_200_OK
        cat_items = res_cat.json()
        assert len(cat_items) == 1
        assert cat_items[0]["activity_category"] == "walking"


# ==============================================================================
# 4. Update and Delete
# ==============================================================================


@pytest.mark.asyncio
async def test_update_and_delete_activity(session_factory) -> None:
    """Verify updating fields on an activity log and deleting it."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Create
        create_res = await client.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-07-01",
                "activity_category": "walking",
                "activity_label": "Short Walk",
                "duration_minutes": 20,
            },
        )
        act_id = create_res.json()["id"]

        # Update
        patch_res = await client.patch(
            f"/api/v1/activities/{act_id}",
            json={
                "activity_label": "Extended Power Walk",
                "duration_minutes": 55,
                "gross_energy_kcal": 210.0,
            },
        )
        assert patch_res.status_code == status.HTTP_200_OK
        updated = patch_res.json()
        assert updated["activity_label"] == "Extended Power Walk"
        assert updated["duration_minutes"] == 55
        assert float(updated["gross_energy_kcal"]) == 210.0

        # Delete
        del_res = await client.delete(f"/api/v1/activities/{act_id}")
        assert del_res.status_code == status.HTTP_204_NO_CONTENT

        # Confirm 404
        get_res = await client.get(f"/api/v1/activities/{act_id}")
        assert get_res.status_code == status.HTTP_404_NOT_FOUND


# ==============================================================================
# 5. Input Validation Rules
# ==============================================================================


@pytest.mark.asyncio
async def test_input_validation_rules(session_factory) -> None:
    """Verify invalid payloads are rejected with 422 Unprocessable Entity."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Invalid duration (<= 0)
        res_dur = await client.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-08-01",
                "activity_category": "walking",
                "activity_label": "Invalid Duration",
                "duration_minutes": 0,
            },
        )
        assert res_dur.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # Blank activity label
        res_lbl = await client.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-08-01",
                "activity_category": "walking",
                "activity_label": "   ",
                "duration_minutes": 30,
            },
        )
        assert res_lbl.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # Invalid activity category
        res_cat = await client.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-08-01",
                "activity_category": "non_existent_category",
                "activity_label": "Invalid Category",
                "duration_minutes": 30,
            },
        )
        assert res_cat.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # Invalid sport code
        res_sport = await client.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-08-01",
                "activity_category": "sport",
                "sport_code": "underwater_hockey_unapproved",
                "activity_label": "Invalid Sport",
                "duration_minutes": 30,
            },
        )
        assert res_sport.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # Inconsistent timestamps: ended_at before started_at
        res_time = await client.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-08-01",
                "activity_category": "walking",
                "activity_label": "Time Travel Walk",
                "duration_minutes": 30,
                "started_at": "2026-08-01T10:30:00Z",
                "ended_at": "2026-08-01T09:30:00Z",
            },
        )
        assert res_time.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY


# ==============================================================================
# 6. Multi-Tenant User Ownership and Isolation
# ==============================================================================


@pytest.mark.asyncio
async def test_user_ownership_and_cross_user_isolation(session_factory) -> None:
    """Verify strict tenant isolation: User B cannot access, modify, or delete User A's activities."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="user_b@calori.app", role="authenticated")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    transport_a = ASGITransport(app=app_a)
    transport_b = ASGITransport(app=app_b)

    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a, AsyncClient(
        transport=transport_b, base_url="http://test"
    ) as client_b:
        # User A creates an activity
        create_res = await client_a.post(
            "/api/v1/activities",
            json={
                "log_date": "2026-09-01",
                "activity_category": "cardio",
                "sport_code": "running",
                "activity_label": "User A Private Run",
                "duration_minutes": 40,
            },
        )
        assert create_res.status_code == status.HTTP_201_CREATED
        activity_id = create_res.json()["id"]

        # User B tries to GET User A's activity -> 404
        get_b = await client_b.get(f"/api/v1/activities/{activity_id}")
        assert get_b.status_code == status.HTTP_404_NOT_FOUND

        # User B tries to PATCH User A's activity -> 404
        patch_b = await client_b.patch(
            f"/api/v1/activities/{activity_id}",
            json={"activity_label": "Tampered By User B"},
        )
        assert patch_b.status_code == status.HTTP_404_NOT_FOUND

        # User B tries to DELETE User A's activity -> 404
        del_b = await client_b.delete(f"/api/v1/activities/{activity_id}")
        assert del_b.status_code == status.HTTP_404_NOT_FOUND

        # User B lists activities -> sees empty list
        list_b = await client_b.get("/api/v1/activities")
        assert list_b.status_code == status.HTTP_200_OK
        assert len(list_b.json()) == 0

        # User A still has their activity intact
        get_a = await client_a.get(f"/api/v1/activities/{activity_id}")
        assert get_a.status_code == status.HTTP_200_OK
        assert get_a.json()["activity_label"] == "User A Private Run"


# ==============================================================================
# 7. Health Sync Idempotent Upsert (/api/v1/activities/sync)
# ==============================================================================


@pytest.mark.asyncio
async def test_sync_activity_creates_and_updates_idempotently(session_factory) -> None:
    """POST /api/v1/activities/sync creates a synced entry and updates it in-place on re-sync."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    app = build_app(session_factory, active_user=user_a)

    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        first_res = await client.post(
            "/api/v1/activities/sync",
            json={
                "log_date": "2026-12-18",
                "activity_category": "walking",
                "activity_label": "Daily Walking • 4,200 steps",
                "duration_minutes": 42,
                "gross_energy_kcal": 195.5,
                "source": "health_connect",
                "external_sync_id": "daily_walk_2026-12-18",
                "external_origin": "com.google.android.apps.healthdata",
            },
        )
        assert first_res.status_code == status.HTTP_200_OK
        first_body = first_res.json()
        assert first_body["source"] == "health_connect"
        assert first_body["external_sync_id"] == "daily_walk_2026-12-18"
        assert first_body["duration_minutes"] == 42
        assert Decimal(str(first_body["gross_energy_kcal"])) == Decimal("195.50")

        # Re-sync later the same day with updated steps/calories -> updates same row
        second_res = await client.post(
            "/api/v1/activities/sync",
            json={
                "log_date": "2026-12-18",
                "activity_category": "walking",
                "activity_label": "Daily Walking • 9,150 steps",
                "duration_minutes": 92,
                "gross_energy_kcal": 410.0,
                "source": "health_connect",
                "external_sync_id": "daily_walk_2026-12-18",
                "external_origin": "com.google.android.apps.healthdata",
            },
        )
        assert second_res.status_code == status.HTTP_200_OK
        second_body = second_res.json()
        assert second_body["id"] == first_body["id"]
        assert second_body["duration_minutes"] == 92
        assert Decimal(str(second_body["gross_energy_kcal"])) == Decimal("410.00")
        assert second_body["activity_label"] == "Daily Walking • 9,150 steps"

        # Verify only a single row exists for that date
        list_res = await client.get("/api/v1/activities", params={"date": "2026-12-18"})
        assert list_res.status_code == status.HTTP_200_OK
        assert len(list_res.json()) == 1


@pytest.mark.asyncio
async def test_sync_activity_rejects_manual_source(session_factory) -> None:
    """POST /api/v1/activities/sync rejects non-health sources like manual or calori_workout."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    app = build_app(session_factory, active_user=user_a)

    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        res = await client.post(
            "/api/v1/activities/sync",
            json={
                "log_date": "2026-12-18",
                "activity_category": "walking",
                "activity_label": "Manual Walk",
                "duration_minutes": 30,
                "source": "manual",
                "external_sync_id": "daily_walk_2026-12-18",
            },
        )
        assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY


@pytest.mark.asyncio
async def test_sync_activity_isolates_users(session_factory) -> None:
    """Two users syncing the same external_sync_id receive isolated records."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app", role="authenticated")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="user_b@calori.app", role="authenticated")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    payload = {
        "log_date": "2026-12-18",
        "activity_category": "walking",
        "activity_label": "Daily Walking • 5,000 steps",
        "duration_minutes": 50,
        "gross_energy_kcal": 220.0,
        "source": "apple_health",
        "external_sync_id": "daily_walk_2026-12-18",
        "external_origin": "com.apple.CoreMotion",
    }

    async with AsyncClient(transport=ASGITransport(app=app_a), base_url="http://test") as client_a, AsyncClient(
        transport=ASGITransport(app=app_b), base_url="http://test"
    ) as client_b:
        res_a = await client_a.post("/api/v1/activities/sync", json=payload)
        res_b = await client_b.post("/api/v1/activities/sync", json=payload)
        assert res_a.status_code == status.HTTP_200_OK
        assert res_b.status_code == status.HTTP_200_OK
        assert res_a.json()["id"] != res_b.json()["id"]
        assert res_a.json()["user_id"] == USER_A_ID
        assert res_b.json()["user_id"] == USER_B_ID
