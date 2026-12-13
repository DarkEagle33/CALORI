"""Comprehensive Phase 2.1 Energy Domain Unit & Integration Test Suite.

Covers:
- BmrCalculator (Mifflin-St Jeor, male, female, missing demographics, one-sided uncertainty)
- ActivityAccountant (confirmed_rest, activity_recorded, unknown, deduplication hierarchy, unapproved models)
- EmpiricalInverter (TDEE_raw, explicit kappa, missing data distinction, window validation)
- AdaptiveEnergyFilter (exponential smoothing, explicit lambda, initialization, state hold on missing data)
- EnergyEstimateOrchestrator (partial estimate, legacy compatibility, unapproved activity profile)
- Analytics API & Legacy Compatibility (GET /analytics/energy with legacy vs. new user profiles)
"""

from __future__ import annotations

import uuid
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal

import pytest
from httpx import ASGITransport, AsyncClient

from app.main import create_application
from app.models.activity import DailyActivityLog, UserActivityProfile
from app.models.analytics import EnergyEstimate
from app.models.user_profile import BodyMeasurement, FitnessGoal, UserProfile
from app.models.workout import WorkoutSession
from app.services.energy.activity_accountant import ActivityAccountant
from app.services.energy.adaptive_filter import AdaptiveEnergyFilter
from app.services.energy.bmr_calculator import BmrCalculator
from app.services.energy.empirical_inverter import EmpiricalInverter
from app.services.energy.models import (
    ActivityObservationState,
    EnergyCalculationStatus,
)
from app.services.energy.orchestrator import EnergyEstimateOrchestrator


# ==============================================================================
# 1. BMR Calculator Tests
# ==============================================================================

def test_bmr_valid_male_input() -> None:
    """Verify standard male Mifflin-St Jeor calculation with documented one-sided uncertainty."""
    # Male, 80 kg, 180 cm, born 1996, evaluated in 2026 -> age = 30
    # Mifflin-St Jeor Male: 10*80 + 6.25*180 - 5*30 + 5 = 800 + 1125 - 150 + 5 = 1780 kcal
    res = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("80.0"),
        height_cm=Decimal("180.0"),
        birth_year=1996,
        biological_sex="male",
        evaluation_date=date(2026, 6, 1),
    )
    assert res.status == "success"
    assert res.bmr_kcal == 1780
    assert res.formula_name == "mifflin_st_jeor"
    assert res.uncertainty_min_kcal == 0
    assert res.uncertainty_max_kcal == 5
    assert res.is_measured is False
    assert res.is_approximate is True
    assert res.missing_fields == ()


def test_bmr_valid_female_input() -> None:
    """Verify standard female Mifflin-St Jeor calculation."""
    # Female, 65 kg, 165 cm, born 1996, evaluated in 2026 -> age = 30
    # Mifflin-St Jeor Female: 10*65 + 6.25*165 - 5*30 - 161 = 650 + 1031.25 - 150 - 161 = 1370.25 -> 1370 kcal
    res = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("65.0"),
        height_cm=Decimal("165.0"),
        birth_year=1996,
        biological_sex="female",
        evaluation_date=date(2026, 6, 1),
    )
    assert res.status == "success"
    assert res.bmr_kcal == 1370
    assert res.uncertainty_min_kcal == 0
    assert res.uncertainty_max_kcal == 5


def test_bmr_rejects_missing_biological_sex() -> None:
    """Verify BMR calculator never silently infers sex or applies unapproved midpoint."""
    res = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("175.0"),
        birth_year=1990,
        biological_sex=None,
    )
    assert res.status == "insufficient_input"
    assert res.bmr_kcal is None
    assert "biological_sex" in res.missing_fields


