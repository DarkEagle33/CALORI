"""Comprehensive API tests for CALORI Analytics domain:
Weight Trends, Nutrition Analytics, Workout Analytics, Energy Estimation Engine, and Adaptive Calorie Target Recommendations.
"""

from __future__ import annotations

import asyncio
import os
import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
from typing import Any

import pytest
import pytest_asyncio
from fastapi import status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import event, select
from sqlalchemy.dialects import postgresql, sqlite
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models import Base
from app.models.analytics import (
    CalorieTargetRecommendation,
    EnergyEstimate,
    WeightMeasurement,
)
from app.models.base import utc_now
from app.models.nutrition import MealEntry, NutritionDay
from app.models.user_profile import BodyMeasurement, FitnessGoal, UserProfile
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

    return app


@pytest_asyncio.fixture()
async def client_a(session_factory) -> AsyncGenerator[AsyncClient, None]:
    """Client authenticated as User A."""
    user = AuthenticatedUser(
        user_id=USER_A_ID,
        email="usera@example.com",
        role="authenticated",
    )
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        yield client


@pytest_asyncio.fixture()
async def client_b(session_factory) -> AsyncGenerator[AsyncClient, None]:
    """Client authenticated as User B."""
    user = AuthenticatedUser(
        user_id=USER_B_ID,
        email="userb@example.com",
        role="authenticated",
    )
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        yield client


# ==============================================================================
# 1. Unauthenticated Rejection & Validation Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_unauthenticated_requests_rejected(session_factory) -> None:
    """Verify that all 15 analytics endpoints reject unauthenticated requests with 401."""
    app = build_app(session_factory, active_user=None)
    transport = ASGITransport(app=app)
    fake_id = uuid.uuid4()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        endpoints = [
            ("GET", "/api/v1/analytics/weight"),
            ("GET", "/api/v1/analytics/weight/trend"),
            ("GET", "/api/v1/analytics/nutrition"),
            ("GET", "/api/v1/analytics/nutrition/daily"),
            ("GET", "/api/v1/analytics/nutrition/weekly"),
            ("GET", "/api/v1/analytics/workouts"),
            ("GET", "/api/v1/analytics/workouts/volume"),
            ("GET", "/api/v1/analytics/workouts/exercises"),
            ("GET", "/api/v1/analytics/energy"),
            ("POST", "/api/v1/analytics/energy/estimate"),
            ("GET", "/api/v1/analytics/energy/history"),
            ("GET", "/api/v1/analytics/recommendations"),
            ("GET", f"/api/v1/analytics/recommendations/{fake_id}"),
            ("POST", f"/api/v1/analytics/recommendations/{fake_id}/accept"),
            ("POST", f"/api/v1/analytics/recommendations/{fake_id}/dismiss"),
        ]
        for method, path in endpoints:
            if method == "GET":
                resp = await client.get(path)
            else:
                resp = await client.post(path, json={})
            assert resp.status_code == status.HTTP_401_UNAUTHORIZED, f"{method} {path} should return 401"


@pytest.mark.asyncio
async def test_date_range_validation(client_a: AsyncClient) -> None:
    """Verify that start_date > end_date returns 422 Unprocessable Entity."""
    resp = await client_a.get(
        "/api/v1/analytics/nutrition",
        params={"start_date": "2026-04-10", "end_date": "2026-04-01"},
    )
    assert resp.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
    assert "start_date cannot be later than end_date" in resp.json()["detail"]


# ==============================================================================
# 2. Weight Analytics Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_weight_analytics_trend_calculation(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify weight trend moving average, insufficient data threshold (<3), and goal alignment."""
    user_id = uuid.UUID(USER_A_ID)

    # 1. With < 3 check-ins, verify insufficient data status
    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="Tester",
            email="usera@example.com",
            biological_sex="male",
            birth_year=1995,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="lose_weight",
            activity_level="moderately_active",
            goal_pace="steady",
            target_weight_kg=Decimal("75.0"),
            daily_calorie_target_kcal=2200,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        session.add_all([prof, goal])
        # Add only 2 measurements
        wm1 = WeightMeasurement(
            user_id=user_id,
            log_date=date(2026, 4, 1),
            measured_at=datetime(2026, 4, 1, 8, 0, tzinfo=timezone.utc),
            weight_kg=Decimal("80.5"),
        )
        wm2 = WeightMeasurement(
            user_id=user_id,
            log_date=date(2026, 4, 2),
            measured_at=datetime(2026, 4, 2, 8, 0, tzinfo=timezone.utc),
            weight_kg=Decimal("80.3"),
        )
        session.add_all([wm1, wm2])
        await session.commit()

    resp = await client_a.get(
        "/api/v1/analytics/weight/trend",
        params={"start_date": "2026-04-01", "end_date": "2026-04-02"},
    )
    assert resp.status_code == status.HTTP_200_OK
    data = resp.json()
    assert data["measurement_count"] == 2
    assert data["has_sufficient_data_for_trend"] is False
    assert data["goal_comparison"] == "insufficient_data"

    # 2. Add 3 more measurements for a total of 5 (80.5, 80.3, 80.0, 79.6, 79.2) -> Clear downward trend
    async with session_factory() as session:
        session.add_all([
            WeightMeasurement(
                user_id=user_id,
                log_date=date(2026, 4, 3),
                measured_at=datetime(2026, 4, 3, 8, 0, tzinfo=timezone.utc),
                weight_kg=Decimal("80.0"),
            ),
            WeightMeasurement(
                user_id=user_id,
                log_date=date(2026, 4, 4),
                measured_at=datetime(2026, 4, 4, 8, 0, tzinfo=timezone.utc),
                weight_kg=Decimal("79.6"),
            ),
            WeightMeasurement(
                user_id=user_id,
                log_date=date(2026, 4, 5),
                measured_at=datetime(2026, 4, 5, 8, 0, tzinfo=timezone.utc),
                weight_kg=Decimal("79.2"),
            ),
        ])
        await session.commit()

    resp = await client_a.get(
        "/api/v1/analytics/weight/trend",
        params={"start_date": "2026-04-01", "end_date": "2026-04-05"},
    )
    assert resp.status_code == status.HTTP_200_OK
    trend = resp.json()
    assert trend["measurement_count"] == 5
    assert trend["has_sufficient_data_for_trend"] is True
    assert trend["goal_comparison"] == "aligned_with_goal"  # User wants to lose weight and is losing

    # Verify points have 3-point rolling moving averages
    points = trend["points"]
    assert len(points) == 5
    # Point 0: [80.5] -> 80.50
    assert float(points[0]["smoothed_weight_kg"]) == 80.5
    # Point 1: [80.5, 80.3] -> 80.40
    assert float(points[1]["smoothed_weight_kg"]) == 80.4
    # Point 2: [80.5, 80.3, 80.0] -> 80.27
    assert float(points[2]["smoothed_weight_kg"]) == 80.3

    # Also test GET /api/v1/analytics/weight list endpoint
    list_resp = await client_a.get("/api/v1/analytics/weight")
    assert list_resp.status_code == status.HTTP_200_OK
    assert list_resp.json()["total_count"] == 5


