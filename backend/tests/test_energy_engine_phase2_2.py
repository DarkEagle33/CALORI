"""Comprehensive Test Suite for CALORI Energy Engine Phase 2.2.

Covers:
- Work Package 1: Energy Data Integrity (semantics, single-source exclusivity, gross vs net, nutrition completeness, validation guards)
- Work Package 2: Activity Energy Model (Ainsworth Compendium references, approval state machine, parameter injection, volume preservation)
- Work Package 3: Energy Snapshot Persistence (append-only snapshots, cascade delete, JSON evidence snapshots, API integration)
"""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
import uuid
import pytest
from httpx import ASGITransport, AsyncClient
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine

from app.main import app
from app.models.activity import DailyActivityLog, UserActivityProfile, UserActivityProfileSport
from app.models.analytics import EnergyCalculationSnapshot, WeightMeasurement
from app.models.base import Base
from app.models.nutrition import MealEntry, NutritionDay
from app.models.user_profile import BodyMeasurement, FitnessGoal, UserProfile
from app.models.workout import WorkoutSession
from app.services.energy.activity_accountant import ActivityAccountant
from app.services.energy.activity_model import (
    ActivityEvaluationOutput,
    ActivityModelEvaluator,
    ActivityModelParameters,
    ActivityParameterApprovalStatus,
    CompendiumActivityReference,
    DEFAULT_COMPENDIUM_REFERENCES,
)
from app.services.energy.models import (
    ActivityObservationState,
    EnergyCalculationStatus,
    EnergySemantics,
)
from app.services.energy.orchestrator import EnergyEstimateOrchestrator
from app.services.nutrition_service import (
    create_meal_entry,
    update_nutrition_day_logging_status,
)
from app.schemas.nutrition import MealEntryCreate


TEST_USER_ID = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"


@pytest.fixture()
async def async_engine():
    """Create an isolated in-memory SQLite engine for Phase 2.2 async tests."""
    engine = create_async_engine("sqlite+aiosqlite:///:memory:", echo=False)
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
    try:
        yield engine
    finally:
        await engine.dispose()


@pytest.fixture()
def session_factory(async_engine):
    """Provide an async session factory bound to the in-memory test engine."""
    return async_sessionmaker(async_engine, class_=AsyncSession, expire_on_commit=False)


@pytest.fixture()
async def client(session_factory) -> AsyncClient:
    """Provide an authenticated test client for the test user."""
    from app.api.deps import get_current_user, get_rls_db_session
    from app.schemas.auth import AuthenticatedUser

    test_user = AuthenticatedUser(
        user_id=TEST_USER_ID,
        email="energy22@example.com",
        claims={"role": "authenticated", "sub": TEST_USER_ID},
    )

    async def override_get_current_user():
        return test_user

    async def override_get_rls_db_session():
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_current_user] = override_get_current_user
    app.dependency_overrides[get_rls_db_session] = override_get_rls_db_session

    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as c:
        yield c

    app.dependency_overrides.clear()


# ==============================================================================
# Work Package 1: Energy Data Integrity Tests
# ==============================================================================

def test_energy_semantics_enum_values() -> None:
    """Verify explicit energy semantics enum contains all standard physiological categories."""
    assert EnergySemantics.BMR_REE.value == "bmr_ree"
    assert EnergySemantics.GROSS_EXERCISE.value == "gross_exercise"
    assert EnergySemantics.NET_EXERCISE.value == "net_exercise"
    assert EnergySemantics.WEARABLE_ACTIVE.value == "wearable_active"
    assert EnergySemantics.TOTAL_DAILY.value == "total_daily"
    assert EnergySemantics.UNKNOWN.value == "unknown"
    assert EnergySemantics.CONFIRMED_ZERO.value == "confirmed_zero"


