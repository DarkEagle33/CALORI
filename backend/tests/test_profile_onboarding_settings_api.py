"""Comprehensive API tests for Profile, Body Measurements, Fitness Goals, Onboarding, and Settings."""

from __future__ import annotations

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

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models import (
    Base,
    BodyMeasurement,
    FitnessGoal,
    UserProfile,
    UserSettings,
    WeightMeasurement,
)
from app.models.base import utc_now
from app.models.domain_values import DEFAULT_THEME_PALETTE
from app.schemas.auth import AuthenticatedUser

USER_A_ID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
USER_B_ID = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"


@pytest_asyncio.fixture()
async def test_engine():
    """Create an isolated in-memory SQLite async engine with PRAGMA foreign_keys = ON."""
    engine = create_async_engine(
        "sqlite+aiosqlite:///:memory:",
        echo=False,
    )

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
    """Provide an async session factory for the test engine."""
    return async_sessionmaker(
        bind=test_engine,
        class_=AsyncSession,
        expire_on_commit=False,
        autoflush=False,
    )


def build_app(session_factory, active_user: AuthenticatedUser | None):
    """Build a test FastAPI instance with overridden session and current user dependencies."""
    app = create_application()

    async def _override_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    async def _override_rls_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db_session] = _override_db_session
    app.dependency_overrides[get_rls_db_session] = _override_rls_db_session

    if active_user is not None:
        app.dependency_overrides[get_current_user] = lambda: active_user
    else:
        # Do not override get_current_user so real missing auth raises 401 / 403
        pass

    return app


@pytest.mark.asyncio
async def test_unauthenticated_requests_rejected(session_factory) -> None:
    """Verify that requests without JWT tokens are rejected with 401 Unauthorized."""
    app = build_app(session_factory, active_user=None)
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        endpoints = [
            ("GET", "/api/v1/profile"),
            ("PATCH", "/api/v1/profile"),
            ("GET", "/api/v1/profile/measurements"),
            ("POST", "/api/v1/profile/measurements"),
            ("GET", "/api/v1/profile/goals"),
            ("PATCH", "/api/v1/profile/goals"),
            ("GET", "/api/v1/onboarding"),
            ("PUT", "/api/v1/onboarding"),
            ("GET", "/api/v1/settings"),
            ("PATCH", "/api/v1/settings"),
        ]
        for method, url in endpoints:
            response = await client.request(method, url)
            assert response.status_code == status.HTTP_401_UNAUTHORIZED, f"{method} {url} was not 401"


@pytest.mark.asyncio
async def test_profile_get_returns_404_when_uninitialized_and_never_writes(session_factory) -> None:
    """Verify GET /api/v1/profile strictly returns 404 without creating database records."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. GET profile returns 404 when no profile exists
        res = await client.get("/api/v1/profile")
        assert res.status_code == status.HTTP_404_NOT_FOUND
        assert res.json()["detail"] == "Profile not found for authenticated user."

        # 2. Repeated GET requests strictly remain 404 and never create records
        res_repeat = await client.get("/api/v1/profile")
        assert res_repeat.status_code == status.HTTP_404_NOT_FOUND

        # 3. GET measurements returns empty list without committing or mutating
        res_meas = await client.get("/api/v1/profile/measurements")
        assert res_meas.status_code == status.HTTP_200_OK
        assert res_meas.json() == []

        # 4. GET profile is STILL 404 (measurements read did not create profile)
        res_after_meas = await client.get("/api/v1/profile")
        assert res_after_meas.status_code == status.HTTP_404_NOT_FOUND


@pytest.mark.asyncio
async def test_onboarding_creates_profile_and_subsequent_get_returns_200(session_factory) -> None:
    """Verify PUT /api/v1/onboarding creates profile from scratch, enabling GET and PATCH."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. User initially has no profile
        res_initial = await client.get("/api/v1/profile")
        assert res_initial.status_code == status.HTTP_404_NOT_FOUND

        # 2. User submits onboarding without pre-existing profile
        submit_payload = {
            "display_name": "Calori Champion",
            "birth_year": 1995,
            "height_cm": 178.0,
            "biological_sex": "male",
            "energy_estimation_method": "weight_based",
            "current_weight_kg": 76.5,
            "waist_cm": 82.0,
            "primary_goal": "lose_weight",
            "preferred_pace": "steady",
            "target_weight_kg": 72.0,
            "activity_level": "moderately_active",
            "confirmed_personalization_notice": True,
            "preferred_language": "en",
            "preferred_theme_palette": "amber_warm",
            "preferred_theme_mode": "light",
        }
        res_submit = await client.put("/api/v1/onboarding", json=submit_payload)
        assert res_submit.status_code == status.HTTP_200_OK

        # 3. GET /api/v1/profile now succeeds with 200 OK
        res = await client.get("/api/v1/profile")
        assert res.status_code == status.HTTP_200_OK
        data = res.json()
        assert data["id"] == USER_A_ID
        assert data["email"] == "user_a@calori.app"
        assert data["display_name"] == "Calori Champion"
        assert data["birth_year"] == 1995
        assert data["preferred_theme_palette"] == "amber_warm"
        assert data["preferred_theme_mode"] == "light"
        assert data["preferred_language"] == "en"
        assert data["latest_measurement"] is not None
        assert data["fitness_goal"] is not None

        # 4. PATCH updates profile info
        patch_payload = {
            "display_name": "Antigravity Lifter",
            "birth_year": 1996,
            "biological_sex": "female",
            "preferred_theme_palette": "green_natural",
            "preferred_language": "tr",
        }
        patch_res = await client.patch("/api/v1/profile", json=patch_payload)
        assert patch_res.status_code == status.HTTP_200_OK
        updated = patch_res.json()
        assert updated["display_name"] == "Antigravity Lifter"
        assert updated["birth_year"] == 1996
        assert updated["biological_sex"] == "female"
        assert updated["preferred_theme_palette"] == "green_natural"
        assert updated["preferred_language"] == "tr"

        # 5. Invalid theme palette rejected
        invalid_res = await client.patch("/api/v1/profile", json={"preferred_theme_palette": "neon_rainbow"})
        assert invalid_res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # 6. Invalid language rejected
        invalid_lang = await client.patch("/api/v1/profile", json={"preferred_language": "de"})
        assert invalid_lang.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY


@pytest.mark.asyncio
async def test_measurement_lifecycle_and_daily_weight_sync(session_factory) -> None:
    """Verify measurement CRUD lifecycle and daily weight measurement synchronization."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="lifter@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. POST a new measurement
        post_data = {
            "height_cm": 182.5,
            "weight_kg": 80.4,
            "waist_cm": 84.0,
            "body_fat_percentage": 15.2,
        }
        res_post = await client.post("/api/v1/profile/measurements", json=post_data)
        assert res_post.status_code == status.HTTP_201_CREATED
        created = res_post.json()
        measurement_id = created["id"]
        assert created["user_id"] == USER_A_ID
        assert float(created["weight_kg"]) == 80.4
        assert float(created["height_cm"]) == 182.5

        # 2. GET measurements list
        res_list = await client.get("/api/v1/profile/measurements")
        assert res_list.status_code == status.HTTP_200_OK
        items = res_list.json()
        assert len(items) == 1
        assert items[0]["id"] == measurement_id

        # 3. Verify GET /api/v1/profile includes latest_measurement
        res_profile = await client.get("/api/v1/profile")
        assert res_profile.status_code == status.HTTP_200_OK
        prof = res_profile.json()
        assert prof["latest_measurement"] is not None
        assert prof["latest_measurement"]["id"] == measurement_id

        # 4. PATCH measurement updates weight and circumferences
        patch_data = {"weight_kg": 79.8, "waist_cm": 83.5}
        res_patch = await client.patch(f"/api/v1/profile/measurements/{measurement_id}", json=patch_data)
        assert res_patch.status_code == status.HTTP_200_OK
        updated_meas = res_patch.json()
        assert float(updated_meas["weight_kg"]) == 79.8
        assert float(updated_meas["waist_cm"]) == 83.5

        # 5. DELETE measurement
        res_del = await client.delete(f"/api/v1/profile/measurements/{measurement_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT

        # 6. GET list is now empty
        res_empty = await client.get("/api/v1/profile/measurements")
        assert res_empty.status_code == status.HTTP_200_OK
        assert res_empty.json() == []


@pytest.mark.asyncio
async def test_cross_user_measurement_access_rejection(session_factory) -> None:
    """Verify that User B cannot access, update, or delete User A's measurement."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="owner@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="intruder@calori.app")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    # User A creates a measurement
    transport_a = ASGITransport(app=app_a)
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        res = await client_a.post(
            "/api/v1/profile/measurements",
            json={"height_cm": 175.0, "weight_kg": 72.0},
        )
        assert res.status_code == status.HTTP_201_CREATED
        meas_id = res.json()["id"]

    # User B attempts to access, patch, or delete User A's measurement
    transport_b = ASGITransport(app=app_b)
    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        # User B list does not show User A's measurement
        res_list = await client_b.get("/api/v1/profile/measurements")
        assert res_list.status_code == status.HTTP_200_OK
        assert res_list.json() == []

        # User B cannot patch User A's measurement
        res_patch = await client_b.patch(
            f"/api/v1/profile/measurements/{meas_id}",
            json={"weight_kg": 99.0},
        )
        assert res_patch.status_code == status.HTTP_404_NOT_FOUND

        # User B cannot delete User A's measurement
        res_del = await client_b.delete(f"/api/v1/profile/measurements/{meas_id}")
        assert res_del.status_code == status.HTTP_404_NOT_FOUND

    # User A's measurement remains completely untouched
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        res_check = await client_a.get("/api/v1/profile/measurements")
        assert res_check.status_code == status.HTTP_200_OK
        assert len(res_check.json()) == 1
        assert float(res_check.json()[0]["weight_kg"]) == 72.0