def test_bmr_rejects_missing_demographic_fields() -> None:
    """Verify missing height, weight, or age explicitly return insufficient_input."""
    res_no_weight = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=None,
        height_cm=Decimal("170.0"),
        birth_year=1995,
        biological_sex="male",
    )
    assert res_no_weight.status == "insufficient_input"
    assert res_no_weight.bmr_kcal is None
    assert "weight_kg" in res_no_weight.missing_fields

    res_no_height = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("70.0"),
        height_cm=None,
        birth_year=1995,
        biological_sex="male",
    )
    assert res_no_height.status == "insufficient_input"
    assert "height_cm" in res_no_height.missing_fields

    res_no_age = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("170.0"),
        birth_year=None,
        biological_sex="male",
    )
    assert res_no_age.status == "insufficient_input"
    assert "birth_year" in res_no_age.missing_fields


def test_bmr_out_of_bounds_rejection() -> None:
    """Verify physiologically implausible inputs are rejected."""
    res_low_weight = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("15.0"),  # below MIN_WEIGHT_KG (25.0)
        height_cm=Decimal("170.0"),
        birth_year=1995,
        biological_sex="female",
    )
    assert res_low_weight.status == "insufficient_input"
    assert res_low_weight.bmr_kcal is None


# ==============================================================================
# 2. Activity Accountant Tests
# ==============================================================================

def test_activity_accountant_confirmed_rest() -> None:
    """Verify explicit rest declaration assigns confirmed_rest state."""
    eval_date = date(2026, 4, 15)
    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        explicit_rest_declared=True,
    )
    assert res.observation_state == ActivityObservationState.CONFIRMED_REST
    assert res.source == "user_confirmed_rest"
    assert res.net_energy_kcal == Decimal("0.0")


def test_activity_accountant_missing_records_yields_unknown() -> None:
    """Verify missing records are NEVER inferred as confirmed rest or zero activity."""
    eval_date = date(2026, 4, 15)
    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        workout_sessions=[],
        daily_logs=[],
        explicit_rest_declared=False,
    )
    assert res.observation_state == ActivityObservationState.UNKNOWN
    assert res.net_energy_kcal is None
    assert res.source == "unknown"


def test_activity_accountant_structured_profile_unconverted() -> None:
    """Verify UserActivityProfile presence flags profile without converting into unapproved kcal."""
    eval_date = date(2026, 4, 15)
    mock_profile = UserActivityProfile(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        lifestyle_activity_level="mostly_sitting",
        sports_experience_level="intermediate",
        resistance_days_per_week=3,
        resistance_minutes_per_session=60,
    )
    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        user_activity_profile=mock_profile,
        explicit_rest_declared=False,
    )
    assert res.has_structured_profile is True
    assert res.has_approved_energy_model is False
    assert res.net_energy_kcal is None
    assert res.observation_state == ActivityObservationState.UNKNOWN


def test_activity_accountant_wearable_dominant_no_double_counting() -> None:
    """Verify 24h wearable active energy takes precedence and prevents adding workout sessions."""
    eval_date = date(2026, 4, 15)
    wearable_log = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        log_date=eval_date,
        activity_category="daily_active_energy",
        activity_label="Apple Health Active Burn",
        duration_minutes=1440,
        gross_energy_kcal=Decimal("620.00"),
        source="apple_health",
        external_sync_id="sync_apple_1",
        dedup_status="unique",
    )
    workout_session = WorkoutSession(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        title="Heavy Squat Day",
        started_at=datetime(2026, 4, 15, 10, 0, tzinfo=timezone.utc),
        completed_at=datetime(2026, 4, 15, 11, 0, tzinfo=timezone.utc),
        status="completed",
        estimated_calories_burned_kcal=350,
    )

    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        workout_sessions=[workout_session],
        daily_logs=[wearable_log],
    )
    assert res.observation_state == ActivityObservationState.ACTIVITY_RECORDED
    assert res.source == "wearable_24h_apple_health"
    # Wearable 620 kcal is used; the 350 kcal workout is NOT added
    assert res.net_energy_kcal == Decimal("620.00")