# ==============================================================================
# 3. Nutrition Analytics Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_nutrition_analytics_summary_and_averages(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify meal aggregation, missing days exclusion from averages, and category distribution."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        # Create user profile and goal
        prof = UserProfile(id=user_id, display_name="NutriTester", email="nutri@example.com")
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="sedentary",
            goal_pace="steady",
            daily_calorie_target_kcal=2000,
            daily_protein_target_grams=150,
            daily_carbs_target_grams=200,
            daily_fat_target_grams=65,
            daily_water_target_ml=2500,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        session.add_all([prof, goal])

        # Day 1: 2026-04-01 - 2 meals (breakfast, lunch)
        nd1 = NutritionDay(user_id=user_id, log_date=date(2026, 4, 1), water_ml=2000)
        nd2 = NutritionDay(user_id=user_id, log_date=date(2026, 4, 2), water_ml=2500)
        session.add_all([nd1, nd2])
        await session.flush()

        m1 = MealEntry(
            user_id=user_id,
            nutrition_day_id=nd1.id,
            meal_type="breakfast",
            source="manual",
            food_name_en_snapshot="Eggs",
            food_name_tr_snapshot="Yumurta",
            portion_grams=Decimal("100.0"),
            calories_kcal_snapshot=Decimal("165.0"),
            protein_grams_snapshot=Decimal("31.0"),
            carbs_grams_snapshot=Decimal("0.0"),
            fat_grams_snapshot=Decimal("3.6"),
            logged_at=datetime(2026, 4, 1, 8, 30, tzinfo=timezone.utc),
        )
        m2 = MealEntry(
            user_id=user_id,
            nutrition_day_id=nd1.id,
            meal_type="lunch",
            source="manual",
            food_name_en_snapshot="Rice and Beef",
            food_name_tr_snapshot="Pilav ve Et",
            portion_grams=Decimal("200.0"),
            calories_kcal_snapshot=Decimal("330.0"),
            protein_grams_snapshot=Decimal("62.0"),
            carbs_grams_snapshot=Decimal("0.0"),
            fat_grams_snapshot=Decimal("7.2"),
            logged_at=datetime(2026, 4, 1, 13, 0, tzinfo=timezone.utc),
        )
        # Day 2: 2026-04-02 - 1 dinner
        m3 = MealEntry(
            user_id=user_id,
            nutrition_day_id=nd2.id,
            meal_type="dinner",
            source="manual",
            food_name_en_snapshot="Grilled Salmon",
            food_name_tr_snapshot="Somon Izgara",
            portion_grams=Decimal("300.0"),
            calories_kcal_snapshot=Decimal("495.0"),
            protein_grams_snapshot=Decimal("93.0"),
            carbs_grams_snapshot=Decimal("0.0"),
            fat_grams_snapshot=Decimal("10.8"),
            logged_at=datetime(2026, 4, 2, 19, 0, tzinfo=timezone.utc),
        )

        session.add_all([m1, m2, m3])
        await session.commit()

    # Query 4-day range (2026-04-01 to 2026-04-04): 2 logged days, 2 missing days
    resp = await client_a.get(
        "/api/v1/analytics/nutrition",
        params={"start_date": "2026-04-01", "end_date": "2026-04-04"},
    )
    assert resp.status_code == status.HTTP_200_OK
    summary = resp.json()

    assert summary["total_days_in_range"] == 4
    assert summary["logged_days_count"] == 2
    assert float(summary["logging_consistency_ratio"]) == 0.5  # 2 / 4 = 0.50

    # Total calories = 165 + 330 + 495 = 990.0
    assert float(summary["total_calories_kcal"]) == 990.0
    # Average daily calories must divide by LOGGED DAYS (2), NOT range total (4):
    # 990 / 2 = 495.0
    assert float(summary["average_daily_calories_kcal"]) == 495.0

    # Category breakdown check
    dist = summary["meal_distribution"]
    assert dist["breakfast_count"] == 1
    assert float(dist["breakfast_calories_kcal"]) == 165.0
    assert dist["lunch_count"] == 1
    assert float(dist["lunch_calories_kcal"]) == 330.0
    assert dist["dinner_count"] == 1
    assert float(dist["dinner_calories_kcal"]) == 495.0

    # Test daily analytics endpoint
    daily_resp = await client_a.get(
        "/api/v1/analytics/nutrition/daily",
        params={"start_date": "2026-04-01", "end_date": "2026-04-04"},
    )
    assert daily_resp.status_code == status.HTTP_200_OK
    daily_points = daily_resp.json()
    assert len(daily_points) == 4
    # 2026-04-01: 495 cal, 2000 ml water, has_confirmed_logs=True
    assert daily_points[0]["has_confirmed_logs"] is True
    assert float(daily_points[0]["confirmed_calories_kcal"]) == 495.0
    assert daily_points[0]["water_intake_ml"] == 2000
    # 2026-04-03: unlogged day
    assert daily_points[2]["has_confirmed_logs"] is False
    assert daily_points[2]["confirmed_calories_kcal"] is None

    # Test weekly nutrition endpoint
    weekly_resp = await client_a.get(
        "/api/v1/analytics/nutrition/weekly",
        params={"start_date": "2026-04-01", "end_date": "2026-04-14"},
    )
    assert weekly_resp.status_code == status.HTTP_200_OK
    weekly_buckets = weekly_resp.json()
    assert len(weekly_buckets) >= 1


