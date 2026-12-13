"""Phase 4 Production Readiness & Optimization Test Suite.

Covers:
1. Exact 18+ Date of Birth (DOB) validation around birthday boundaries (day before vs on birthday).
2. KVKK Art. 9 AI Vision opt-in consent grant/revoke persistence via /api/v1/settings.
3. Permanent Account & Data Deletion via DELETE /api/v1/profile with explicit confirmation & tenant isolation.
4. Health (/health) and Readiness (/ready) endpoints + baseline security headers & X-Request-ID.
5. Idempotent production Food & Exercise catalog seeder.
6. VisionQuotaManager daily per-user quota & monthly USD spend kill-switch.
"""

from __future__ import annotations

import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal

import pytest
import pytest_asyncio
from fastapi import status
from httpx import ASGITransport, AsyncClient
from pydantic import ValidationError
from sqlalchemy import event, select
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.db.seed_catalog import (
    PRODUCTION_EXERCISE_CATALOG,
    PRODUCTION_FOOD_CATALOG,
    seed_all_catalogs,
)
from app.main import create_application
from app.models import Base, BodyMeasurement, Exercise, FoodCatalogItem, UserProfile, UserSettings
from app.schemas.auth import AuthenticatedUser
from app.schemas.onboarding import OnboardingSubmitRequest
from app.schemas.profile import ProfileUpdate, validate_exact_adult_dob
from app.services.vision.interface import (
    VisionConfigurationError,
    VisionRateLimitExceededError,
)
from app.services.vision.quota_manager import VisionQuotaManager

USER_A_ID = "11111111-1111-4111-8111-111111111111"
USER_B_ID = "22222222-2222-4222-8222-222222222222"


@pytest_asyncio.fixture()
async def test_engine():
    engine = create_async_engine("sqlite+aiosqlite:///:memory:", echo=False)

    @event.listens_for(engine.sync_engine, "connect")
    def _enable_fks(dbapi_connection, _):
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    try:
        yield engine
    finally:
        await engine.dispose()


@pytest_asyncio.fixture()
async def session_factory(test_engine):
    return async_sessionmaker(test_engine, class_=AsyncSession, expire_on_commit=False)


def _make_app_for_user(session_factory, user_id: str):
    app = create_application()

    async def _override_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    async def _override_user() -> AuthenticatedUser:
        return AuthenticatedUser(
            user_id=user_id,
            email=f"{user_id[:8]}@calori.test",
            role="authenticated",
            aal="aal1",
            session_id="sess-test",
        )

    app.dependency_overrides[get_db_session] = _override_session
    app.dependency_overrides[get_rls_db_session] = _override_session
    app.dependency_overrides[get_current_user] = _override_user
    return app


# ==============================================================================
# 1. Exact 18+ Date of Birth Boundary Tests
# ==============================================================================


def test_exact_dob_boundary_day_before_and_on_18th_birthday() -> None:
    """Reject 1 day before 18th birthday; accept on exact 18th birthday and day after."""
    ref = date(2026, 11, 20)

    # Exact 18th birthday -> ALLOWED
    dob_exact_18 = date(2008, 11, 20)
    assert validate_exact_adult_dob(dob_exact_18, reference_date=ref) == dob_exact_18

    # Day after 18th birthday (already 18 years + 1 day) -> ALLOWED
    dob_18_plus_1d = date(2008, 11, 19)
    assert validate_exact_adult_dob(dob_18_plus_1d, reference_date=ref) == dob_18_plus_1d

    # Day before 18th birthday (17 years, 364 days) -> REJECTED
    dob_day_before_18 = date(2008, 11, 21)
    with pytest.raises(ValueError, match="18 and older"):
        validate_exact_adult_dob(dob_day_before_18, reference_date=ref)

    # Leap-year birthday (Feb 29, 2008): rejected on Feb 28, 2026; accepted on Mar 1, 2026
    leap_dob = date(2008, 2, 29)
    with pytest.raises(ValueError, match="18 and older"):
        validate_exact_adult_dob(leap_dob, reference_date=date(2026, 2, 28))
    assert validate_exact_adult_dob(leap_dob, reference_date=date(2026, 3, 1)) == leap_dob

    # Future DOB -> REJECTED
    with pytest.raises(ValueError, match="future"):
        validate_exact_adult_dob(date(2027, 1, 1), reference_date=ref)