def test_single_source_exclusivity_wearable_dominant() -> None:
    """Verify single-source exclusivity: wearable 24h active energy is never added to workout sessions or steps."""
    eval_date = date(2026, 7, 10)
    wearable = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        log_date=eval_date,
        activity_category="daily_active_energy",
        activity_label="Apple Health Active Burn",
        duration_minutes=1440,
        gross_energy_kcal=Decimal("650.00"),
        source="apple_health",
        external_sync_id="sync_apple_exclusive",
        dedup_status="unique",
    )
    workout = WorkoutSession(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        title="CrossFit WOD",
        started_at=datetime(2026, 7, 10, 8, 0, tzinfo=timezone.utc),
        completed_at=datetime(2026, 7, 10, 9, 0, tzinfo=timezone.utc),
        status="completed",
        estimated_calories_burned_kcal=400,
    )
    step_log = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        log_date=eval_date,
        activity_category="steps",
        activity_label="Steps",
        duration_minutes=10000,
        source="apple_health",
        external_sync_id="sync_apple_steps",
        dedup_status="unique",
    )

    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        workout_sessions=[workout],
        daily_logs=[wearable, step_log],
    )

    assert res.observation_state == ActivityObservationState.ACTIVITY_RECORDED
    assert res.source == "wearable_24h_apple_health"
    assert res.gross_energy_kcal == Decimal("650.00")
    assert res.net_energy_kcal == Decimal("650.00")
    assert res.is_net_available is True
    assert res.energy_semantics == EnergySemantics.WEARABLE_ACTIVE
    assert "Single-source exclusivity enforced" in res.notes


def test_workout_gross_vs_net_separation_never_silently_treated_as_net() -> None:
    """Verify workout sessions record gross expenditure and net energy is left unavailable without clinical formula."""
    eval_date = date(2026, 7, 10)
    workout = WorkoutSession(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        title="Heavy Deadlifts",
        started_at=datetime(2026, 7, 10, 16, 0, tzinfo=timezone.utc),
        completed_at=datetime(2026, 7, 10, 17, 15, tzinfo=timezone.utc),
        status="completed",
        active_duration_seconds=4500,
        estimated_calories_burned_kcal=450,
    )

    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        workout_sessions=[workout],
    )

    assert res.observation_state == ActivityObservationState.ACTIVITY_RECORDED
    assert res.source == "workout_sessions"
    assert res.gross_energy_kcal == Decimal("450.0")
    # Gross workout energy is NEVER silently treated as net without approved clinical formula
    assert res.net_energy_kcal is None
    assert res.is_net_available is False
    assert res.energy_semantics == EnergySemantics.GROSS_EXERCISE
    assert "net energy unavailable without approved clinical basal subtraction formula" in res.notes


def test_activity_validation_guards_reject_corrupt_data() -> None:
    """Verify data validation catches negative calories, impossible durations, and impossible timestamps."""
    eval_date = date(2026, 7, 10)
    corrupt_workout = WorkoutSession(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        title="Corrupt Session",
        started_at=datetime(2026, 7, 10, 18, 0, tzinfo=timezone.utc),
        completed_at=datetime(2026, 7, 10, 17, 0, tzinfo=timezone.utc),  # ended before start!
        status="completed",
        active_duration_seconds=-100,  # negative duration
        estimated_calories_burned_kcal=-250,  # negative calories
    )
    corrupt_log = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        log_date=eval_date,
        activity_category="cardio",
        activity_label="Bad Run",
        duration_minutes=2000,  # > 1440 min
        gross_energy_kcal=Decimal("-50.0"),  # negative calories
        started_at=datetime(2026, 7, 10, 19, 0, tzinfo=timezone.utc),
        ended_at=datetime(2026, 7, 10, 18, 0, tzinfo=timezone.utc),
        source="manual",
        dedup_status="unique",
    )

    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        workout_sessions=[corrupt_workout],
        daily_logs=[corrupt_log],
    )

    errors = res.validation_errors
    assert any("negative_calories" in e for e in errors)
    assert any("impossible_timestamps" in e for e in errors)
    assert any("impossible_duration" in e for e in errors)