def test_activity_accountant_pedometer_steps_as_volume_indicator_only() -> None:
    """Verify pedometer steps are tracked strictly as indicators and never converted to calories."""
    eval_date = date(2026, 4, 15)
    step_log = DailyActivityLog(
        id=uuid.uuid4(),
        user_id=uuid.uuid4(),
        log_date=eval_date,
        activity_category="steps",
        activity_label="Pedometer Daily Steps",
        duration_minutes=8500,  # 8,500 steps
        gross_energy_kcal=None,
        source="manual",
        dedup_status="unique",
    )
    res = ActivityAccountant.evaluate_daily_observation(
        log_date=eval_date,
        daily_logs=[step_log],
    )
    assert res.observation_state == ActivityObservationState.ACTIVITY_RECORDED
    assert res.source == "pedometer_steps"
    assert res.step_count == 8500
    assert res.net_energy_kcal is None  # Zero additive calorie conversion


# ==============================================================================
# 3. Empirical Inverter Tests
# ==============================================================================

def test_empirical_inverter_valid_window() -> None:
    """Verify raw empirical TDEE inversion with explicit kappa."""
    # Mean intake = 2200 kcal, weight lost = -1.0 kg over 14 days, kappa = 7700 kcal/kg
    # daily tissue delta = (-1.0 * 7700) / 14 = -550 kcal/day
    # TDEE_raw = 2200 - (-550) = 2750 kcal/day
    res = EmpiricalInverter.calculate_raw_tdee(
        mean_confirmed_intake_kcal=Decimal("2200.0"),
        weight_change_kg=Decimal("-1.0"),
        observation_days=14,
        kappa=7700.0,
    )
    assert res.status == "success"
    assert res.raw_tdee_kcal == 2750
    assert res.kappa_used == 7700.0
    assert res.observation_days == 14


def test_empirical_inverter_rejects_invalid_inputs() -> None:
    """Verify zero-length window, invalid kappa, and missing data are rejected."""
    # Invalid zero days
    res_zero_days = EmpiricalInverter.calculate_raw_tdee(
        mean_confirmed_intake_kcal=Decimal("2000.0"),
        weight_change_kg=Decimal("-0.5"),
        observation_days=0,
        kappa=7700.0,
    )
    assert res_zero_days.status == "invalid_input"
    assert res_zero_days.raw_tdee_kcal is None

    # Missing intake
    res_no_intake = EmpiricalInverter.calculate_raw_tdee(
        mean_confirmed_intake_kcal=None,
        weight_change_kg=Decimal("-0.5"),
        observation_days=14,
        kappa=7700.0,
    )
    assert res_no_intake.status == "insufficient_data"

    # Missing weight change
    res_no_weight = EmpiricalInverter.calculate_raw_tdee(
        mean_confirmed_intake_kcal=Decimal("2000.0"),
        weight_change_kg=None,
        observation_days=14,
        kappa=7700.0,
    )
    assert res_no_weight.status == "insufficient_data"

    # Invalid negative kappa
    res_bad_kappa = EmpiricalInverter.calculate_raw_tdee(
        mean_confirmed_intake_kcal=Decimal("2000.0"),
        weight_change_kg=Decimal("-0.5"),
        observation_days=14,
        kappa=-100.0,
    )
    assert res_bad_kappa.status == "invalid_input"


# ==============================================================================
# 4. Adaptive Energy Filter Tests
# ==============================================================================

def test_adaptive_filter_first_initialization() -> None:
    """Verify initial epoch blends raw observation with baseline prior."""
    # Baseline prior = 2400 kcal, raw observation = 2800 kcal, lambda = 0.5
    # init = (1 - 0.5)*2400 + 0.5*2800 = 1200 + 1400 = 2600 kcal
    res = AdaptiveEnergyFilter.filter_step(
        previous_smoothed_kcal=None,
        raw_tdee_kcal=2800,
        lambda_param=0.5,
        baseline_tdee_kcal=2400,
    )
    assert res.status == "initialized"
    assert res.new_smoothed_kcal == 2600.0
    assert res.state_held is False


def test_adaptive_filter_update_step() -> None:
    """Verify standard low-pass update step: smoothed_k = prev + lambda*(raw - prev)."""
    # prev = 2500 kcal, raw = 2700 kcal, lambda = 0.4
    # delta = 2700 - 2500 = +200 kcal
    # new = 2500 + 0.4 * 200 = 2580 kcal
    res = AdaptiveEnergyFilter.filter_step(
        previous_smoothed_kcal=2500.0,
        raw_tdee_kcal=2700,
        lambda_param=0.4,
    )
    assert res.status == "updated"
    assert res.new_smoothed_kcal == 2580.0
    assert res.state_held is False