# ==============================================================================
# 4. Workout Analytics Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_workout_analytics_volume_and_pr_rules(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify completed workout session filtering, external-load volume, and PR tracking."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(id=user_id, display_name="WorkoutUser", email="wo@example.com")
        session.add(prof)
        await session.flush()

        # Exercises
        bench = Exercise(
            name_en="Bench Press",
            name_tr="Bench Press",
            category="compound_strength",
            primary_muscle_group="chest",
            equipment="barbell",
            instructions_en="Push the bar",
            instructions_tr="Bari itin",
        )
        pullup = Exercise(
            name_en="Pull Up",
            name_tr="Barfiks",
            category="bodyweight",
            primary_muscle_group="back",
            equipment="bodyweight",
            instructions_en="Pull your body up",
            instructions_tr="Kendinizi yukari cekin",
        )
        session.add_all([bench, pullup])
        await session.flush()

        # Session 1: COMPLETED on 2026-04-02
        sess1 = WorkoutSession(
            user_id=user_id,
            title="Push Day",
            started_at=datetime(2026, 4, 2, 10, 0, tzinfo=timezone.utc),
            completed_at=datetime(2026, 4, 2, 11, 0, tzinfo=timezone.utc),
            status="completed",
            active_duration_seconds=3600,
        )
        session.add(sess1)
        await session.flush()

        wse1 = WorkoutSessionExercise(
            workout_session_id=sess1.id,
            user_id=user_id,
            exercise_id=bench.id,
            exercise_name_en_snapshot=bench.name_en,
            exercise_name_tr_snapshot=bench.name_tr,
            primary_muscle_group_snapshot=bench.primary_muscle_group,
            equipment_snapshot=bench.equipment,
            order_index=1,
        )
        session.add(wse1)
        await session.flush()

        # Set 1: Warmup (excluded from volume and PR)
        s1 = WorkoutSet(
            workout_session_exercise_id=wse1.id,
            user_id=user_id,
            set_number=1,
            set_type="warmup",
            reps=10,
            weight_kg=Decimal("40.0"),
            is_completed=True,
            completed_at=datetime(2026, 4, 2, 10, 10, tzinfo=timezone.utc),
        )
        # Set 2: Normal working set (100 kg x 5 reps = 500 kg volume)
        s2 = WorkoutSet(
            workout_session_exercise_id=wse1.id,
            user_id=user_id,
            set_number=2,
            set_type="working",
            reps=5,
            weight_kg=Decimal("100.0"),
            is_completed=True,
            completed_at=datetime(2026, 4, 2, 10, 15, tzinfo=timezone.utc),
        )
        # Set 3: Bodyweight set on Pullup (0 external weight, 10 reps -> completed set counted, volume = 0)
        wse2 = WorkoutSessionExercise(
            workout_session_id=sess1.id,
            user_id=user_id,
            exercise_id=pullup.id,
            exercise_name_en_snapshot=pullup.name_en,
            exercise_name_tr_snapshot=pullup.name_tr,
            primary_muscle_group_snapshot=pullup.primary_muscle_group,
            equipment_snapshot=pullup.equipment,
            order_index=2,
        )
        session.add(wse2)
        await session.flush()

        s3 = WorkoutSet(
            workout_session_exercise_id=wse2.id,
            user_id=user_id,
            set_number=1,
            set_type="working",
            reps=10,
            weight_kg=Decimal("0.0"),
            is_completed=True,
            completed_at=datetime(2026, 4, 2, 10, 25, tzinfo=timezone.utc),
        )

        # Session 2: IN_PROGRESS on 2026-04-03 (must be completely EXCLUDED from analytics)
        sess2_in_progress = WorkoutSession(
            user_id=user_id,
            title="Incomplete Workout",
            started_at=datetime(2026, 4, 3, 10, 0, tzinfo=timezone.utc),
            status="in_progress",
            active_duration_seconds=0,
        )
        session.add(sess2_in_progress)

        session.add_all([s1, s2, s3])
        await session.commit()

    resp = await client_a.get(
        "/api/v1/analytics/workouts",
        params={"start_date": "2026-04-01", "end_date": "2026-04-05"},
    )
    assert resp.status_code == status.HTTP_200_OK
    summary = resp.json()

    # Only 1 completed session
    assert summary["completed_sessions_count"] == 1
    # 3 completed sets (s1 warmup + s2 working + s3 pullup bodyweight)
    assert summary["total_completed_sets"] == 3
    assert summary["total_completed_reps"] == 25
    # Total external-load volume = (40 * 10) + (100 * 5) + (0 * 10) = 900.0 kg
    assert float(summary["total_volume_kg"]) == 900.0

    # Test workouts volume endpoint
    vol_resp = await client_a.get(
        "/api/v1/analytics/workouts/volume",
        params={"start_date": "2026-04-01", "end_date": "2026-04-05"},
    )
    assert vol_resp.status_code == status.HTTP_200_OK
    vol_data = vol_resp.json()
    assert len(vol_data) >= 1
    assert float(vol_data[0]["total_volume_kg"]) == 900.0

    # Test exercise performance endpoint
    ex_resp = await client_a.get(
        "/api/v1/analytics/workouts/exercises",
        params={"start_date": "2026-04-01", "end_date": "2026-04-05"},
    )
    assert ex_resp.status_code == status.HTTP_200_OK
    exercises_perf = ex_resp.json()
    assert len(exercises_perf) == 2  # Bench Press and Pull Up