def test_wearable_multi_source_priority_deduplication() -> None:
    """Verify conflicting wearable logs on the same date deduplicate by priority (Apple Health > Health Connect)."""
    eval_date = date(2026, 7, 10)
    apple_log = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        log_date=eval_date,
        activity_category="daily_active_energy",
        activity_label="Apple Active",
        duration_minutes=1440,
        gross_energy_kcal=Decimal("580.00"),
        source="apple_health",
        external_sync_id="apple_sync_1",
        dedup_status="unique",
    )
    google_log = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        log_date=eval_date,
        activity_category="daily_active_energy",
        activity_label="Google Active",
        duration_minutes=1440,
        gross_energy_kcal=Decimal("610.00"),
        source="health_connect",
        external_sync_id="google_sync_1",
        dedup_status="unique",
    )

    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        daily_logs=[google_log, apple_log],
    )

    assert res.source == "wearable_24h_apple_health"
    assert res.gross_energy_kcal == Decimal("580.00")
    assert res.source_metadata.get("conflicting_sources") == ["health_connect"]


@pytest.mark.asyncio
async def test_nutrition_completeness_lifecycle_and_transition(session_factory) -> None:
    """Verify nutrition day logging completeness states and automatic transition on adding meals."""
    uid = uuid.uuid4()
    log_d = date(2026, 7, 10)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="nut_comp@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        # 1. New day initializes with no_records
        day = NutritionDay(user_id=uid, log_date=log_d)
        session.add(day)
        await session.commit()
        assert day.logging_status == "no_records"

        # 2. Adding a meal entry automatically transitions status to 'partial'
        meal_data = MealEntryCreate(
            log_date=log_d,
            meal_type="breakfast",
            source="manual",
            portion_grams=Decimal("150.0"),
            food_name_en="Oatmeal",
            calories_per_100g=Decimal("68.0"),
            protein_per_100g=Decimal("2.4"),
            carbs_per_100g=Decimal("12.0"),
            fat_per_100g=Decimal("1.4"),
        )
        meal = await create_meal_entry(session, uid, meal_data)
        await session.commit()

        updated_day = await session.get(NutritionDay, day.id)
        assert updated_day is not None
        assert updated_day.logging_status == "partial"

        # 3. User can explicitly update status to 'completed'
        day_completed = await update_nutrition_day_logging_status(session, uid, log_d, "completed")
        await session.commit()
        assert day_completed.logging_status == "completed"

        # 4. Attempting to set 'confirmed_zero' when meals exist fails with 422
        from fastapi import HTTPException
        with pytest.raises(HTTPException) as exc_info:
            await update_nutrition_day_logging_status(session, uid, log_d, "confirmed_zero")
        assert exc_info.value.status_code == 422


# ==============================================================================
# Work Package 2: Activity Energy Model Tests
# ==============================================================================

def test_activity_parameter_approval_states() -> None:
    """Verify approval state machine distinguishes CANDIDATE, VALIDATED, and APPROVED."""
    assert ActivityParameterApprovalStatus.CANDIDATE.value == "candidate"
    assert ActivityParameterApprovalStatus.VALIDATED_FOR_IMPLEMENTATION.value == "validated_for_implementation"
    assert ActivityParameterApprovalStatus.APPROVED_FOR_PRODUCTION.value == "approved_for_production"


def test_default_production_baseline_is_unapproved() -> None:
    """Verify that default production parameters are strictly unapproved in Phase 2.2."""
    params = ActivityModelParameters.unapproved_production_baseline()
    assert params.is_approved_for_production is False
    assert params.approval_status == ActivityParameterApprovalStatus.CANDIDATE
    assert "unapproved" in params.version