@pytest.mark.asyncio
async def test_fitness_goals_get_and_patch_lifecycle(session_factory) -> None:
    """Verify FitnessGoal GET auto-creates uninitialized targets and PATCH updates goals and targets."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="goals@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. GET goals returns not_set with NULL targets
        res = await client.get("/api/v1/profile/goals")
        assert res.status_code == status.HTTP_200_OK
        goal = res.json()
        assert goal["primary_goal"] == "lose_weight"
        assert goal["targets_status"] == "not_set"
        assert goal["daily_calorie_target_kcal"] is None
        assert goal["daily_protein_target_grams"] is None
        assert goal["targets_confirmed_at"] is None

        # 2. PATCH goal preferences without targets preserves not_set
        res_pref = await client.patch(
            "/api/v1/profile/goals",
            json={"primary_goal": "build_muscle", "goal_pace": "focused", "target_weight_kg": 85.0},
        )
        assert res_pref.status_code == status.HTTP_200_OK
        updated_goal = res_pref.json()
        assert updated_goal["primary_goal"] == "build_muscle"
        assert updated_goal["goal_pace"] == "focused"
        assert float(updated_goal["target_weight_kg"]) == 85.0
        assert updated_goal["targets_status"] == "not_set"
        assert updated_goal["daily_calorie_target_kcal"] is None

        # 3. PATCH with explicit calorie and macro targets transitions to user_set
        res_targets = await client.patch(
            "/api/v1/profile/goals",
            json={
                "daily_calorie_target_kcal": 2600,
                "daily_protein_target_grams": 180,
                "daily_carbs_target_grams": 300,
                "daily_fat_target_grams": 75,
                "daily_water_target_ml": 3500,
            },
        )
        assert res_targets.status_code == status.HTTP_200_OK
        confirmed_goal = res_targets.json()
        assert confirmed_goal["daily_calorie_target_kcal"] == 2600
        assert confirmed_goal["daily_protein_target_grams"] == 180
        assert confirmed_goal["targets_status"] == "user_set"
        assert confirmed_goal["targets_confirmed_at"] is not None


@pytest.mark.asyncio
async def test_onboarding_status_and_submit_lifecycle(session_factory) -> None:
    """Verify Onboarding status inspection and transactional submission."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="newbie@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Onboarding status initially incomplete
        res_status = await client.get("/api/v1/onboarding")
        assert res_status.status_code == status.HTTP_200_OK
        status_data = res_status.json()
        assert status_data["is_completed"] is False
        assert status_data["completed_at"] is None

        # 2. Submit complete onboarding data
        submit_payload = {
            "display_name": "Calori Champion",
            "birth_year": 1992,
            "height_cm": 178.0,
            "biological_sex": "male",
            "energy_estimation_method": "weight_based",
            "current_weight_kg": 76.5,
            "waist_cm": 82.0,
            "primary_goal": "lose_weight",
            "preferred_pace": "steady",
            "target_weight_kg": 72.0,
            "activity_level": "moderately_active",
            "confirmed_personalization_notice": True,
            "preferred_language": "en",
            "preferred_theme_palette": "amber_warm",
            "preferred_theme_mode": "light",
        }
        res_submit = await client.put("/api/v1/onboarding", json=submit_payload)
        assert res_submit.status_code == status.HTTP_200_OK
        profile = res_submit.json()
        assert profile["onboarding_completed_at"] is not None
        assert profile["display_name"] == "Calori Champion"
        assert profile["latest_measurement"] is not None
        assert float(profile["latest_measurement"]["weight_kg"]) == 76.5
        assert profile["fitness_goal"] is not None
        # Targets MUST remain NULL with targets_status = 'not_set'
        assert profile["fitness_goal"]["targets_status"] == "not_set"
        assert profile["fitness_goal"]["daily_calorie_target_kcal"] is None

        # 3. GET /api/v1/onboarding is now completed
        res_status2 = await client.get("/api/v1/onboarding")
        assert res_status2.status_code == status.HTTP_200_OK
        status_data2 = res_status2.json()
        assert status_data2["is_completed"] is True
        assert status_data2["has_profile"] is True
        assert status_data2["has_measurements"] is True
        assert status_data2["has_fitness_goals"] is True

        # 4. Repeated submission is idempotent
        res_repeat = await client.put("/api/v1/onboarding", json=submit_payload)
        assert res_repeat.status_code == status.HTTP_200_OK


@pytest.mark.asyncio
async def test_settings_get_and_patch(session_factory) -> None:
    """Verify user settings retrieval and partial patch updates."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="settings_tester@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. GET settings returns defaults
        res = await client.get("/api/v1/settings")
        assert res.status_code == status.HTTP_200_OK
        settings = res.json()
        assert settings["theme_palette"] == "amber_warm"
        assert settings["theme_mode"] == "light"
        assert settings["language_code"] == "en"
        assert settings["kibo_prompt_style"] == "friendly"
        assert settings["ai_provider_mode"] == "google_gemini"

        # 2. PATCH settings updates specific fields
        patch_payload = {
            "theme_palette": "teal_turquoise",
            "kibo_prompt_style": "analytical",
            "workout_default_rest_seconds": 120,
            "hydration_reminders_enabled": True,
        }
        res_patch = await client.patch("/api/v1/settings", json=patch_payload)
        assert res_patch.status_code == status.HTTP_200_OK
        updated = res_patch.json()
        assert updated["theme_palette"] == "teal_turquoise"
        assert updated["kibo_prompt_style"] == "analytical"
        assert updated["workout_default_rest_seconds"] == 120
        assert updated["hydration_reminders_enabled"] is True

        # 3. Invalid AI provider rejected
        res_invalid_ai = await client.patch("/api/v1/settings", json={"ai_provider_mode": "unsupported_llm"})
        assert res_invalid_ai.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY


@pytest.mark.asyncio
async def test_canonical_domain_values_exhaustive(session_factory) -> None:
    """Verify that every canonical enum value is accepted and non-canonical values are rejected."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="canonical@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Exhaustive Theme Palettes: amber_warm, green_natural, deep_blue, teal_turquoise
        for palette in ("amber_warm", "green_natural", "deep_blue", "teal_turquoise"):
            res = await client.patch("/api/v1/profile", json={"preferred_theme_palette": palette})
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["preferred_theme_palette"] == palette

        # Rejection of non-canonical palettes from stale docs
        for bad_palette in ("forest_calm", "ocean_breeze", "crimson_energy", "neon"):
            res = await client.patch("/api/v1/profile", json={"preferred_theme_palette": bad_palette})
            assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # 2. Exhaustive Theme Modes: system, light, dark
        for mode in ("system", "light", "dark"):
            res = await client.patch("/api/v1/profile", json={"preferred_theme_mode": mode})
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["preferred_theme_mode"] == mode

        # 3. Exhaustive Primary Goals
        for goal in ("lose_weight", "maintain_weight", "gain_weight", "build_muscle", "improve_general_fitness"):
            res = await client.patch("/api/v1/profile/goals", json={"primary_goal": goal})
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["primary_goal"] == goal

        # 4. Exhaustive Activity Levels
        for activity in ("sedentary", "lightly_active", "moderately_active", "very_active", "extremely_active"):
            res = await client.patch("/api/v1/profile/goals", json={"activity_level": activity})
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["activity_level"] == activity

        # 5. Exhaustive Goal Paces: gradual, steady, focused
        for pace in ("gradual", "steady", "focused"):
            res = await client.patch("/api/v1/profile/goals", json={"goal_pace": pace})
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["goal_pace"] == pace

        # Rejection of non-canonical paces
        for bad_pace in ("relaxed", "accelerated", "normal", "fast"):
            res = await client.patch("/api/v1/profile/goals", json={"goal_pace": bad_pace})
            assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # 6. Exhaustive Kibo Personalities: friendly, analytical, energetic, supportive
        for personality in ("friendly", "analytical", "energetic", "supportive"):
            res = await client.patch("/api/v1/settings", json={"kibo_prompt_style": personality})
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["kibo_prompt_style"] == personality

        # Rejection of non-canonical personalities
        for bad_p in ("stoic", "balanced", "empathetic", "high_energy", "quiet"):
            res = await client.patch("/api/v1/settings", json={"kibo_prompt_style": bad_p})
            assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # 7. Exhaustive AI Providers: google_gemini, openai, custom_api
        for provider in ("google_gemini", "openai", "custom_api"):
            res = await client.patch("/api/v1/settings", json={"ai_provider_mode": provider})
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["ai_provider_mode"] == provider

        # Rejection of non-canonical AI providers
        for bad_ai in ("gemini", "deepseek", "anthropic", "local_onnx", "system_default"):
            res = await client.patch("/api/v1/settings", json={"ai_provider_mode": bad_ai})
            assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY


@pytest.mark.asyncio
async def test_targets_status_cannot_be_manipulated_by_client(session_factory) -> None:
    """Verify that client cannot force recommendation_accepted via PATCH /api/v1/profile/goals."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="security_tester@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Attempting to supply targets_status directly is rejected by Pydantic extra='forbid'
        res_spoof = await client.patch(
            "/api/v1/profile/goals",
            json={
                "daily_calorie_target_kcal": 2100,
                "targets_status": "recommendation_accepted",
            },
        )
        assert res_spoof.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # Setting calorie targets properly without spoofed field transitions strictly to user_set
        res_valid = await client.patch(
            "/api/v1/profile/goals",
            json={"daily_calorie_target_kcal": 2100},
        )
        assert res_valid.status_code == status.HTTP_200_OK
        data = res_valid.json()
        assert data["daily_calorie_target_kcal"] == 2100
        assert data["targets_status"] == "user_set"
        assert data["targets_confirmed_at"] is not None


@pytest.mark.asyncio
async def test_recommendation_acceptance_boundary_and_cross_user_isolation(session_factory) -> None:
    """Verify recommendation acceptance service boundary, status transitions, and cross-user isolation."""
    from app.models.analytics import CalorieTargetRecommendation
    from app.models.base import utc_now
    from app.services.profile_service import accept_calorie_recommendation

    user_a_uuid = uuid.UUID(USER_A_ID)
    user_b_uuid = uuid.UUID(USER_B_ID)

    # 1. Create a pending recommendation for User A
    rec_id = uuid.uuid4()
    async with session_factory() as session:
        # Ensure user A profile exists
        from app.services.profile_service import get_or_create_profile
        await get_or_create_profile(session, user_a_uuid)
        await get_or_create_profile(session, user_b_uuid)

        rec = CalorieTargetRecommendation(
            id=rec_id,
            user_id=user_a_uuid,
            recommendation_signature="test-sig-12345",
            generated_for_date=utc_now().date(),
            current_calorie_target_kcal=2000,
            recommended_calorie_target_kcal=2250,
            delta_kcal=250,
            recommended_protein_grams=165,
            recommended_carbs_grams=230,
            recommended_fat_grams=70,
            confidence_level="high",
            rationale_code="adaptive_tdee_surplus",
            status="pending",
            responded_at=None,
        )
        session.add(rec)
        await session.commit()

    # 2. User B attempts to accept User A's recommendation -> Rejected with 404
    async with session_factory() as session:
        from fastapi import HTTPException
        with pytest.raises(HTTPException) as exc_info:
            await accept_calorie_recommendation(session, user_b_uuid, rec_id)
        assert exc_info.value.status_code == status.HTTP_404_NOT_FOUND

    # 3. User A accepts their own recommendation -> Successfully applied
    async with session_factory() as session:
        goal = await accept_calorie_recommendation(session, user_a_uuid, rec_id)
        await session.commit()
        assert goal.targets_status == "recommendation_accepted"
        assert goal.daily_calorie_target_kcal == 2250
        assert goal.daily_protein_target_grams == 165
        assert goal.targets_confirmed_at is not None

    # 4. User A attempts to accept the already-accepted recommendation -> 409 Conflict
    async with session_factory() as session:
        with pytest.raises(HTTPException) as exc_info2:
            await accept_calorie_recommendation(session, user_a_uuid, rec_id)
        assert exc_info2.value.status_code == status.HTTP_409_CONFLICT


@pytest.mark.asyncio
async def test_manual_vs_synced_weight_measurement_ownership_and_date_change(session_factory) -> None:
    """Verify manual weight entries are never overwritten by profile sync, date changes are handled, and deletes preserve manual records."""
    from datetime import timedelta
    from app.models.analytics import WeightMeasurement
    from app.models.base import utc_now
    from sqlalchemy import select

    user = AuthenticatedUser(user_id=USER_A_ID, email="weight_sync@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    now = utc_now()
    today = now.date()
    yesterday = today - timedelta(days=1)
    day_before = today - timedelta(days=2)

    # 1. Pre-insert a manual weight entry for today
    async with session_factory() as session:
        from app.services.profile_service import get_or_create_profile
        await get_or_create_profile(session, uuid.UUID(USER_A_ID))
        manual_weight = WeightMeasurement(
            user_id=uuid.UUID(USER_A_ID),
            log_date=today,
            measured_at=now,
            weight_kg=Decimal("85.50"),
            body_fat_percentage=Decimal("19.0"),
            source="manual",
            notes="Morning scale reading",
        )
        session.add(manual_weight)
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 2. POST a body measurement for TODAY with weight 84.0 kg
        res_post_today = await client.post(
            "/api/v1/profile/measurements",
            json={
                "measured_at": now.isoformat(),
                "height_cm": 180.0,
                "weight_kg": 84.0,
            },
        )
        assert res_post_today.status_code == status.HTTP_201_CREATED

        # 3. Verify that the manual weight entry for today was NOT overwritten
        async with session_factory() as session:
            stmt = select(WeightMeasurement).where(
                WeightMeasurement.user_id == uuid.UUID(USER_A_ID),
                WeightMeasurement.log_date == today,
            )
            w_today = await session.scalar(stmt)
            assert w_today is not None
            assert w_today.source == "manual"
            assert float(w_today.weight_kg) == 85.50
            assert w_today.notes == "Morning scale reading"

        # 4. POST a body measurement for YESTERDAY with weight 83.0 kg
        yesterday_dt = datetime.combine(yesterday, datetime.min.time(), tzinfo=timezone.utc) + timedelta(hours=8)
        res_post_yesterday = await client.post(
            "/api/v1/profile/measurements",
            json={
                "measured_at": yesterday_dt.isoformat(),
                "height_cm": 180.0,
                "weight_kg": 83.0,
            },
        )
        assert res_post_yesterday.status_code == status.HTTP_201_CREATED
        yesterday_meas_id = res_post_yesterday.json()["id"]

        # Verify yesterday's WeightMeasurement was created with source='profile_sync'
        async with session_factory() as session:
            stmt_y = select(WeightMeasurement).where(
                WeightMeasurement.user_id == uuid.UUID(USER_A_ID),
                WeightMeasurement.log_date == yesterday,
            )
            w_yest = await session.scalar(stmt_y)
            assert w_yest is not None
            assert w_yest.source == "profile_sync"
            assert float(w_yest.weight_kg) == 83.0

        # 5. Move yesterday's measurement to DAY_BEFORE_YESTERDAY via PATCH
        day_before_dt = datetime.combine(day_before, datetime.min.time(), tzinfo=timezone.utc) + timedelta(hours=9)
        res_patch_date = await client.patch(
            f"/api/v1/profile/measurements/{yesterday_meas_id}",
            json={
                "measured_at": day_before_dt.isoformat(),
                "weight_kg": 82.5,
            },
        )
        assert res_patch_date.status_code == status.HTTP_200_OK

        # Verify:
        # - Yesterday's synced weight was cleaned up
        # - Day before yesterday now has the synced weight record
        async with session_factory() as session:
            stmt_old = select(WeightMeasurement).where(
                WeightMeasurement.user_id == uuid.UUID(USER_A_ID),
                WeightMeasurement.log_date == yesterday,
            )
            assert await session.scalar(stmt_old) is None

            stmt_new = select(WeightMeasurement).where(
                WeightMeasurement.user_id == uuid.UUID(USER_A_ID),
                WeightMeasurement.log_date == day_before,
            )
            w_new = await session.scalar(stmt_new)
            assert w_new is not None
            assert w_new.source == "profile_sync"
            assert float(w_new.weight_kg) == 82.5

        # 6. Delete the measurement on day_before
        res_del = await client.delete(f"/api/v1/profile/measurements/{yesterday_meas_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT

        # Verify:
        # - Day before synced weight is deleted
        # - Today's manual weight is STILL completely intact
        async with session_factory() as session:
            assert await session.scalar(stmt_new) is None

            w_today_after = await session.scalar(select(WeightMeasurement).where(
                WeightMeasurement.user_id == uuid.UUID(USER_A_ID),
                WeightMeasurement.log_date == today,
            ))
            assert w_today_after is not None
            assert w_today_after.source == "manual"
            assert float(w_today_after.weight_kg) == 85.50


@pytest.mark.asyncio
async def test_onboarding_idempotency_and_no_duplicate_initial_measurement(session_factory) -> None:
    """Verify first submission creates initial records and repeated submission never duplicates them."""
    test_user_id = "11111111-2222-3333-4444-555555555555"
    user = AuthenticatedUser(user_id=test_user_id, email="idempotency@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    payload = {
        "display_name": "Idempotent User",
        "birth_year": 1998,
        "height_cm": 180.0,
        "biological_sex": "male",
        "energy_estimation_method": "weight_based",
        "current_weight_kg": 78.0,
        "waist_cm": 84.0,
        "primary_goal": "lose_weight",
        "preferred_pace": "steady",
        "target_weight_kg": 74.0,
        "activity_level": "moderately_active",
        "confirmed_personalization_notice": True,
        "preferred_language": "en",
        "preferred_theme_palette": "amber_warm",
        "preferred_theme_mode": "light",
    }

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. First onboarding submission
        res1 = await client.put("/api/v1/onboarding", json=payload)
        assert res1.status_code == status.HTTP_200_OK

        async with session_factory() as session:
            # Check row counts
            uid = uuid.UUID(test_user_id)
            profiles = (await session.scalars(select(UserProfile).where(UserProfile.id == uid))).all()
            assert len(profiles) == 1
            assert profiles[0].onboarding_completed_at is not None

            measurements = (await session.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == uid))).all()
            assert len(measurements) == 1
            assert float(measurements[0].weight_kg) == 78.0

            weights = (await session.scalars(select(WeightMeasurement).where(WeightMeasurement.user_id == uid))).all()
            assert len(weights) == 1

            goals = (await session.scalars(select(FitnessGoal).where(FitnessGoal.user_id == uid))).all()
            assert len(goals) == 1
            assert goals[0].targets_status == "not_set"

        # 2. Repeated identical submission (e.g. client retry after timeout)
        res2 = await client.put("/api/v1/onboarding", json=payload)
        assert res2.status_code == status.HTTP_200_OK

        async with session_factory() as session:
            # Check row counts remain strictly 1 (no duplicates!)
            measurements2 = (await session.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == uid))).all()
            assert len(measurements2) == 1, "Duplicate initial BodyMeasurement created on repeated submission!"

            weights2 = (await session.scalars(select(WeightMeasurement).where(WeightMeasurement.user_id == uid))).all()
            assert len(weights2) == 1, "Duplicate WeightMeasurement created on repeated submission!"

            goals2 = (await session.scalars(select(FitnessGoal).where(FitnessGoal.user_id == uid))).all()
            assert len(goals2) == 1

            profiles2 = (await session.scalars(select(UserProfile).where(UserProfile.id == uid))).all()
            assert len(profiles2) == 1


@pytest.mark.asyncio
async def test_onboarding_repeated_submission_with_updated_profile_info(session_factory) -> None:
    """Verify repeated submission with updated fields updates records in-place without duplicating."""
    test_user_id = "22222222-3333-4444-5555-666666666666"
    user = AuthenticatedUser(user_id=test_user_id, email="update_onboarding@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    payload_initial = {
        "display_name": "Initial Name",
        "birth_year": 1990,
        "height_cm": 175.0,
        "biological_sex": "female",
        "energy_estimation_method": "weight_based",
        "current_weight_kg": 65.0,
        "primary_goal": "maintain_weight",
        "activity_level": "lightly_active",
        "confirmed_personalization_notice": True,
        "preferred_language": "en",
        "preferred_theme_palette": "amber_warm",
        "preferred_theme_mode": "light",
    }

    payload_updated = {
        **payload_initial,
        "display_name": "Updated Name",
        "height_cm": 176.0,
        "current_weight_kg": 64.0,
        "waist_cm": 70.0,
        "primary_goal": "build_muscle",
    }

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # First submission
        res1 = await client.put("/api/v1/onboarding", json=payload_initial)
        assert res1.status_code == status.HTTP_200_OK

        # Second submission with updated values
        res2 = await client.put("/api/v1/onboarding", json=payload_updated)
        assert res2.status_code == status.HTTP_200_OK
        data = res2.json()
        assert data["display_name"] == "Updated Name"
        assert float(data["latest_measurement"]["height_cm"]) == 176.0
        assert float(data["latest_measurement"]["weight_kg"]) == 64.0
        assert data["fitness_goal"]["primary_goal"] == "build_muscle"

        # Verify database has strictly 1 record per entity
        async with session_factory() as session:
            uid = uuid.UUID(test_user_id)
            measurements = (await session.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == uid))).all()
            assert len(measurements) == 1
            assert float(measurements[0].height_cm) == 176.0
            assert float(measurements[0].weight_kg) == 64.0
            assert float(measurements[0].waist_cm) == 70.0


@pytest.mark.asyncio
async def test_onboarding_preserves_user_confirmed_fitness_targets(session_factory) -> None:
    """Verify re-submitting onboarding does not overwrite user-confirmed macro/calorie targets."""
    test_user_id = "33333333-4444-5555-6666-777777777777"
    user = AuthenticatedUser(user_id=test_user_id, email="confirmed_targets@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    payload = {
        "display_name": "Target Holder",
        "birth_year": 1992,
        "height_cm": 172.0,
        "biological_sex": "male",
        "energy_estimation_method": "weight_based",
        "current_weight_kg": 75.0,
        "primary_goal": "lose_weight",
        "preferred_pace": "steady",
        "target_weight_kg": 70.0,
        "activity_level": "moderately_active",
        "confirmed_personalization_notice": True,
        "preferred_language": "en",
        "preferred_theme_palette": "amber_warm",
        "preferred_theme_mode": "light",
    }

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Onboarding sets targets_status = 'not_set'
        res1 = await client.put("/api/v1/onboarding", json=payload)
        assert res1.status_code == status.HTTP_200_OK

        # 2. User confirms custom targets
        uid = uuid.UUID(test_user_id)
        now = utc_now()
        async with session_factory() as session:
            goal = await session.scalar(select(FitnessGoal).where(FitnessGoal.user_id == uid))
            assert goal is not None
            goal.targets_status = "user_set"
            goal.daily_calorie_target_kcal = 2150
            goal.daily_protein_target_grams = 150
            goal.daily_carbs_target_grams = 220
            goal.daily_fat_target_grams = 65
            goal.daily_water_target_ml = 2500
            goal.targets_confirmed_at = now
            await session.commit()

        # 3. User re-submits onboarding (e.g. changing activity level to very_active)
        payload_re = {**payload, "activity_level": "very_active"}
        res2 = await client.put("/api/v1/onboarding", json=payload_re)
        assert res2.status_code == status.HTTP_200_OK
        data = res2.json()
        assert data["fitness_goal"]["activity_level"] == "very_active"
        assert data["fitness_goal"]["targets_status"] == "user_set"
        assert data["fitness_goal"]["daily_calorie_target_kcal"] == 2150
        assert data["fitness_goal"]["daily_protein_target_grams"] == 150


@pytest.mark.asyncio
async def test_onboarding_transaction_rollback_on_failure(session_factory) -> None:
    """Verify any validation or DB failure aborts the entire transaction and rolls back cleanly."""
    test_user_id = "44444444-5555-6666-7777-888888888888"
    user = AuthenticatedUser(user_id=test_user_id, email="rollback@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    # Invalid biological_sex will fail domain validation
    invalid_payload = {
        "display_name": "Rollback Test",
        "birth_year": 1995,
        "height_cm": 170.0,
        "biological_sex": "alien",  # Invalid!
        "energy_estimation_method": "weight_based",
        "current_weight_kg": 65.0,
        "primary_goal": "maintain_weight",
        "activity_level": "sedentary",
        "confirmed_personalization_notice": True,
        "preferred_language": "en",
        "preferred_theme_palette": "amber_warm",
        "preferred_theme_mode": "light",
    }

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.put("/api/v1/onboarding", json=invalid_payload)
        assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # Verify zero database entities were created (clean rollback)
        uid = uuid.UUID(test_user_id)
        async with session_factory() as session:
            assert await session.scalar(select(UserProfile).where(UserProfile.id == uid)) is None
            assert await session.scalar(select(BodyMeasurement).where(BodyMeasurement.user_id == uid)) is None
            assert await session.scalar(select(FitnessGoal).where(FitnessGoal.user_id == uid)) is None


@pytest.mark.asyncio
async def test_onboarding_completes_existing_incomplete_profile_without_duplicate(session_factory) -> None:
    """Verify completing onboarding for a user with pre-existing incomplete profile row does not duplicate it."""
    test_user_id = "55555555-6666-7777-8888-999999999999"
    user = AuthenticatedUser(user_id=test_user_id, email="existing_skeleton@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    uid = uuid.UUID(test_user_id)
    # Pre-populate incomplete skeleton profile (Scenario B)
    async with session_factory() as session:
        skeleton = UserProfile(
            id=uid,
            email="existing_skeleton@calori.app",
            display_name=None,
            birth_year=None,
            onboarding_completed_at=None,
        )
        session.add(skeleton)
        await session.commit()

    payload = {
        "display_name": "Completed Profile",
        "birth_year": 2000,
        "height_cm": 182.0,
        "biological_sex": "male",
        "energy_estimation_method": "weight_based",
        "current_weight_kg": 75.0,
        "primary_goal": "build_muscle",
        "activity_level": "moderately_active",
        "confirmed_personalization_notice": True,
        "preferred_language": "tr",
        "preferred_theme_palette": "amber_warm",
        "preferred_theme_mode": "light",
    }

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Check GET /onboarding initially returns is_completed = False, has_profile = False (since name/birth_year are None)
        status_res = await client.get("/api/v1/onboarding")
        assert status_res.status_code == status.HTTP_200_OK
        assert status_res.json()["is_completed"] is False

        # Submit onboarding
        submit_res = await client.put("/api/v1/onboarding", json=payload)
        assert submit_res.status_code == status.HTTP_200_OK
        data = submit_res.json()
        assert data["display_name"] == "Completed Profile"
        assert data["onboarding_completed_at"] is not None

        # Verify DB has strictly 1 UserProfile row
        async with session_factory() as session:
            profiles = (await session.scalars(select(UserProfile).where(UserProfile.id == uid))).all()
            assert len(profiles) == 1
            assert profiles[0].display_name == "Completed Profile"
            assert profiles[0].birth_year == 2000
            assert profiles[0].onboarding_completed_at is not None


# ==============================================================================
# Phase 2.6 / Task 06.2.1 — Stage S4 Automated Tests (B-01 through B-18)
# ==============================================================================


def _base_onboarding_payload(**overrides: Any) -> dict[str, Any]:
    base: dict[str, Any] = {
        "display_name": "Stage S4 Tester",
        "birth_year": 1994,
        "height_cm": 178.0,
        "biological_sex": "male",
        "energy_estimation_method": "weight_based",
        "current_weight_kg": 80.0,
        "waist_cm": 84.0,
        "primary_goal": "lose_weight",
        "weight_loss_strategy": "standard",
        "preferred_pace": "steady",
        "target_weight_kg": 74.0,
        "activity_level": "moderately_active",
        "activity_profile": {
            "lifestyle_activity_level": "lightly_active",
            "sports_experience_level": "intermediate",
            "resistance_days_per_week": 3,
            "resistance_minutes_per_session": 60,
            "cardio_sessions_per_week": 2,
            "cardio_minutes_per_session": 30,
            "walking_days_per_week": 5,
            "walking_minutes_per_walking_day": 40,
            "other_sports": [
                {
                    "sport_code": "swimming",
                    "custom_label": None,
                    "sessions_per_week": 2,
                    "minutes_per_session": 45,
                },
                {
                    "sport_code": "other",
                    "custom_label": "CrossFit",
                    "sessions_per_week": 1,
                    "minutes_per_session": 60,
                },
            ],
        },
        "confirmed_personalization_notice": True,
        "preferred_language": "tr",
        "preferred_theme_palette": "amber_warm",
        "preferred_theme_mode": "light",
    }
    base.update(overrides)
    return base


@pytest.mark.asyncio
async def test_b01_b09_deterministic_baseline_uuidv5_and_preserved_completed_at(session_factory) -> None:
    """B-01 & B-09: Submit twice -> 1 baseline with deterministic UUIDv5, stable initial_measurement_id, and preserved first onboarding_completed_at."""
    from app.services.onboarding_service import get_deterministic_baseline_measurement_id

    uid_str = "b0100000-0000-0000-0000-000000000001"
    uid = uuid.UUID(uid_str)
    expected_baseline_id = get_deterministic_baseline_measurement_id(uid)

    user = AuthenticatedUser(user_id=uid_str, email="b01@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res1 = await client.put("/api/v1/onboarding", json=_base_onboarding_payload())
        assert res1.status_code == status.HTTP_200_OK
        d1 = res1.json()
        assert d1["initial_measurement_id"] == str(expected_baseline_id)
        assert d1["latest_measurement"]["id"] == str(expected_baseline_id)
        assert d1["latest_measurement"]["origin"] == "onboarding"
        first_completed_at = d1["onboarding_completed_at"]
        assert first_completed_at is not None

        # Second submission with updated weight
        res2 = await client.put(
            "/api/v1/onboarding",
            json=_base_onboarding_payload(current_weight_kg=79.2),
        )
        assert res2.status_code == status.HTTP_200_OK
        d2 = res2.json()
        assert d2["initial_measurement_id"] == str(expected_baseline_id)
        assert d2["onboarding_completed_at"] == first_completed_at
        assert float(d2["latest_measurement"]["weight_kg"]) == 79.2

        async with session_factory() as session:
            bms = (await session.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == uid))).all()
            assert len(bms) == 1
            assert bms[0].id == expected_baseline_id
            assert bms[0].origin == "onboarding"


@pytest.mark.asyncio
async def test_b02_resubmission_never_overwrites_later_manual_measurement(session_factory) -> None:
    """B-02: Onboarding at T0, manual measurement at T1, onboarding resubmission at T2 -> manual measurement at T1 is byte-identical."""
    from datetime import timedelta

    uid_str = "b0200000-0000-0000-0000-000000000002"
    uid = uuid.UUID(uid_str)
    user = AuthenticatedUser(user_id=uid_str, email="b02@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # T0: Initial onboarding (weight 80.0)
        res1 = await client.put("/api/v1/onboarding", json=_base_onboarding_payload(current_weight_kg=80.0))
        assert res1.status_code == status.HTTP_200_OK
        baseline_id = res1.json()["initial_measurement_id"]

        # T1: Later manual progress measurement (weight 75.5, waist 79.0)
        t1_dt = utc_now() + timedelta(days=7)
        res_manual = await client.post(
            "/api/v1/profile/measurements",
            json={
                "measured_at": t1_dt.isoformat(),
                "height_cm": 178.0,
                "weight_kg": 75.5,
                "waist_cm": 79.0,
                "neck_cm": 38.5,
            },
        )
        assert res_manual.status_code == status.HTTP_201_CREATED
        manual_before = res_manual.json()
        manual_id = uuid.UUID(manual_before["id"])
        assert manual_before["origin"] == "manual"

        # T2: User resubmits onboarding correcting starting weight to 81.0
        res2 = await client.put(
            "/api/v1/onboarding",
            json=_base_onboarding_payload(current_weight_kg=81.0, waist_cm=85.0),
        )
        assert res2.status_code == status.HTTP_200_OK

        # Verify manual row is 100% untouched while baseline row was updated in-place
        async with session_factory() as session:
            manual_row = await session.get(BodyMeasurement, manual_id)
            assert manual_row is not None
            assert manual_row.origin == "manual"
            assert float(manual_row.weight_kg) == 75.5
            assert float(manual_row.waist_cm) == 79.0
            assert float(manual_row.neck_cm) == 38.5

            baseline_row = await session.get(BodyMeasurement, uuid.UUID(baseline_id))
            assert baseline_row is not None
            assert baseline_row.origin == "onboarding"
            assert float(baseline_row.weight_kg) == 81.0
            assert float(baseline_row.waist_cm) == 85.0


@pytest.mark.asyncio
async def test_b03_same_day_manual_measurement_before_first_onboarding_preserved(session_factory) -> None:
    """B-03 (F1 regression): Same-day manual measurement recorded BEFORE first onboarding is never hijacked."""
    uid_str = "b0300000-0000-0000-0000-000000000003"
    uid = uuid.UUID(uid_str)
    user = AuthenticatedUser(user_id=uid_str, email="b03@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. User records a manual measurement BEFORE completing onboarding
        res_manual = await client.post(
            "/api/v1/profile/measurements",
            json={
                "height_cm": 178.0,
                "weight_kg": 77.3,
                "waist_cm": 81.0,
            },
        )
        assert res_manual.status_code == status.HTTP_201_CREATED
        manual_id = res_manual.json()["id"]

        # 2. User submits onboarding on the same day with weight 80.0
        res_onb = await client.put("/api/v1/onboarding", json=_base_onboarding_payload(current_weight_kg=80.0))
        assert res_onb.status_code == status.HTTP_200_OK
        baseline_id = res_onb.json()["initial_measurement_id"]
        assert baseline_id != manual_id

        # 3. Verify 2 rows exist: manual row is untouched, baseline row has onboarding values
        async with session_factory() as session:
            manual_row = await session.get(BodyMeasurement, uuid.UUID(manual_id))
            assert manual_row is not None
            assert manual_row.origin == "manual"
            assert float(manual_row.weight_kg) == 77.3
            assert float(manual_row.waist_cm) == 81.0

            baseline_row = await session.get(BodyMeasurement, uuid.UUID(baseline_id))
            assert baseline_row is not None
            assert baseline_row.origin == "onboarding"
            assert float(baseline_row.weight_kg) == 80.0


@pytest.mark.asyncio
async def test_b04_tier3_legacy_exact_fingerprint_links_and_sets_origin_onboarding(session_factory) -> None:
    """B-04 (A13): Tier 3 links single exact legacy baseline candidate, updates it in-place, and sets origin='onboarding'."""
    uid_str = "b0400000-0000-0000-0000-000000000004"
    uid = uuid.UUID(uid_str)
    legacy_bm_id = uuid.uuid4()
    t0 = datetime(2026, 11, 1, 10, 0, 0, tzinfo=timezone.utc)

    # Seed pre-0003 completed legacy user with random UUIDv4 BodyMeasurement and matching WeightMeasurement(source='onboarding')
    async with session_factory() as session:
        profile = UserProfile(
            id=uid,
            email="b04@calori.app",
            display_name="Legacy Exact",
            birth_year=1990,
            biological_sex="male",
            onboarding_completed_at=t0,
            initial_measurement_id=None,
        )
        legacy_bm = BodyMeasurement(
            id=legacy_bm_id,
            user_id=uid,
            measured_at=t0,
            origin="manual",  # Backfilled default from 0003
            height_cm=Decimal("180.00"),
            weight_kg=Decimal("82.00"),
        )
        legacy_wm = WeightMeasurement(
            user_id=uid,
            log_date=t0.date(),
            measured_at=t0,
            weight_kg=Decimal("82.00"),
            source="onboarding",
        )
        session.add_all([profile, legacy_bm, legacy_wm])
        await session.commit()

    user = AuthenticatedUser(user_id=uid_str, email="b04@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.put("/api/v1/onboarding", json=_base_onboarding_payload(current_weight_kg=81.5))
        assert res.status_code == status.HTTP_200_OK
        data = res.json()
        assert data["initial_measurement_id"] == str(legacy_bm_id)

        async with session_factory() as session:
            bms = (await session.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == uid))).all()
            assert len(bms) == 1
            assert bms[0].id == legacy_bm_id
            assert bms[0].origin == "onboarding"
            assert float(bms[0].weight_kg) == 81.5


@pytest.mark.asyncio
async def test_b05_b06_tier3_ambiguous_legacy_creates_deterministic_baseline_without_modifying_existing(session_factory) -> None:
    """B-05 & B-06 (D3 Option A): Ambiguous legacy candidates remain untouched; 1 deterministic UUIDv5 baseline is created across 5 retries."""
    from app.services.onboarding_service import get_deterministic_baseline_measurement_id

    uid_str = "b0500000-0000-0000-0000-000000000005"
    uid = uuid.UUID(uid_str)
    cand1_id = uuid.uuid4()
    cand2_id = uuid.uuid4()
    t0 = datetime(2026, 11, 1, 10, 0, 0, tzinfo=timezone.utc)

    async with session_factory() as session:
        profile = UserProfile(
            id=uid,
            email="b05@calori.app",
            display_name="Legacy Ambiguous",
            birth_year=1990,
            biological_sex="male",
            onboarding_completed_at=t0,
            initial_measurement_id=None,
        )
        # Two identical candidates matching t0 -> ambiguous (len != 1)
        bm1 = BodyMeasurement(
            id=cand1_id,
            user_id=uid,
            measured_at=t0,
            origin="manual",
            height_cm=Decimal("180.00"),
            weight_kg=Decimal("82.00"),
        )
        bm2 = BodyMeasurement(
            id=cand2_id,
            user_id=uid,
            measured_at=t0,
            origin="manual",
            height_cm=Decimal("180.00"),
            weight_kg=Decimal("82.00"),
        )
        wm = WeightMeasurement(
            user_id=uid,
            log_date=t0.date(),
            measured_at=t0,
            weight_kg=Decimal("82.00"),
            source="onboarding",
        )
        session.add_all([profile, bm1, bm2, wm])
        await session.commit()

    user = AuthenticatedUser(user_id=uid_str, email="b05@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)
    expected_det_id = get_deterministic_baseline_measurement_id(uid)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        for i in range(5):
            res = await client.put(
                "/api/v1/onboarding",
                json=_base_onboarding_payload(current_weight_kg=78.0 + i * 0.1),
            )
            assert res.status_code == status.HTTP_200_OK
            assert res.json()["initial_measurement_id"] == str(expected_det_id)

        async with session_factory() as session:
            bms = (await session.scalars(select(BodyMeasurement).where(BodyMeasurement.user_id == uid))).all()
            # 2 untouched legacy candidates + 1 deterministic baseline = 3 total
            assert len(bms) == 3
            c1 = await session.get(BodyMeasurement, cand1_id)
            c2 = await session.get(BodyMeasurement, cand2_id)
            det = await session.get(BodyMeasurement, expected_det_id)
            assert c1 is not None and c1.origin == "manual" and float(c1.weight_kg) == 82.0
            assert c2 is not None and c2.origin == "manual" and float(c2.weight_kg) == 82.0
            assert det is not None and det.origin == "onboarding"


@pytest.mark.asyncio
async def test_b07_b08_baseline_deletion_blocked_with_409_while_non_baseline_deletes_204(session_factory) -> None:
    """B-07 & B-08 (D6/A1): Deleting referenced baseline returns HTTP 409 baseline_measurement_referenced; deleting non-baseline returns 204."""
    uid_str = "b0700000-0000-0000-0000-000000000007"
    user = AuthenticatedUser(user_id=uid_str, email="b07@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res_onb = await client.put("/api/v1/onboarding", json=_base_onboarding_payload())
        assert res_onb.status_code == status.HTTP_200_OK
        baseline_id = res_onb.json()["initial_measurement_id"]

        # Create a second manual measurement
        res_m = await client.post(
            "/api/v1/profile/measurements",
            json={"height_cm": 178.0, "weight_kg": 77.0},
        )
        assert res_m.status_code == status.HTTP_201_CREATED
        manual_id = res_m.json()["id"]

        # B-07: Attempt to delete baseline -> 409 Conflict with code baseline_measurement_referenced
        res_del_base = await client.delete(f"/api/v1/profile/measurements/{baseline_id}")
        assert res_del_base.status_code == status.HTTP_409_CONFLICT
        detail = res_del_base.json()["detail"]
        assert detail["code"] == "baseline_measurement_referenced"

        # B-08: Delete non-baseline manual measurement -> 204 No Content
        res_del_manual = await client.delete(f"/api/v1/profile/measurements/{manual_id}")
        assert res_del_manual.status_code == status.HTTP_204_NO_CONTENT

        # Baseline still exists
        res_list = await client.get("/api/v1/profile/measurements")
        assert len(res_list.json()) == 1
        assert res_list.json()[0]["id"] == baseline_id


@pytest.mark.asyncio
async def test_b10_b11_b12_resubmission_preserves_targets_settings_and_manual_weight(session_factory) -> None:
    """B-10, B-11, B-12: Resubmission preserves accepted targets, custom UserSettings fields, and manual/smart_scale WeightMeasurement rows."""
    uid_str = "b1000000-0000-0000-0000-000000000010"
    uid = uuid.UUID(uid_str)
    user = AuthenticatedUser(user_id=uid_str, email="b10@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Initial onboarding
        res1 = await client.put("/api/v1/onboarding", json=_base_onboarding_payload())
        assert res1.status_code == status.HTTP_200_OK

        # 2. Customize UserSettings (B-11)
        res_set = await client.patch(
            "/api/v1/settings",
            json={
                "kibo_prompt_style": "analytical",
                "ai_provider_mode": "openai",
                "workout_default_rest_seconds": 150,
                "hydration_reminders_enabled": True,
            },
        )
        assert res_set.status_code == status.HTTP_200_OK

        # 3. Confirm user_set targets (B-10)
        res_targets = await client.patch(
            "/api/v1/profile/goals",
            json={
                "daily_calorie_target_kcal": 2150,
                "daily_protein_target_grams": 165,
                "daily_carbs_target_grams": 210,
                "daily_fat_target_grams": 70,
                "daily_water_target_ml": 3000,
            },
        )
        assert res_targets.status_code == status.HTTP_200_OK

        # 4. Replace today's WeightMeasurement with a smart_scale entry (B-12)
        async with session_factory() as session:
            wm = await session.scalar(select(WeightMeasurement).where(WeightMeasurement.user_id == uid))
            assert wm is not None
            wm.source = "smart_scale"
            wm.weight_kg = Decimal("76.25")
            wm.notes = "Withings smart scale"
            await session.commit()

        # 5. Re-submit onboarding with different weight and theme
        res2 = await client.put(
            "/api/v1/onboarding",
            json=_base_onboarding_payload(
                current_weight_kg=79.0,
                preferred_theme_palette="teal_turquoise",
            ),
        )
        assert res2.status_code == status.HTTP_200_OK
        goal_after = res2.json()["fitness_goal"]
        assert goal_after["targets_status"] == "user_set"
        assert goal_after["daily_calorie_target_kcal"] == 2150
        assert goal_after["daily_protein_target_grams"] == 165

        # Verify UserSettings non-onboarding fields are untouched (B-11)
        res_set_after = await client.get("/api/v1/settings")
        s_after = res_set_after.json()
        assert s_after["theme_palette"] == "amber_warm"
        assert s_after["kibo_prompt_style"] == "analytical"
        assert s_after["ai_provider_mode"] == "openai"
        assert s_after["workout_default_rest_seconds"] == 150
        assert s_after["hydration_reminders_enabled"] is True

        # Verify smart_scale WeightMeasurement was NOT overwritten
        async with session_factory() as session:
            wm_after = await session.scalar(select(WeightMeasurement).where(WeightMeasurement.user_id == uid))
            assert wm_after is not None
            assert wm_after.source == "smart_scale"
            assert float(wm_after.weight_kg) == 76.25
            assert wm_after.notes == "Withings smart scale"


@pytest.mark.asyncio
async def test_b13_weight_loss_strategy_persistence_and_normalization(session_factory) -> None:
    """B-13: muscle_preservation persists for lose_weight and normalizes to standard when switching to non-lose_weight."""
    uid_str = "b1300000-0000-0000-0000-000000000013"
    user = AuthenticatedUser(user_id=uid_str, email="b13@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Submit with lose_weight + muscle_preservation -> persists muscle_preservation
        res1 = await client.put(
            "/api/v1/onboarding",
            json=_base_onboarding_payload(
                primary_goal="lose_weight",
                weight_loss_strategy="muscle_preservation",
            ),
        )
        assert res1.status_code == status.HTTP_200_OK
        assert res1.json()["fitness_goal"]["weight_loss_strategy"] == "muscle_preservation"

        # 2. Submit with gain_weight + muscle_preservation -> normalized to standard
        res2 = await client.put(
            "/api/v1/onboarding",
            json=_base_onboarding_payload(
                primary_goal="gain_weight",
                weight_loss_strategy="muscle_preservation",
                target_weight_kg=85.0,
            ),
        )
        assert res2.status_code == status.HTTP_200_OK
        assert res2.json()["fitness_goal"]["primary_goal"] == "gain_weight"
        assert res2.json()["fitness_goal"]["weight_loss_strategy"] == "standard"

        # 3. PATCH /api/v1/profile/goals switching back to lose_weight + muscle_preservation, then to maintain_weight
        res3 = await client.patch(
            "/api/v1/profile/goals",
            json={"primary_goal": "lose_weight", "weight_loss_strategy": "muscle_preservation"},
        )
        assert res3.status_code == status.HTTP_200_OK
        assert res3.json()["weight_loss_strategy"] == "muscle_preservation"

        res4 = await client.patch(
            "/api/v1/profile/goals",
            json={"primary_goal": "maintain_weight"},
        )
        assert res4.status_code == status.HTTP_200_OK
        assert res4.json()["weight_loss_strategy"] == "standard"


@pytest.mark.asyncio
async def test_b14_b15_activity_profile_ranges_a7_a8_a9_validation(session_factory) -> None:
    """B-14 & B-15: Validate all D5/A6 boundaries, A8 zero-frequency rule, A7 max 10 sports, and A9 custom_label uniqueness."""
    uid_str = "b1400000-0000-0000-0000-000000000014"
    user = AuthenticatedUser(user_id=uid_str, email="b14@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Valid zero-activity profile (all counts = 0, all durations = None, other_sports = [])
        zero_ap = {
            "lifestyle_activity_level": "mostly_sitting",
            "sports_experience_level": "beginner",
            "resistance_days_per_week": 0,
            "resistance_minutes_per_session": None,
            "cardio_sessions_per_week": 0,
            "cardio_minutes_per_session": None,
            "walking_days_per_week": 0,
            "walking_minutes_per_walking_day": None,
            "other_sports": [],
        }
        res_zero = await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=zero_ap))
        assert res_zero.status_code == status.HTTP_200_OK
        assert res_zero.json()["activity_profile"]["resistance_days_per_week"] == 0

        # 2. Valid max boundary profile (resistance 7d/240m, cardio 14s/240m, walking 7d/240m, sport 14s/240m)
        max_ap = {
            "lifestyle_activity_level": "physically_demanding",
            "sports_experience_level": "advanced",
            "resistance_days_per_week": 7,
            "resistance_minutes_per_session": 240,
            "cardio_sessions_per_week": 14,
            "cardio_minutes_per_session": 240,
            "walking_days_per_week": 7,
            "walking_minutes_per_walking_day": 240,
            "other_sports": [
                {"sport_code": "running", "sessions_per_week": 14, "minutes_per_session": 240},
            ],
        }
        res_max = await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=max_ap))
        assert res_max.status_code == status.HTTP_200_OK

        # 3. A8: count == 0 with non-null duration -> 422
        bad_a8 = {**zero_ap, "resistance_days_per_week": 0, "resistance_minutes_per_session": 30}
        assert (await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=bad_a8))).status_code == 422

        # 4. D5 out-of-range checks -> 422
        for invalid_override in (
            {"resistance_days_per_week": 8, "resistance_minutes_per_session": 60},
            {"resistance_days_per_week": 3, "resistance_minutes_per_session": 14},  # min is 15
            {"resistance_days_per_week": 3, "resistance_minutes_per_session": 241},
            {"cardio_sessions_per_week": 15, "cardio_minutes_per_session": 30},
            {"cardio_sessions_per_week": 2, "cardio_minutes_per_session": 4},  # min is 5
            {"walking_days_per_week": 8, "walking_minutes_per_walking_day": 30},
            {"walking_days_per_week": 3, "walking_minutes_per_walking_day": 4},
        ):
            bad_ap = {**zero_ap, **invalid_override}
            res_bad = await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=bad_ap))
            assert res_bad.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # 5. B-15: Duplicate catalog sport_code -> 422
        dup_sport_ap = {
            **zero_ap,
            "other_sports": [
                {"sport_code": "tennis", "sessions_per_week": 2, "minutes_per_session": 60},
                {"sport_code": "tennis", "sessions_per_week": 1, "minutes_per_session": 45},
            ],
        }
        assert (await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=dup_sport_ap))).status_code == 422

        # 6. B-15 / A9: Case-insensitive duplicate custom_label (with whitespace trimming) -> 422
        dup_custom_ap = {
            **zero_ap,
            "other_sports": [
                {"sport_code": "other", "custom_label": "  CrossFit ", "sessions_per_week": 2, "minutes_per_session": 60},
                {"sport_code": "other", "custom_label": "crossfit", "sessions_per_week": 1, "minutes_per_session": 45},
            ],
        }
        assert (await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=dup_custom_ap))).status_code == 422

        # 7. A7: > 10 other_sports rejected with 422
        eleven_sports_ap = {
            **zero_ap,
            "other_sports": [
                {
                    "sport_code": "other",
                    "custom_label": f"Custom Sport {idx}",
                    "sessions_per_week": 1,
                    "minutes_per_session": 30,
                }
                for idx in range(11)
            ],
        }
        assert (await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=eleven_sports_ap))).status_code == 422


@pytest.mark.asyncio
async def test_b16_other_sports_synchronization_updates_keeps_and_deletes_removed(session_factory) -> None:
    """B-16: Resubmitting other_sports updates kept rows in-place (preserving id), inserts new rows, and deletes removed rows."""
    uid_str = "b1600000-0000-0000-0000-000000000016"
    user = AuthenticatedUser(user_id=uid_str, email="b16@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res1 = await client.put("/api/v1/onboarding", json=_base_onboarding_payload())
        assert res1.status_code == status.HTTP_200_OK
        sports1 = {
            (s["sport_code"], s["custom_label"]): s["id"]
            for s in res1.json()["activity_profile"]["other_sports"]
        }
        swimming_id = sports1[("swimming", None)]
        assert ("other", "CrossFit") in sports1

        # Resubmit keeping swimming (updated minutes), removing CrossFit, adding basketball
        ap2 = {
            **_base_onboarding_payload()["activity_profile"],
            "other_sports": [
                {"sport_code": "swimming", "custom_label": None, "sessions_per_week": 3, "minutes_per_session": 50},
                {"sport_code": "basketball", "custom_label": None, "sessions_per_week": 1, "minutes_per_session": 90},
            ],
        }
        res2 = await client.put("/api/v1/onboarding", json=_base_onboarding_payload(activity_profile=ap2))
        assert res2.status_code == status.HTTP_200_OK
        sports2 = {
            (s["sport_code"], s["custom_label"]): s
            for s in res2.json()["activity_profile"]["other_sports"]
        }
        assert len(sports2) == 2
        assert sports2[("swimming", None)]["id"] == swimming_id
        assert sports2[("swimming", None)]["sessions_per_week"] == 3
        assert sports2[("swimming", None)]["minutes_per_session"] == 50
        assert ("basketball", None) in sports2
        assert ("other", "CrossFit") not in sports2


@pytest.mark.asyncio
async def test_b17_b18_measurement_origin_spoofing_rejected_and_cross_user_isolation(session_factory) -> None:
    """B-17 & B-18 (A19): POST /api/v1/profile/measurements rejects origin spoofing (422) and enforces cross-user isolation on activity_profile."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="b17_a@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="b17_b@calori.app")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    async with AsyncClient(transport=ASGITransport(app=app_a), base_url="http://test") as client_a:
        # B-17: Attempting to pass origin='onboarding' in POST /measurements -> 422 (extra="forbid")
        res_spoof = await client_a.post(
            "/api/v1/profile/measurements",
            json={"height_cm": 180.0, "weight_kg": 75.0, "origin": "onboarding"},
        )
        assert res_spoof.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # User A submits onboarding with activity_profile
        res_a = await client_a.put("/api/v1/onboarding", json=_base_onboarding_payload(display_name="User A"))
        assert res_a.status_code == status.HTTP_200_OK
        assert res_a.json()["activity_profile"] is not None

    # B-18: User B cannot see User A's onboarding status or profile/activity_profile
    async with AsyncClient(transport=ASGITransport(app=app_b), base_url="http://test") as client_b:
        res_b_onb = await client_b.get("/api/v1/onboarding")
        assert res_b_onb.status_code == status.HTTP_200_OK
        assert res_b_onb.json()["is_completed"] is False
        assert res_b_onb.json()["has_activity_profile"] is False

        res_b_prof = await client_b.get("/api/v1/profile")
        assert res_b_prof.status_code == status.HTTP_404_NOT_FOUND