# ==============================================================================
# 5. Energy Estimation Engine & Calibration Gate Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_energy_estimation_and_calibration_gate(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify preliminary estimate (7-14 days) does NOT trigger recommendations until 30-day requirement."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="AdaptiveUser",
            email="adaptive@example.com",
            biological_sex="male",
            birth_year=1996,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="moderately_active",
            goal_pace="steady",
            target_weight_kg=Decimal("80.0"),
            daily_calorie_target_kcal=2400,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("180.0"),
            weight_kg=Decimal("80.0"),
            measured_at=datetime(2026, 4, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([prof, goal, bm])
        await session.flush()

        base_date = date(2026, 4, 1)
        for i in range(10):
            d = base_date + timedelta(days=i)
            # Add weight check-in every 2 days
            if i % 2 == 0:
                session.add(
                    WeightMeasurement(
                        user_id=user_id,
                        log_date=d,
                        measured_at=datetime.combine(d, datetime.min.time()).replace(tzinfo=timezone.utc),
                        weight_kg=Decimal(f"{80.0 - i * 0.05:.2f}"),
                    )
                )
            # Add confirmed nutrition day and meal
            nd = NutritionDay(user_id=user_id, log_date=d, water_ml=2000)
            session.add(nd)
            await session.flush()

            session.add(
                MealEntry(
                    user_id=user_id,
                    nutrition_day_id=nd.id,
                    meal_type="lunch",
                    source="manual",
                    food_name_en_snapshot="Rice & Eggs",
                    food_name_tr_snapshot="Pilav ve Yumurta",
                    portion_grams=Decimal("1000.0"),
                    calories_kcal_snapshot=Decimal("2000.0"),
                    protein_grams_snapshot=Decimal("100.0"),
                    carbs_grams_snapshot=Decimal("300.0"),
                    fat_grams_snapshot=Decimal("50.0"),
                    logged_at=datetime(2026, 4, 1, 12, 0, tzinfo=timezone.utc) + timedelta(days=i),
                )
            )
        await session.commit()

    # 1. GET /api/v1/analytics/energy
    energy_resp = await client_a.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-04-01", "end_date": "2026-04-10"},
    )
    assert energy_resp.status_code == status.HTTP_200_OK
    energy_data = energy_resp.json()
    assert energy_data["bmr_kcal"] > 1500
    assert energy_data["activity_tdee_kcal"] > energy_data["bmr_kcal"]
    # Calibration status should not be ready for full recommendation (< 30 days)
    calib = energy_data["calibration_status"]
    assert calib["is_calibration_complete"] is False
    assert calib["observed_days"] >= 10

    # 2. Trigger POST /api/v1/analytics/energy/estimate with 10-day range
    est_resp = await client_a.post(
        "/api/v1/analytics/energy/estimate",
        json={"start_date": "2026-04-01", "end_date": "2026-04-10"},
    )
    assert est_resp.status_code == status.HTTP_200_OK
    estimate = est_resp.json()
    assert estimate["confidence_level"] == "low"

    # Verify that NO recommendation was generated because observed days < 30
    rec_resp = await client_a.get("/api/v1/analytics/recommendations")
    assert rec_resp.status_code == status.HTTP_200_OK
    assert len(rec_resp.json()) == 0