def test_activity_evaluator_unapproved_baseline_preserves_volume_and_returns_null_kcal() -> None:
    """Verify unapproved baseline computes and preserves volume minutes but outputs null calories."""
    profile = UserActivityProfile(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        lifestyle_activity_level="lightly_active",
        sports_experience_level="intermediate",
        resistance_days_per_week=4,
        resistance_minutes_per_session=60,  # 240 min/week
        cardio_sessions_per_week=2,
        cardio_minutes_per_session=30,     # 60 min/week
        walking_days_per_week=5,
        walking_minutes_per_walking_day=40, # 200 min/week
    )

    out = ActivityModelEvaluator.evaluate_profile(
        user_activity_profile=profile,
        weight_kg=Decimal("75.0"),
        bmr_kcal=1700,
        parameters=ActivityModelParameters.unapproved_production_baseline(),
    )

    assert out.is_approved_for_production is False
    assert out.status == "insufficient_activity_model"
    # Calories must be null: no unapproved coefficients used in production
    assert out.gross_daily_exercise_kcal is None
    assert out.net_daily_exercise_kcal is None
    # Weekly volume minutes must be fully preserved
    assert out.weekly_resistance_minutes == 240
    assert out.weekly_cardio_minutes == 60
    assert out.weekly_walking_minutes == 200
    assert out.total_weekly_exercise_minutes == 500


def test_activity_evaluator_parameter_injection_gross_vs_net_math() -> None:
    """Verify injected approved parameters compute deterministic gross vs net energy with uncertainty ranges."""
    profile = UserActivityProfile(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        lifestyle_activity_level="mostly_sitting",
        sports_experience_level="beginner",
        resistance_days_per_week=3,
        resistance_minutes_per_session=60,  # 180 min = 3.0 hours/week
        cardio_sessions_per_week=0,
        cardio_minutes_per_session=None,
        walking_days_per_week=0,
        walking_minutes_per_walking_day=None,
    )

    # Injected approved testing container
    approved_params = ActivityModelParameters.create_approved_for_testing(
        version="v2.2-test-validated"
    )

    # Weight = 70.0 kg. Resistance default MET = 5.0 (min: 3.5, max: 6.0)
    # Gross weekly = 5.0 * 70.0 * 3.0 = 1050 kcal/week -> daily = 1050 / 7 = 150.0 kcal/day
    # Net weekly = (5.0 - 1.0) * 70.0 * 3.0 = 840 kcal/week -> daily = 840 / 7 = 120.0 kcal/day
    out = ActivityModelEvaluator.evaluate_profile(
        user_activity_profile=profile,
        weight_kg=Decimal("70.0"),
        bmr_kcal=1600,
        parameters=approved_params,
    )

    assert out.is_approved_for_production is True
    assert out.status == "success"
    assert out.gross_daily_exercise_kcal == Decimal("150.0")
    assert out.net_daily_exercise_kcal == Decimal("120.0")

    # Verify uncertainty bounds:
    # Gross min: 3.5 * 70 * 3 / 7 = 105.0 kcal/day
    # Gross max: 6.0 * 70 * 3 / 7 = 180.0 kcal/day
    assert out.gross_daily_exercise_kcal_min == Decimal("105.0")
    assert out.gross_daily_exercise_kcal_max == Decimal("180.0")

    # Net min: (3.5 - 1.0) * 70 * 3 / 7 = 75.0 kcal/day
    # Net max: (6.0 - 1.0) * 70 * 3 / 7 = 150.0 kcal/day
    assert out.net_daily_exercise_kcal_min == Decimal("75.0")
    assert out.net_daily_exercise_kcal_max == Decimal("150.0")


def test_orchestrator_integration_with_parameter_injection() -> None:
    """Verify EnergyEstimateOrchestrator calculates complete TDEE when approved parameters are injected."""
    uid = uuid.uuid4()
    profile = UserActivityProfile(
        id=uuid.uuid4(),
        user_id=uid,
        lifestyle_activity_level="mostly_sitting",
        sports_experience_level="beginner",
        resistance_days_per_week=3,
        resistance_minutes_per_session=60,
    )
    approved_params = ActivityModelParameters.create_approved_for_testing()

    # BMR for 80kg, 180cm, 1996 male = 1780 kcal
    # Net daily exercise = (5.0 - 1.0) * 80.0 * 3.0 / 7 = 137.14 kcal/day
    # TDEE = 1780 + 137 = 1917 kcal
    res = EnergyEstimateOrchestrator.evaluate(
        user_id=uid,
        estimate_date=date(2026, 7, 10),
        weight_kg=Decimal("80.0"),
        height_cm=Decimal("180.0"),
        birth_year=1996,
        biological_sex="male",
        user_activity_profile=profile,
        activity_parameters=approved_params,
    )

    assert res.overall_status == EnergyCalculationStatus.COMPLETE
    assert res.bmr_result.bmr_kcal == 1780
    assert res.activity_tdee_kcal == 1917
    assert res.effective_tdee_kcal == 1917