def test_profile_and_onboarding_schemas_enforce_exact_dob_and_year_sync() -> None:
    """Verify ProfileUpdate and OnboardingSubmitRequest enforce exact DOB and sync with birth_year."""
    today = datetime.now(timezone.utc).date()
    dob_exact_18 = date(today.year - 18, today.month, today.day)
    dob_under_18 = dob_exact_18 + timedelta(days=1)

    # ProfileUpdate accepts exact 18th birthday
    upd_ok = ProfileUpdate(date_of_birth=dob_exact_18)
    assert upd_ok.date_of_birth == dob_exact_18

    # ProfileUpdate rejects day before 18th birthday
    with pytest.raises(ValidationError, match="18 and older"):
        ProfileUpdate(date_of_birth=dob_under_18)

    # ProfileUpdate rejects mismatched birth_year and date_of_birth
    with pytest.raises(ValidationError, match="must match"):
        ProfileUpdate(birth_year=dob_exact_18.year - 1, date_of_birth=dob_exact_18)

    # OnboardingSubmitRequest rejects minor DOB even if calendar year equals current_year - 18
    with pytest.raises(ValidationError, match="18 and older"):
        OnboardingSubmitRequest(
            display_name="Young User",
            birth_year=dob_under_18.year,
            date_of_birth=dob_under_18,
            height_cm=Decimal("175.0"),
            current_weight_kg=Decimal("70.0"),
            primary_goal="maintain_weight",
            activity_level="moderately_active",
        )


# ==============================================================================
# 2. KVKK Art. 9 AI Vision Consent Persistence
# ==============================================================================


@pytest.mark.asyncio
async def test_kvkk_ai_vision_consent_grant_and_revoke(session_factory) -> None:
    """Verify explicit opt-in consent grant records timestamp and revoke clears it."""
    app = _make_app_for_user(session_factory, USER_A_ID)
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        # Initial default is False / None
        res_init = await client.patch("/api/v1/settings", json={"language_code": "tr"})
        assert res_init.status_code == status.HTTP_200_OK
        body_init = res_init.json()
        assert body_init["ai_vision_consent_granted"] is False
        assert body_init["ai_vision_consent_at"] is None

        # Grant explicit consent
        res_grant = await client.patch(
            "/api/v1/settings",
            json={"ai_vision_consent_granted": True},
        )
        assert res_grant.status_code == status.HTTP_200_OK
        body_grant = res_grant.json()
        assert body_grant["ai_vision_consent_granted"] is True
        assert body_grant["ai_vision_consent_at"] is not None
        assert body_grant["ai_vision_consent_version"] == "kvkk-vision-v1.0"

        # Revoke consent
        res_revoke = await client.patch(
            "/api/v1/settings",
            json={"ai_vision_consent_granted": False},
        )
        assert res_revoke.status_code == status.HTTP_200_OK
        body_revoke = res_revoke.json()
        assert body_revoke["ai_vision_consent_granted"] is False
        assert body_revoke["ai_vision_consent_at"] is None
        assert body_revoke["ai_vision_consent_version"] == "withdrawn"

        # Withdrawal blocks subsequent AI Vision recognition requests with HTTP 403
        tiny_jpeg = (
            b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00"
            b"\xff\xdb\x00C\x00\xff\xc0\x00\x0b\x08\x00\x0a\x00\x0a\x01\x01\x11\x00\xff\xd9"
        )
        res_blocked = await client.post(
            "/api/v1/nutrition/ai/recognize",
            files={"image": ("meal.jpg", tiny_jpeg, "image/jpeg")},
        )
        assert res_blocked.status_code == status.HTTP_403_FORBIDDEN
        assert "withdrawn" in res_blocked.json()["detail"].lower()