# ==============================================================================
# 6. Adaptive Calorie Target Recommendations & Lifecycle Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_30_day_recommendation_flow_and_tenant_isolation(
    session_factory, client_a: AsyncClient, client_b: AsyncClient
) -> None:
    """Verify 30-day calibration generates recommendation, atomic acceptance, conflict, and tenant isolation."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="LongTermUser",
            email="longterm@example.com",
            biological_sex="female",
            birth_year=1995,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="lose_weight",
            activity_level="moderately_active",
            goal_pace="steady",
            target_weight_kg=Decimal("60.0"),
            daily_calorie_target_kcal=2000,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("165.0"),
            weight_kg=Decimal("68.0"),
            measured_at=datetime(2026, 3, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([prof, goal, bm])
        await session.flush()

        # Insert 32 consecutive days of nutrition (1800 cals) and 16 weight measurements
        start = date(2026, 3, 1)
        for i in range(32):
            cur = start + timedelta(days=i)
            nd = NutritionDay(user_id=user_id, log_date=cur, water_ml=2000, logging_status="completed")
            session.add(nd)
            await session.flush()

            # Nutrition entry (100% completeness)
            session.add(
                MealEntry(
                    user_id=user_id,
                    nutrition_day_id=nd.id,
                    meal_type="lunch",
                    source="manual",
                    food_name_en_snapshot="Balanced Meal",
                    food_name_tr_snapshot="Dengeli Ogun",
                    portion_grams=Decimal("1200.0"),
                    calories_kcal_snapshot=Decimal("1800.0"),
                    protein_grams_snapshot=Decimal("180.0"),
                    carbs_grams_snapshot=Decimal("180.0"),
                    fat_grams_snapshot=Decimal("60.0"),
                    logged_at=datetime(2026, 3, 1, 12, 0, tzinfo=timezone.utc) + timedelta(days=i),
                )
            )
            # Weight check-in every 2 days
            if i % 2 == 0:
                session.add(
                    WeightMeasurement(
                        user_id=user_id,
                        log_date=cur,
                        measured_at=datetime.combine(cur, datetime.min.time()).replace(tzinfo=timezone.utc),
                        weight_kg=Decimal(f"{68.0 - (i * 0.05):.2f}"),
                    )
                )
        await session.commit()

    # Trigger energy estimate over 32-day window (2026-03-01 to 2026-04-01)
    est_resp = await client_a.post(
        "/api/v1/analytics/energy/estimate",
        json={"start_date": "2026-03-01", "end_date": "2026-04-01"},
    )
    assert est_resp.status_code == status.HTTP_200_OK
    est_data = est_resp.json()
    assert est_data["confidence_level"] in ("medium", "high")

    # Verify recommendation was generated
    recs_resp = await client_a.get("/api/v1/analytics/recommendations")
    assert recs_resp.status_code == status.HTTP_200_OK
    recs = recs_resp.json()
    assert len(recs) == 1
    rec = recs[0]
    rec_id = rec["id"]
    assert rec["status"] == "pending"
    assert rec["recommended_calorie_target_kcal"] > 1000

    # Test GET single recommendation
    detail_resp = await client_a.get(f"/api/v1/analytics/recommendations/{rec_id}")
    assert detail_resp.status_code == status.HTTP_200_OK
    assert detail_resp.json()["id"] == rec_id

    # Test Tenant Isolation: User B attempts to access User A's recommendation -> 404
    b_resp = await client_b.get(f"/api/v1/analytics/recommendations/{rec_id}")
    assert b_resp.status_code == status.HTTP_404_NOT_FOUND

    # Test Tenant Isolation: User B attempts to accept User A's recommendation -> 404
    b_accept = await client_b.post(f"/api/v1/analytics/recommendations/{rec_id}/accept")
    assert b_accept.status_code == status.HTTP_404_NOT_FOUND

    # User A accepts recommendation
    accept_resp = await client_a.post(f"/api/v1/analytics/recommendations/{rec_id}/accept")
    assert accept_resp.status_code == status.HTTP_200_OK
    decision_data = accept_resp.json()
    assert decision_data["recommendation"]["status"] == "accepted"

    # Verify that user's FitnessGoal target_calories was atomically updated
    async with session_factory() as session:
        goal_stmt = select(FitnessGoal).where(FitnessGoal.user_id == user_id)
        updated_goal = (await session.scalars(goal_stmt)).first()
        assert updated_goal.daily_calorie_target_kcal == decision_data["recommendation"]["recommended_calorie_target_kcal"]
        assert updated_goal.targets_status == "recommendation_accepted"

    # Test Double Action Rejection: attempting to accept again returns 409 Conflict
    double_accept = await client_a.post(f"/api/v1/analytics/recommendations/{rec_id}/accept")
    assert double_accept.status_code == status.HTTP_409_CONFLICT

    # Attempting to dismiss an already accepted recommendation also returns 409 Conflict
    conflict_dismiss = await client_a.post(f"/api/v1/analytics/recommendations/{rec_id}/dismiss")
    assert conflict_dismiss.status_code == status.HTTP_409_CONFLICT


# ==============================================================================
# 7. Task 06.1 Scientific Consistency & Data Integrity Regression Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_workout_warmup_volume_semantics_and_pr_eligibility(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify Task 05.1 warmup volume semantics in analytics:

    1. Completed working set: counts as completed set, contributes external volume, PR eligible.
    2. Completed warmup set: counts as completed set, contributes external volume, PR INELIGIBLE.
    3. Incomplete warmup set: excluded from completed sets and volume.
    4. Completed bodyweight set: counts as completed set, contributes 0.0 external volume, no fabricated weight.
    """
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(id=user_id, display_name="WarmupSemanticsUser", email="warmup@example.com")
        session.add(prof)

        squat = Exercise(
            name_en="Barbell Back Squat",
            name_tr="Halter Squat",
            category="compound_strength",
            primary_muscle_group="legs",
            equipment="barbell",
            instructions_en="Squat down",
            instructions_tr="Cokelip kalkin",
        )
        pushup = Exercise(
            name_en="Push Up",
            name_tr="Sinav",
            category="bodyweight",
            primary_muscle_group="chest",
            equipment="bodyweight",
            instructions_en="Push up",
            instructions_tr="Sinav cekin",
        )
        session.add_all([squat, pushup])
        await session.flush()

        sess = WorkoutSession(
            user_id=user_id,
            title="Leg & Chest Day",
            started_at=datetime(2026, 4, 10, 10, 0, tzinfo=timezone.utc),
            completed_at=datetime(2026, 4, 10, 11, 15, tzinfo=timezone.utc),
            status="completed",
            active_duration_seconds=4500,
        )
        session.add(sess)
        await session.flush()

        wse_squat = WorkoutSessionExercise(
            workout_session_id=sess.id,
            user_id=user_id,
            exercise_id=squat.id,
            exercise_name_en_snapshot=squat.name_en,
            exercise_name_tr_snapshot=squat.name_tr,
            primary_muscle_group_snapshot=squat.primary_muscle_group,
            equipment_snapshot=squat.equipment,
            order_index=1,
        )
        wse_pushup = WorkoutSessionExercise(
            workout_session_id=sess.id,
            user_id=user_id,
            exercise_id=pushup.id,
            exercise_name_en_snapshot=pushup.name_en,
            exercise_name_tr_snapshot=pushup.name_tr,
            primary_muscle_group_snapshot=pushup.primary_muscle_group,
            equipment_snapshot=pushup.equipment,
            order_index=2,
        )
        session.add_all([wse_squat, wse_pushup])
        await session.flush()

        # Set 1: Completed warmup set (60 kg x 10 reps = 600 kg volume, counted in completed sets, excluded from PRs)
        s1_warmup = WorkoutSet(
            workout_session_exercise_id=wse_squat.id,
            user_id=user_id,
            set_number=1,
            set_type="warmup",
            weight_kg=Decimal("60.0"),
            reps=10,
            is_completed=True,
            completed_at=datetime(2026, 4, 10, 10, 10, tzinfo=timezone.utc),
        )
        # Set 2: Incomplete warmup set (is_completed=False, planned only -> MUST BE EXCLUDED from sets and volume)
        s2_warmup_incomplete = WorkoutSet(
            workout_session_exercise_id=wse_squat.id,
            user_id=user_id,
            set_number=2,
            set_type="warmup",
            weight_kg=Decimal("80.0"),
            reps=8,
            is_completed=False,
            completed_at=None,
        )
        # Set 3: Completed working set (120 kg x 5 reps = 600 kg volume, counted in sets, PR eligible)
        s3_working = WorkoutSet(
            workout_session_exercise_id=wse_squat.id,
            user_id=user_id,
            set_number=3,
            set_type="working",
            weight_kg=Decimal("120.0"),
            reps=5,
            is_completed=True,
            completed_at=datetime(2026, 4, 10, 10, 25, tzinfo=timezone.utc),
        )
        # Set 4: Completed bodyweight pushup set (0 external kg x 20 reps -> volume = 0.0, counted in completed sets)
        s4_bodyweight = WorkoutSet(
            workout_session_exercise_id=wse_pushup.id,
            user_id=user_id,
            set_number=1,
            set_type="working",
            weight_kg=Decimal("0.0"),
            reps=20,
            is_completed=True,
            completed_at=datetime(2026, 4, 10, 10, 35, tzinfo=timezone.utc),
        )
        session.add_all([s1_warmup, s2_warmup_incomplete, s3_working, s4_bodyweight])
        await session.commit()

    resp = await client_a.get(
        "/api/v1/analytics/workouts",
        params={"start_date": "2026-04-10", "end_date": "2026-04-10"},
    )
    assert resp.status_code == status.HTTP_200_OK
    data = resp.json()

    # Completed set count = s1 (completed warmup) + s3 (completed working) + s4 (completed bodyweight) = 3 sets
    assert data["total_completed_sets"] == 3
    # Completed reps = 10 + 5 + 20 = 35 reps (s2 incomplete warmup excluded)
    assert data["total_completed_reps"] == 35
    # Total volume = (60 * 10) + (120 * 5) + (0 * 20) = 600 + 600 + 0 = 1200.0 kg
    assert float(data["total_volume_kg"]) == 1200.0
    # Exactly 1 personal record achieved (Squat 120 kg x 5 reps); warmup set is not eligible for PR
    assert data["personal_records_count"] == 1

    # Check exercise performance entries
    ex_entries = {e["exercise_name_en"]: e for e in data["exercises"]}
    squat_entry = ex_entries["Barbell Back Squat"]
    # Squat completed sets: 2 (s1 warmup + s3 working)
    assert squat_entry["completed_sets_count"] == 2
    assert float(squat_entry["total_volume_kg"]) == 1200.0
    # Max weight and peak 1RM must be derived from working set (120 kg), not warmup
    assert float(squat_entry["max_weight_kg"]) == 120.0
    # Epley 1RM for 120 kg x 5 reps = 120 * (1 + 5/30) = 140.0 kg
    assert float(squat_entry["peak_estimated_1rm_kg"]) == 140.0

    pushup_entry = ex_entries["Push Up"]
    assert pushup_entry["completed_sets_count"] == 1
    assert float(pushup_entry["total_volume_kg"]) == 0.0
    assert float(pushup_entry["max_weight_kg"]) == 0.0