def test_adaptive_filter_holds_state_on_missing_observation() -> None:
    """Verify missing raw observation holds previous smoothed state and NEVER decays to zero or BMR."""
    res = AdaptiveEnergyFilter.filter_step(
        previous_smoothed_kcal=2550.0,
        raw_tdee_kcal=None,
        lambda_param=0.5,
        baseline_tdee_kcal=1800,
    )
    assert res.status == "held"
    assert res.new_smoothed_kcal == 2550.0
    assert res.state_held is True


def test_adaptive_filter_rejects_invalid_lambda() -> None:
    """Verify out-of-range lambda values are rejected."""
    res = AdaptiveEnergyFilter.filter_step(
        previous_smoothed_kcal=2500.0,
        raw_tdee_kcal=2600,
        lambda_param=0.0,  # lambda must be > 0
    )
    assert res.status == "invalid_input"
    assert res.state_held is True


# ==============================================================================
# 5. Energy Estimate Orchestrator & Legacy Compatibility Tests
# ==============================================================================

def test_orchestrator_legacy_user_produces_complete_estimate() -> None:
    """Verify existing legacy users with activity_level produce a complete estimate."""
    uid = uuid.uuid4()
    # Male, 80 kg, 180 cm, born 1996 -> BMR = 1780 kcal
    # Legacy 'lightly_active' multiplier = 1.375 -> TDEE = 1780 * 1.375 = 2447.5 -> 2448 kcal
    res = EnergyEstimateOrchestrator.evaluate(
        user_id=uid,
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("80.0"),
        height_cm=Decimal("180.0"),
        birth_year=1996,
        biological_sex="male",
        legacy_activity_level="lightly_active",
    )
    assert res.overall_status == EnergyCalculationStatus.COMPLETE
    assert res.bmr_result.bmr_kcal == 1780
    assert res.activity_tdee_kcal == 2448
    assert res.effective_tdee_kcal == 2448


def test_orchestrator_new_user_unapproved_activity_model() -> None:
    """Verify new user with structured profile returns INSUFFICIENT_ACTIVITY_MODEL and null TDEE."""
    uid = uuid.uuid4()
    mock_profile = UserActivityProfile(
        id=uuid.uuid4(),
        user_id=uid,
        lifestyle_activity_level="mostly_sitting",
        sports_experience_level="beginner",
        resistance_days_per_week=2,
        resistance_minutes_per_session=45,
    )
    res = EnergyEstimateOrchestrator.evaluate(
        user_id=uid,
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("80.0"),
        height_cm=Decimal("180.0"),
        birth_year=1996,
        biological_sex="male",
        legacy_activity_level=None,  # New user without legacy activity_level
        user_activity_profile=mock_profile,
    )
    assert res.overall_status == EnergyCalculationStatus.INSUFFICIENT_ACTIVITY_MODEL
    assert res.bmr_result.bmr_kcal == 1780
    assert res.activity_tdee_kcal is None  # Null TDEE: no fabricated multipliers
    assert res.effective_tdee_kcal is None


def test_orchestrator_missing_demographics_returns_insufficient_demographics() -> None:
    """Verify missing demographics prevents BMR calculation and returns clear status."""
    uid = uuid.uuid4()
    res = EnergyEstimateOrchestrator.evaluate(
        user_id=uid,
        estimate_date=date(2026, 6, 1),
        weight_kg=None,
        height_cm=Decimal("180.0"),
        birth_year=1996,
        biological_sex="male",
    )
    assert res.overall_status == EnergyCalculationStatus.INSUFFICIENT_DEMOGRAPHICS
    assert res.bmr_result.bmr_kcal is None
    assert res.effective_tdee_kcal is None


# ==============================================================================
# 6. Analytics API Integration Tests (GET /analytics/energy)
# ==============================================================================

from tests.test_analytics_api import test_engine, session_factory, client_a, USER_A_ID