# ==============================================================================
# Work Package 3: Energy Snapshot Persistence & API Tests
# ==============================================================================

@pytest.mark.asyncio
async def test_snapshot_persistence_on_all_evaluation_requests(
    session_factory, client: AsyncClient
) -> None:
    """Verify EnergyCalculationSnapshot is persisted for all requests (both complete and partial)."""
    user_id = uuid.UUID(TEST_USER_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="SnapshotUser",
            email="snapshot@example.com",
            biological_sex="female",
            birth_year=1998,
        )
        bm = BodyMeasurement(
            user_id=user_id,
            measured_at=datetime(2026, 7, 1, tzinfo=timezone.utc),
            height_cm=Decimal("165.0"),
            weight_kg=Decimal("60.0"),
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="lightly_active",
            targets_status="user_set",
            targets_confirmed_at=datetime(2026, 7, 1, tzinfo=timezone.utc),
            daily_calorie_target_kcal=1900,
        )
        session.add_all([prof, bm, goal])
        await session.commit()

    # Request GET /api/v1/analytics/energy
    resp = await client.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-07-01", "end_date": "2026-07-07"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["bmr_kcal"] is not None

    # Verify snapshot was persisted in database
    async with session_factory() as session:
        stmt = select(EnergyCalculationSnapshot).where(
            EnergyCalculationSnapshot.user_id == user_id,
            EnergyCalculationSnapshot.estimate_date == date(2026, 7, 7),
        )
        snapshots = list((await session.scalars(stmt)).all())
        assert len(snapshots) >= 1
        snap = snapshots[-1]
        assert snap.calculation_version in ("energy_engine_v2.2", "energy_engine_v2.5.2")
        assert snap.output_bmr_kcal == data["bmr_kcal"]
        assert snap.formula_name == "mifflin_st_jeor"
        assert snap.input_demographics["weight_kg"] == 60.0
        assert snap.input_demographics["biological_sex"] == "female"


@pytest.mark.asyncio
async def test_nutrition_status_patch_endpoint(
    session_factory, client: AsyncClient
) -> None:
    """Verify PATCH /api/v1/nutrition/days/{log_date}/status updates logging status."""
    user_id = uuid.UUID(TEST_USER_ID)
    log_d = "2026-07-15"

    async with session_factory() as session:
        prof = UserProfile(id=user_id, email="status_test@calori.app")
        session.add(prof)
        await session.commit()

    # Set status to confirmed_zero (fasting day)
    resp = await client.patch(
        f"/api/v1/nutrition/days/{log_d}/status",
        json={"logging_status": "confirmed_zero"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["logging_status"] == "confirmed_zero"
    assert data["meals"] == []

    # In Phase 2.4: Attempting to mark an empty day as completed must be rejected with 422
    resp_empty = await client.patch(
        f"/api/v1/nutrition/days/{log_d}/status",
        json={"logging_status": "completed"},
    )
    assert resp_empty.status_code == 422

    # Add a meal entry to the day, which automatically reopens it as partial
    meal_resp = await client.post(
        "/api/v1/nutrition/meals",
        json={
            "log_date": log_d,
            "meal_type": "lunch",
            "source": "manual",
            "portion_grams": 200.0,
            "food_name_en": "Salad",
            "calories_per_100g": 50.0,
            "protein_per_100g": 2.0,
            "carbs_per_100g": 5.0,
            "fat_per_100g": 1.0,
        },
    )
    assert meal_resp.status_code == 201

    # Now that meal exists, update to completed succeeds
    resp2 = await client.patch(
        f"/api/v1/nutrition/days/{log_d}/status",
        json={"logging_status": "completed"},
    )
    assert resp2.status_code == 200
    data2 = resp2.json()
    assert data2["logging_status"] == "completed"