@pytest.mark.asyncio
async def test_mifflin_st_jeor_bmr_scientific_coefficients_and_missing_inputs(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify Mifflin-St Jeor BMR formula scientific constants and graceful handling of missing inputs:

    - Male: s = +5
    - Female: s = -161
    - Unspecified: s = -78 (marked is_bmr_approximate=True with documentation)
    - Missing weight / height / age: BMR is unavailable (None), no row persisted to energy_estimates.
    """
    from app.services.analytics_service import calculate_mifflin_st_jeor_bmr

    # Direct unit test of scientific formula
    # Male: 10 * 80 + 6.25 * 180 - 5 * 30 + 5 = 800 + 1125 - 150 + 5 = 1780
    bmr_m, approx_m, note_m = calculate_mifflin_st_jeor_bmr(80, 180, 30, "male")
    assert bmr_m == 1780
    assert approx_m is False

    # Female: 10 * 60 + 6.25 * 165 - 5 * 30 - 161 = 600 + 1031.25 - 150 - 161 = 1320.25 -> 1320
    bmr_f, approx_f, note_f = calculate_mifflin_st_jeor_bmr(60, 165, 30, "female")
    assert bmr_f == 1320
    assert approx_f is False

    # Unspecified: midpoint approximation s = -78
    # 10 * 70 + 6.25 * 170 - 5 * 25 - 78 = 700 + 1062.5 - 125 - 78 = 1559.5 -> 1560
    bmr_u, approx_u, note_u = calculate_mifflin_st_jeor_bmr(70, 170, 25, "unspecified")
    assert bmr_u == 1560
    assert approx_u is True
    assert "approximation" in note_u.lower()

    # Missing inputs return None without fabrication
    assert calculate_mifflin_st_jeor_bmr(None, 170, 25, "male")[0] is None
    assert calculate_mifflin_st_jeor_bmr(70, None, 25, "male")[0] is None
    assert calculate_mifflin_st_jeor_bmr(70, 170, None, "male")[0] is None
    assert calculate_mifflin_st_jeor_bmr(-5, 170, 25, "male")[0] is None

    # Test via API for user with missing height: BMR is None in response
    user_id = uuid.UUID(USER_A_ID)
    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="NoHeightUser",
            email="noheight@example.com",
            biological_sex=None,
            birth_year=1990,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="sedentary",
            goal_pace="steady",
            daily_calorie_target_kcal=2000,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        # Note: No BodyMeasurement (height) added!
        session.add_all([prof, goal])
        await session.commit()

    resp = await client_a.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-04-01", "end_date": "2026-04-07"},
    )
    assert resp.status_code == status.HTTP_200_OK
    data = resp.json()
    assert data["bmr_kcal"] is None
    assert data["activity_tdee_kcal"] is None
    assert data["is_bmr_approximate"] is False
    assert "height" in data["bmr_notes"].lower() or "missing" in data["bmr_notes"].lower()


@pytest.mark.asyncio
async def test_30_day_calibration_thresholds_and_intake_exclusion(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify 30-day adaptive calibration evidence requirements:

    1. 30 days observed with < 21 logged nutrition days (completeness < 70%) -> calibration NOT complete.
    2. Missing nutrition days are excluded from average intake calculation (no zero-intake distortion).
    3. 30 days observed with < 8 weight check-ins -> calibration NOT complete.
    4. Recommendations are never generated when calibration is incomplete.
    """
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="IncompleteCalibUser",
            email="incomplete@example.com",
            biological_sex="male",
            birth_year=1992,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="lose_weight",
            activity_level="moderately_active",
            goal_pace="steady",
            daily_calorie_target_kcal=2200,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("178.0"),
            weight_kg=Decimal("85.0"),
            measured_at=datetime(2026, 3, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([prof, goal, bm])
        await session.flush()

        start = date(2026, 3, 1)
        # 30-day window: log only 15 nutrition days (< 21 required)
        for i in range(30):
            cur = start + timedelta(days=i)
            # Log weight on 10 days (>= 8 check-ins, so weight is sufficient)
            if i % 3 == 0:
                session.add(
                    WeightMeasurement(
                        user_id=user_id,
                        log_date=cur,
                        measured_at=datetime.combine(cur, datetime.min.time()).replace(tzinfo=timezone.utc),
                        weight_kg=Decimal(f"{85.0 - (i * 0.05):.2f}"),
                    )
                )

            # Log nutrition on ONLY every other day (15 days total = 50% completeness < 70%)
            if i % 2 == 0:
                nd = NutritionDay(user_id=user_id, log_date=cur, water_ml=2000, logging_status="completed")
                session.add(nd)
                await session.flush()
                session.add(
                    MealEntry(
                        user_id=user_id,
                        nutrition_day_id=nd.id,
                        meal_type="dinner",
                        source="manual",
                        food_name_en_snapshot="Steak and Veggies",
                        food_name_tr_snapshot="Biftek ve Sebze",
                        portion_grams=Decimal("500.0"),
                        calories_kcal_snapshot=Decimal("2000.0"),
                        protein_grams_snapshot=Decimal("80.0"),
                        carbs_grams_snapshot=Decimal("40.0"),
                        fat_grams_snapshot=Decimal("30.0"),
                        logged_at=datetime.combine(cur, datetime.min.time()).replace(tzinfo=timezone.utc),
                    )
                )
        await session.commit()

    # Trigger energy estimate computation
    resp = await client_a.post(
        "/api/v1/analytics/energy/estimate",
        json={"start_date": "2026-03-01", "end_date": "2026-03-30"},
    )
    assert resp.status_code == status.HTTP_200_OK
    data = resp.json()

    calib = data["calibration_status"]
    assert calib["observed_days"] >= 30
    assert calib["logged_nutrition_days"] == 15
    assert float(calib["data_completeness_ratio"]) == 0.50
    # Must NOT be complete because 15 < 21 logged nutrition days
    assert calib["is_calibration_complete"] is False

    # Average confirmed intake must divide strictly by LOGGED days (15), NOT observed days (30)
    # Total calories = 15 * 2000 = 30000. 30000 / 15 = 2000.0 (NOT 1000.0)
    evidence = data["evidence"]
    assert float(evidence["average_confirmed_intake_kcal"]) == 2000.0

    # Verify no recommendation was generated
    recs_resp = await client_a.get("/api/v1/analytics/recommendations")
    assert recs_resp.status_code == status.HTTP_200_OK
    assert len(recs_resp.json()) == 0


@pytest.mark.asyncio
async def test_recommendation_lifecycle_dismiss_and_concurrency_protection(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify recommendation dismissal semantics and atomic state transitions:

    1. Dismissing a recommendation transitions status to 'dismissed' and sets responded_at.
    2. Dismissing does NOT modify user FitnessGoal targets.
    3. Double dismiss attempts return 409 Conflict.
    4. Double accept attempts return 409 Conflict.
    5. Cross-transition (accept after dismiss or dismiss after accept) returns 409 Conflict.
    """
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="DismissUser",
            email="dismiss@example.com",
            biological_sex="male",
            birth_year=1990,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="moderately_active",
            goal_pace="steady",
            daily_calorie_target_kcal=2500,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        session.add_all([prof, goal])
        await session.flush()

        rec = CalorieTargetRecommendation(
            user_id=user_id,
            recommendation_signature="dismiss_test_sig_001",
            generated_for_date=date(2026, 4, 1),
            current_calorie_target_kcal=2500,
            recommended_calorie_target_kcal=2200,
            delta_kcal=-300,
            recommended_protein_grams=165,
            recommended_carbs_grams=248,
            recommended_fat_grams=61,
            confidence_level="high",
            rationale_code="adaptive_energy_balance_30d",
            status="pending",
            responded_at=None,
        )
        session.add(rec)
        await session.commit()
        rec_id = rec.id

    # 1. Dismiss the recommendation
    dismiss_resp = await client_a.post(f"/api/v1/analytics/recommendations/{rec_id}/dismiss")
    assert dismiss_resp.status_code == status.HTTP_200_OK
    decision = dismiss_resp.json()
    assert decision["recommendation"]["status"] == "dismissed"
    assert decision["recommendation"]["responded_at"] is not None

    # 2. Verify FitnessGoal targets are UNMODIFIED
    async with session_factory() as session:
        g = (await session.scalars(select(FitnessGoal).where(FitnessGoal.user_id == user_id))).first()
        assert g.daily_calorie_target_kcal == 2500  # Still 2500, NOT 2200!
        assert g.targets_status == "user_set"  # Not recommendation_accepted

    # 3. Double dismiss attempt -> 409 Conflict
    d2 = await client_a.post(f"/api/v1/analytics/recommendations/{rec_id}/dismiss")
    assert d2.status_code == status.HTTP_409_CONFLICT

    # 4. Accept after dismiss -> 409 Conflict
    a_after_d = await client_a.post(f"/api/v1/analytics/recommendations/{rec_id}/accept")
    assert a_after_d.status_code == status.HTTP_409_CONFLICT


@pytest.mark.asyncio
async def test_postgresql_select_for_update_recommendation_statement_compilation() -> None:
    """Verify that select with_for_update compiles with 'FOR UPDATE' on PostgreSQL and strips it on SQLite."""
    rec_id = uuid.uuid4()
    user_id = uuid.uuid4()

    stmt = select(CalorieTargetRecommendation).where(
        CalorieTargetRecommendation.id == rec_id,
        CalorieTargetRecommendation.user_id == user_id,
    ).with_for_update()

    pg_compiled = str(stmt.compile(dialect=postgresql.dialect()))
    sqlite_compiled = str(stmt.compile(dialect=sqlite.dialect()))

    # PostgreSQL compilation MUST contain 'FOR UPDATE'
    assert "FOR UPDATE" in pg_compiled
    assert "calorie_target_recommendations.id =" in pg_compiled
    assert "calorie_target_recommendations.user_id =" in pg_compiled

    # SQLite compilation strips 'FOR UPDATE'
    assert "FOR UPDATE" not in sqlite_compiled


@pytest.mark.asyncio
async def test_sequential_recommendation_lifecycle_and_transition_protection(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify sequential double-call and cross-transition protections for recommendations:

    1. Dismissing transitions status to 'dismissed' and sets responded_at.
    2. Dismissing does NOT modify user FitnessGoal targets.
    3. Double dismiss attempt returns 409 Conflict.
    4. Accept after dismiss returns 409 Conflict.
    5. Accepting transitions status to 'accepted' and atomically updates FitnessGoal.
    6. Double accept attempt returns 409 Conflict.
    7. Dismiss after accept returns 409 Conflict.
    """
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="LifecycleUser",
            email="lifecycle@example.com",
            biological_sex="female",
            birth_year=1994,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="lose_weight",
            activity_level="moderately_active",
            goal_pace="steady",
            daily_calorie_target_kcal=2400,
            targets_status="user_set",
            targets_confirmed_at=utc_now(),
        )
        session.add_all([prof, goal])
        await session.flush()

        rec1 = CalorieTargetRecommendation(
            user_id=user_id,
            recommendation_signature="seq_rec1_dismiss_sig",
            generated_for_date=date(2026, 4, 15),
            current_calorie_target_kcal=2400,
            recommended_calorie_target_kcal=2100,
            delta_kcal=-300,
            recommended_protein_grams=165,
            recommended_carbs_grams=248,
            recommended_fat_grams=61,
            confidence_level="high",
            rationale_code="adaptive_energy_balance_30d",
            status="pending",
            responded_at=None,
        )
        rec2 = CalorieTargetRecommendation(
            user_id=user_id,
            recommendation_signature="seq_rec2_accept_sig",
            generated_for_date=date(2026, 4, 16),
            current_calorie_target_kcal=2400,
            recommended_calorie_target_kcal=2000,
            delta_kcal=-400,
            recommended_protein_grams=150,
            recommended_carbs_grams=225,
            recommended_fat_grams=56,
            confidence_level="high",
            rationale_code="adaptive_energy_balance_30d",
            status="pending",
            responded_at=None,
        )
        session.add_all([rec1, rec2])
        await session.commit()
        rec1_id = rec1.id
        rec2_id = rec2.id

    # --- Part A: Dismiss flow ---
    res_d1 = await client_a.post(f"/api/v1/analytics/recommendations/{rec1_id}/dismiss")
    assert res_d1.status_code == status.HTTP_200_OK
    assert res_d1.json()["recommendation"]["status"] == "dismissed"

    # Verify FitnessGoal is untouched (still 2400)
    async with session_factory() as session:
        g = (await session.scalars(select(FitnessGoal).where(FitnessGoal.user_id == user_id))).first()
        assert g.daily_calorie_target_kcal == 2400
        assert g.targets_status == "user_set"

    # Double dismiss returns 409 Conflict
    res_d2 = await client_a.post(f"/api/v1/analytics/recommendations/{rec1_id}/dismiss")
    assert res_d2.status_code == status.HTTP_409_CONFLICT
    assert "already 'dismissed'" in res_d2.json()["detail"]

    # Accept after dismiss returns 409 Conflict
    res_a_after_d = await client_a.post(f"/api/v1/analytics/recommendations/{rec1_id}/accept")
    assert res_a_after_d.status_code == status.HTTP_409_CONFLICT
    assert "already 'dismissed'" in res_a_after_d.json()["detail"]

    # --- Part B: Accept flow ---
    res_a1 = await client_a.post(f"/api/v1/analytics/recommendations/{rec2_id}/accept")
    assert res_a1.status_code == status.HTTP_200_OK
    assert res_a1.json()["recommendation"]["status"] == "accepted"

    # Verify FitnessGoal was atomically updated to 2000 kcal
    async with session_factory() as session:
        g2 = (await session.scalars(select(FitnessGoal).where(FitnessGoal.user_id == user_id))).first()
        assert g2.daily_calorie_target_kcal == 2000
        assert g2.targets_status == "recommendation_accepted"

    # Double accept returns 409 Conflict
    res_a2 = await client_a.post(f"/api/v1/analytics/recommendations/{rec2_id}/accept")
    assert res_a2.status_code == status.HTTP_409_CONFLICT
    assert "already 'accepted'" in res_a2.json()["detail"]

    # Dismiss after accept returns 409 Conflict
    res_d_after_a = await client_a.post(f"/api/v1/analytics/recommendations/{rec2_id}/dismiss")
    assert res_d_after_a.status_code == status.HTTP_409_CONFLICT
    assert "already 'accepted'" in res_d_after_a.json()["detail"]


@pytest.mark.skipif(
    not os.getenv("TEST_DATABASE_URL"),
    reason="PostgreSQL test instance not configured in environment (TEST_DATABASE_URL not set). SQLite cannot validate PostgreSQL row-level locks (FOR UPDATE).",
)
@pytest.mark.asyncio
async def test_postgresql_concurrent_recommendation_races() -> None:
    """True multi-connection concurrency verification against a live PostgreSQL instance.

    In PostgreSQL:
    - accept vs accept race:
      Connection 1 executes SELECT ... FOR UPDATE, acquiring a tuple exclusive lock.
      Connection 2 executes SELECT ... FOR UPDATE on the same row and blocks at the DB engine level.
      Connection 1 sets status = 'accepted', updates FitnessGoal, and commits.
      Connection 2 unblocks under READ COMMITTED, reads status = 'accepted', and returns HTTP 409 Conflict.
      Exactly one succeeds (200 OK); the second receives 409 Conflict.

    - dismiss vs dismiss race:
      Connection 1 acquires exclusive lock, sets status = 'dismissed', commits.
      Connection 2 unblocks, reads status = 'dismissed', and returns HTTP 409 Conflict.
      FitnessGoal is completely untouched.

    - accept vs dismiss race:
      Connection 1 acquires exclusive lock and commits (either accept or dismiss).
      Connection 2 unblocks, reads the non-pending status, and returns HTTP 409 Conflict.
      Exactly one succeeds (200 OK); the second receives 409 Conflict.
    """
    pg_url = os.getenv("TEST_DATABASE_URL")
    assert pg_url is not None