@pytest.mark.asyncio
async def test_api_energy_estimate_endpoint_preserves_partial_state_without_fabrication(
    client_a: AsyncClient,
) -> None:
    """Verify GET /api/v1/analytics/energy returns 200 with calculation_status and safe null TDEE."""
    resp = await client_a.get("/api/v1/analytics/energy")
    assert resp.status_code == 200
    data = resp.json()

    assert "calculation_status" in data
    assert data["calculation_status"] == "insufficient_demographics"
    assert data["bmr_kcal"] is None
    assert data["activity_tdee_kcal"] is None
    assert data["effective_tdee_kcal"] is None
    assert data["id"] is None  # Partial estimate is not illegally persisted to DB


# ==============================================================================
# 7. Package A & B Regression Tests: Missing Data vs. Zero Semantics & Legacy Isolation
# ==============================================================================


@pytest.mark.asyncio
async def test_api_null_vs_zero_nutrition_intake_semantics(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify average_confirmed_intake_kcal returns null when 0 days logged and 0.0 only when confirmed 0."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="IntakeSemanticsUser",
            email="intake@example.com",
            biological_sex="male",
            birth_year=1996,
        )
        session.add(prof)
        await session.commit()

    # Case 1: 0 nutrition days logged -> average_confirmed_intake_kcal must be None (null)
    resp = await client_a.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-06-01", "end_date": "2026-06-07"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["evidence"]["logged_nutrition_days"] == 0
    assert data["evidence"]["average_confirmed_intake_kcal"] is None

    # Case 2: Confirmed 0 kcal day logged (e.g. fasting day) -> average_confirmed_intake_kcal must be 0.0
    from app.models.nutrition import MealEntry, NutritionDay
    async with session_factory() as session:
        nd = NutritionDay(user_id=user_id, log_date=date(2026, 6, 2), water_ml=2500, logging_status="completed")
        session.add(nd)
        await session.flush()

        fasting_meal = MealEntry(
            user_id=user_id,
            nutrition_day_id=nd.id,
            meal_type="snacks",
            source="manual",
            food_name_en_snapshot="Black Coffee (Fasting)",
            food_name_tr_snapshot="Sade Kahve (Oruc)",
            portion_grams=Decimal("250.0"),
            calories_kcal_snapshot=Decimal("0.0"),
            protein_grams_snapshot=Decimal("0.0"),
            carbs_grams_snapshot=Decimal("0.0"),
            fat_grams_snapshot=Decimal("0.0"),
            logged_at=datetime(2026, 6, 2, 9, 0, tzinfo=timezone.utc),
        )
        session.add(fasting_meal)
        await session.commit()

    resp = await client_a.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-06-01", "end_date": "2026-06-07"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["evidence"]["logged_nutrition_days"] == 1
    assert data["evidence"]["average_confirmed_intake_kcal"] == "0.0" or float(data["evidence"]["average_confirmed_intake_kcal"]) == 0.0


@pytest.mark.asyncio
async def test_api_null_vs_zero_workout_expenditure_semantics(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify workout_expenditure_kcal returns null when unavailable, and numeric value when recorded."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="WorkoutSemanticsUser",
            email="wo_sem@example.com",
            biological_sex="male",
            birth_year=1996,
        )
        session.add(prof)
        await session.commit()

    # Case 1: No workout recorded on estimate date -> workout_expenditure_kcal must be None (null)
    resp = await client_a.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-06-01", "end_date": "2026-06-07"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["workout_expenditure_kcal"] is None

    # Case 2: Workout recorded on estimate date (2026-06-07) with 350 kcal
    async with session_factory() as session:
        sess = WorkoutSession(
            user_id=user_id,
            title="Cardio Session",
            started_at=datetime(2026, 6, 7, 10, 0, tzinfo=timezone.utc),
            completed_at=datetime(2026, 6, 7, 11, 0, tzinfo=timezone.utc),
            status="completed",
            active_duration_seconds=3600,
            estimated_calories_burned_kcal=350,
        )
        session.add(sess)
        await session.commit()

    resp = await client_a.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-06-01", "end_date": "2026-06-07"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["workout_expenditure_kcal"] == 350