@pytest.mark.asyncio
async def test_supabase_admin_auth_deletion_abstraction() -> None:
    """Verify backend-only SupabaseAdminAuthClient handles unconfigured, 200, 404, and 500 states."""
    import httpx
    from app.services.supabase_admin_service import SupabaseAdminAuthClient

    uid = uuid.uuid4()

    # 1. Unconfigured returns skipped_not_configured without claiming deletion
    unconfigured = SupabaseAdminAuthClient()
    res_skip = await unconfigured.delete_auth_user(uid)
    assert res_skip.deleted is False
    assert res_skip.status == "skipped_not_configured"

    # 2. Configured + HTTP 204 returns deleted=True
    def ok_handler(request: httpx.Request) -> httpx.Response:
        assert request.method == "DELETE"
        assert f"/auth/v1/admin/users/{uid}" in str(request.url)
        assert request.headers["Authorization"] == "Bearer test-service-role-key"
        return httpx.Response(204)

    async with httpx.AsyncClient(transport=httpx.MockTransport(ok_handler)) as mock_ok:
        client_ok = SupabaseAdminAuthClient(
            supabase_url="https://example.supabase.co",
            service_role_key="test-service-role-key",
            http_client=mock_ok,
        )
        assert "test-service-role-key" not in repr(client_ok)
        res_ok = await client_ok.delete_auth_user(uid)
        assert res_ok.deleted is True
        assert res_ok.status == "deleted"

    # 3. Upstream HTTP 500 returns failed without crashing
    def err_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(500, text="Internal error")

    async with httpx.AsyncClient(transport=httpx.MockTransport(err_handler)) as mock_err:
        client_err = SupabaseAdminAuthClient(
            supabase_url="https://example.supabase.co",
            service_role_key="test-service-role-key",
            http_client=mock_err,
        )
        res_err = await client_err.delete_auth_user(uid)
        assert res_err.deleted is False
        assert res_err.status == "failed"


# ==============================================================================
# 3. Permanent Account & Data Deletion (DELETE /api/v1/profile)
# ==============================================================================


@pytest.mark.asyncio
async def test_account_deletion_requires_confirmation_and_cascades_cleanly(session_factory) -> None:
    """Verify DELETE /api/v1/profile enforces confirmation, cascades records, and isolates tenants."""
    app_a = _make_app_for_user(session_factory, USER_A_ID)
    app_b = _make_app_for_user(session_factory, USER_B_ID)

    onboarding_payload = {
        "display_name": "Adult User",
        "birth_year": 1995,
        "date_of_birth": "1995-05-15",
        "height_cm": "178.0",
        "biological_sex": "male",
        "current_weight_kg": "76.0",
        "primary_goal": "maintain_weight",
        "activity_level": "moderately_active",
    }

    async with AsyncClient(transport=ASGITransport(app=app_a), base_url="http://test") as client_a:
        res_onb_a = await client_a.put("/api/v1/onboarding", json=onboarding_payload)
        assert res_onb_a.status_code == status.HTTP_200_OK
        assert res_onb_a.json()["date_of_birth"] == "1995-05-15"

        # Without confirm_deletion=true -> HTTP 400
        res_deny = await client_a.request("DELETE", "/api/v1/profile", json={"confirm_deletion": False})
        assert res_deny.status_code == status.HTTP_400_BAD_REQUEST

    async with AsyncClient(transport=ASGITransport(app=app_b), base_url="http://test") as client_b:
        res_onb_b = await client_b.put("/api/v1/onboarding", json=onboarding_payload)
        assert res_onb_b.status_code == status.HTTP_200_OK

    # User A permanently deletes their account
    async with AsyncClient(transport=ASGITransport(app=app_a), base_url="http://test") as client_a:
        res_del = await client_a.request("DELETE", "/api/v1/profile", json={"confirm_deletion": True})
        assert res_del.status_code == status.HTTP_200_OK
        del_body = res_del.json()
        assert del_body["deleted"] is True
        assert del_body["user_id"] == USER_A_ID

        # Subsequent GET /api/v1/profile returns 404
        res_after = await client_a.get("/api/v1/profile")
        assert res_after.status_code == status.HTTP_404_NOT_FOUND

    # Verify User A's measurements are cascaded and User B is completely untouched
    async with session_factory() as session:
        a_uuid = uuid.UUID(USER_A_ID)
        b_uuid = uuid.UUID(USER_B_ID)
        assert await session.scalar(select(UserProfile).where(UserProfile.id == a_uuid)) is None
        assert await session.scalar(select(BodyMeasurement).where(BodyMeasurement.user_id == a_uuid)) is None
        assert await session.scalar(select(UserProfile).where(UserProfile.id == b_uuid)) is not None
        assert await session.scalar(select(BodyMeasurement).where(BodyMeasurement.user_id == b_uuid)) is not None