@pytest.mark.asyncio
async def test_step4_simplification_omitted_activity_level_and_mandatory_activity_profile(session_factory) -> None:
    """Phase 2.6: Verify onboarding without subjective activity_level, requiring activity_profile, and 422 if both missing."""
    uid_str = "c4000000-0000-0000-0000-000000000001"
    user = AuthenticatedUser(user_id=uid_str, email="step4_simp@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Payload without activity_level AND without activity_profile -> 422 Unprocessable Entity
        payload_missing_both = _base_onboarding_payload()
        payload_missing_both.pop("activity_level", None)
        payload_missing_both["activity_profile"] = None
        res_missing_both = await client.put("/api/v1/onboarding", json=payload_missing_both)
        assert res_missing_both.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY

        # 2. Payload without activity_level BUT WITH activity_profile -> 200 OK
        payload_new_client = _base_onboarding_payload()
        payload_new_client.pop("activity_level", None)
        assert "activity_level" not in payload_new_client
        res_new_client = await client.put("/api/v1/onboarding", json=payload_new_client)
        assert res_new_client.status_code == status.HTTP_200_OK
        data = res_new_client.json()
        assert data["fitness_goal"]["activity_level"] is None
        assert data["activity_profile"] is not None
        assert data["activity_profile"]["lifestyle_activity_level"] == "lightly_active"

        # 3. Energy estimate check with activity_level = None -> does NOT crash, returns activity_tdee_kcal = None
        res_energy = await client.get("/api/v1/analytics/energy")
        assert res_energy.status_code == status.HTTP_200_OK
        energy_data = res_energy.json()
        assert energy_data["bmr_kcal"] is not None, f"Energy data was: {energy_data}"
        assert energy_data["activity_tdee_kcal"] is None
        assert energy_data["confidence_level"] == "insufficient_data"

        # 4. Old client sending activity_level -> updates goal.activity_level
        payload_old_client = _base_onboarding_payload(activity_level="very_active")
        res_old_client = await client.put("/api/v1/onboarding", json=payload_old_client)
        assert res_old_client.status_code == status.HTTP_200_OK
        assert res_old_client.json()["fitness_goal"]["activity_level"] == "very_active"

        # 5. Subsequent submission omitting activity_level preserves existing activity_level
        res_preserve = await client.put("/api/v1/onboarding", json=payload_new_client)
        assert res_preserve.status_code == status.HTTP_200_OK
        assert res_preserve.json()["fitness_goal"]["activity_level"] == "very_active"