@pytest.mark.asyncio
async def test_activity_accountant_missing_activity_vs_confirmed_rest(
    session_factory,
) -> None:
    """Verify missing_activity_data_detected is False when unworked days are confirmed rest."""
    from app.services.analytics_service import evaluate_or_get_energy_estimate

    user_id = uuid.uuid4()
    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="RestTestUser",
            email="rest@example.com",
            biological_sex="female",
            birth_year=1995,
        )
        session.add(prof)
        await session.commit()

    # 7-day window: 2026-06-01 to 2026-06-07
    start_d = date(2026, 6, 1)
    end_d = date(2026, 6, 7)

    # Subcase A: 0 workouts, no confirmed rest -> missing_activity_data_detected must be True
    async with session_factory() as session:
        res = await evaluate_or_get_energy_estimate(
            session=session,
            user_id=user_id,
            start_date=start_d,
            end_date=end_d,
        )
        assert res.evidence.missing_activity_data_detected is True

    # Subcase B: All 7 days are confirmed rest days -> missing_activity_data_detected must be False
    all_rest = {start_d + timedelta(days=i) for i in range(7)}
    async with session_factory() as session:
        res = await evaluate_or_get_energy_estimate(
            session=session,
            user_id=user_id,
            start_date=start_d,
            end_date=end_d,
            explicit_rest_dates=all_rest,
        )
        assert res.evidence.missing_activity_data_detected is False


@pytest.mark.asyncio
async def test_http_structured_profile_never_uses_legacy_multiplier(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify user with structured profile returns INSUFFICIENT_ACTIVITY_MODEL and null TDEE even if legacy activity_level exists."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="StructuredProfileUser",
            email="structured@example.com",
            biological_sex="male",
            birth_year=1996,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="very_active",  # Old legacy field present in DB
            target_weight_kg=Decimal("80.0"),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("180.0"),
            weight_kg=Decimal("80.0"),
            measured_at=datetime(2026, 6, 1, 8, 0, tzinfo=timezone.utc),
        )
        act_prof = UserActivityProfile(
            user_id=user_id,
            lifestyle_activity_level="mostly_sitting",
            sports_experience_level="intermediate",
            resistance_days_per_week=3,
            resistance_minutes_per_session=60,
        )
        session.add_all([prof, goal, bm, act_prof])
        await session.commit()

    resp = await client_a.get("/api/v1/analytics/energy")
    assert resp.status_code == 200
    data = resp.json()

    # BMR is calculated deterministically: 1780 kcal
    assert data["bmr_kcal"] == 1780
    # Crucial: Structured profile takes precedence; legacy multiplier (1.725) is NEVER applied!
    assert data["activity_tdee_kcal"] is None
    assert data["effective_tdee_kcal"] is None
    assert data["calculation_status"] == "insufficient_activity_model"
    assert data["id"] is None  # Partial estimate is not persisted to legacy energy_estimates


@pytest.mark.asyncio
async def test_http_legacy_user_calculates_and_persists_estimate(
    session_factory, client_a: AsyncClient
) -> None:
    """Verify legacy user (no UserActivityProfile) uses isolated legacy path and calculates complete estimate."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="PureLegacyUser",
            email="legacy@example.com",
            biological_sex="male",
            birth_year=1996,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="lightly_active",  # Multiplier: 1.375
            target_weight_kg=Decimal("80.0"),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("180.0"),
            weight_kg=Decimal("80.0"),
            measured_at=datetime(2026, 6, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([prof, goal, bm])
        await session.commit()

    resp = await client_a.get("/api/v1/analytics/energy")
    assert resp.status_code == 200
    data = resp.json()

    # BMR = 1780, Activity TDEE = 1780 * 1.375 = 2448
    assert data["bmr_kcal"] == 1780
    assert data["activity_tdee_kcal"] == 2448
    assert data["effective_tdee_kcal"] == 2448
    assert data["calculation_status"] == "complete"
    assert data["id"] is not None  # Successfully persisted in legacy energy_estimates table