# ==============================================================================
# 4. Health, Readiness & Security Headers
# ==============================================================================


@pytest.mark.asyncio
async def test_health_ready_and_security_headers(session_factory) -> None:
    """Verify /health, /ready DB probe, X-Request-ID, and security response headers."""
    app = _make_app_for_user(session_factory, USER_A_ID)
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        res_health = await client.get("/health")
        assert res_health.status_code == status.HTTP_200_OK
        assert res_health.json()["status"] == "ok"
        assert res_health.headers["X-Content-Type-Options"] == "nosniff"
        assert res_health.headers["X-Frame-Options"] == "DENY"
        assert res_health.headers["Referrer-Policy"] == "no-referrer"
        assert "X-Request-ID" in res_health.headers
        assert "X-Process-Time-Ms" in res_health.headers

        res_ready = await client.get("/ready")
        assert res_ready.status_code == status.HTTP_200_OK
        ready_body = res_ready.json()
        assert ready_body["status"] == "ready"
        assert ready_body["database"] == "ok"
        assert ready_body["vision_provider_enabled"] is False
        assert ready_body["vision_live_calls_enabled"] is False


# ==============================================================================
# 5. Idempotent Production Catalog Seeder
# ==============================================================================


@pytest.mark.asyncio
async def test_production_catalog_seeder_idempotency(session_factory) -> None:
    """Verify food and exercise catalog seeders insert verified records once and are idempotent."""
    async with session_factory() as session:
        first_run = await seed_all_catalogs(session)
        await session.commit()
        assert first_run["foods_inserted"] == len(PRODUCTION_FOOD_CATALOG)
        assert first_run["exercises_inserted"] == len(PRODUCTION_EXERCISE_CATALOG)

        second_run = await seed_all_catalogs(session)
        await session.commit()
        assert second_run["foods_inserted"] == 0
        assert second_run["exercises_inserted"] == 0

        food_count = len((await session.scalars(select(FoodCatalogItem))).all())
        ex_count = len((await session.scalars(select(Exercise))).all())
        assert food_count == len(PRODUCTION_FOOD_CATALOG)
        assert ex_count == len(PRODUCTION_EXERCISE_CATALOG)


# ==============================================================================
# 6. VisionQuotaManager Daily Quota & Monthly Spend Kill-Switch
# ==============================================================================


def test_vision_quota_manager_zero_budget_and_daily_limits() -> None:
    """Verify $0.00 kill-switch halts paid calls and per-user daily quotas enforce caps."""
    user_id = uuid.uuid4()

    # Default $0.00 budget immediately blocks any non-zero estimated cost
    zero_budget_mgr = VisionQuotaManager(daily_user_limit=10, monthly_budget_usd=Decimal("0.00"))
    with pytest.raises(VisionConfigurationError, match="kill-switch"):
        zero_budget_mgr.check_and_record(user_id, Decimal("0.0002"))

    # Funded pilot budget enforces daily per-user cap (2 scans/day)
    pilot_mgr = VisionQuotaManager(daily_user_limit=2, monthly_budget_usd=Decimal("1.00"))
    d1 = pilot_mgr.check_and_record(user_id, Decimal("0.001"))
    assert d1.allowed is True
    assert d1.user_daily_used == 1
    d2 = pilot_mgr.check_and_record(user_id, Decimal("0.001"))
    assert d2.user_daily_used == 2

    with pytest.raises(VisionRateLimitExceededError, match="Daily AI meal scan quota exceeded"):
        pilot_mgr.check_and_record(user_id, Decimal("0.001"))

    # Monthly spend ceiling trips kill-switch for another user
    tight_budget_mgr = VisionQuotaManager(daily_user_limit=10, monthly_budget_usd=Decimal("0.005"))
    tight_budget_mgr.check_and_record(uuid.uuid4(), Decimal("0.004"))
    with pytest.raises(VisionConfigurationError, match="kill-switch"):
        tight_budget_mgr.check_and_record(uuid.uuid4(), Decimal("0.002"))
