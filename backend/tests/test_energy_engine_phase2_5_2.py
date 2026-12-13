"""Comprehensive Validation Test Suite for CALORI Energy Engine Phase 2.5.2.

Covers:
- Age 18: no adult energy estimate (age_not_eligible).
- Age 19: REE eligibility when required inputs are valid.
- Missing birth information: fail closed (insufficient_input / insufficient_demographics).
- Missing sex input: fail closed where required by existing formula.
- Missing kappa: no empirical inversion.
- Missing lambda: no adaptive update.
- Candidate MET model: no production activity calorie output (INSUFFICIENT_ACTIVITY_MODEL).
- Legacy PAL: no unapproved production bypass (structured precedence, age enforcement, no hardcoded kappa/lambda).
- Missing activity log: remains unknown, not rest.
- Empirical TDEE: no second TEF addition.
- Historical snapshot compatibility: preserves existing v2.2 records and uses v2.5.2 for new calculations.
- Idempotent snapshot persistence: identical calls do not duplicate audit snapshots.
- User isolation and authorization: user data access is strictly authenticated and isolated.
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
from app.models.analytics import EnergyCalculationSnapshot, EnergyEstimate, WeightMeasurement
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
)
from app.services.energy.adaptive_filter import AdaptiveEnergyFilter
from app.services.energy.bmr_calculator import BmrCalculator
from app.services.energy.empirical_inverter import EmpiricalInverter
from app.services.energy.models import (
    ActivityObservationState,
    EnergyCalculationStatus,
    EnergySemantics,
)
from app.services.energy.orchestrator import EnergyEstimateOrchestrator
from app.services.analytics_service import evaluate_or_get_energy_estimate


from tests.test_analytics_api import (
    test_engine,
    session_factory,
    client_a,
    client_b,
    USER_A_ID,
    USER_B_ID,
)


# ==============================================================================
# Unit & Engine Policy Tests
# ==============================================================================


def test_age_18_no_adult_energy_estimate() -> None:
    """Users aged 18 (under 19) must NOT receive adult REE or TDEE estimates."""
    # Evaluation date 2026-06-01 with birth_year 2008 -> age 18
    res = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("175.0"),
        birth_year=2008,
        biological_sex="male",
        evaluation_date=date(2026, 6, 1),
    )
    assert res.bmr_kcal is None
    assert res.status == "age_not_eligible"
    assert "under 19" in res.notes

    # Orchestrator level
    orch_res = EnergyEstimateOrchestrator.evaluate(
        user_id=uuid.UUID(USER_A_ID),
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("175.0"),
        birth_year=2008,
        biological_sex="male",
    )
    assert orch_res.overall_status == EnergyCalculationStatus.AGE_NOT_ELIGIBLE
    assert orch_res.bmr_result.bmr_kcal is None
    assert orch_res.activity_tdee_kcal is None
    assert orch_res.effective_tdee_kcal is None


def test_age_19_ree_eligibility_when_inputs_valid() -> None:
    """Users aged 19 and above are eligible for adult REE estimation when required inputs are valid."""
    # Evaluation date 2026-06-01 with birth_year 2007 -> age 19
    res = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("175.0"),
        birth_year=2007,
        biological_sex="male",
        evaluation_date=date(2026, 6, 1),
    )
    assert res.bmr_kcal is not None
    assert res.status == "success"
    assert res.is_measured is False
    assert res.is_approximate is True
    assert res.formula_name == "mifflin_st_jeor"
    assert res.uncertainty_min_kcal == 0
    assert res.uncertainty_max_kcal == 5
    # Verification of REE terminology
    assert "Estimated resting energy expenditure (REE)" in res.notes
    assert "not a directly measured" in res.notes


def test_missing_birth_information_fails_closed() -> None:
    """Missing birth year must fail closed with insufficient_input and null expenditure."""
    res = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("175.0"),
        birth_year=None,
        biological_sex="male",
    )
    assert res.bmr_kcal is None
    assert res.status == "insufficient_input"
    assert "birth_year" in res.missing_fields

    orch_res = EnergyEstimateOrchestrator.evaluate(
        user_id=uuid.UUID(USER_A_ID),
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("175.0"),
        birth_year=None,
        biological_sex="male",
    )
    assert orch_res.overall_status == EnergyCalculationStatus.INSUFFICIENT_DEMOGRAPHICS
    assert orch_res.bmr_result.bmr_kcal is None


def test_missing_sex_input_fails_closed() -> None:
    """Missing or invalid biological sex must fail closed with insufficient_input."""
    res = BmrCalculator.calculate_mifflin_st_jeor(
        weight_kg=Decimal("70.0"),
        height_cm=Decimal("175.0"),
        birth_year=1995,
        biological_sex=None,
    )
    assert res.bmr_kcal is None
    assert res.status == "insufficient_input"
    assert "biological_sex" in res.missing_fields


def test_missing_kappa_no_empirical_inversion() -> None:
    """When kappa is None, empirical inverter must not run and no raw TDEE is computed."""
    orch_res = EnergyEstimateOrchestrator.evaluate(
        user_id=uuid.UUID(USER_A_ID),
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("75.0"),
        height_cm=Decimal("178.0"),
        birth_year=1995,
        biological_sex="male",
        mean_confirmed_intake_kcal=2200.0,
        weight_change_kg=-0.5,
        observation_days=14,
        kappa=None,  # Unapproved parameter not provided
        lambda_param=None,
    )
    assert orch_res.inversion_result is None


def test_missing_lambda_no_adaptive_update() -> None:
    """When lambda is None, adaptive filter must not run and no smoothed update occurs."""
    orch_res = EnergyEstimateOrchestrator.evaluate(
        user_id=uuid.UUID(USER_A_ID),
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("75.0"),
        height_cm=Decimal("178.0"),
        birth_year=1995,
        biological_sex="male",
        mean_confirmed_intake_kcal=2200.0,
        weight_change_kg=-0.5,
        observation_days=14,
        kappa=7700.0,
        lambda_param=None,  # Unapproved parameter not provided
    )
    assert orch_res.filter_result is None


def test_candidate_met_model_no_production_activity_calorie_output() -> None:
    """Candidate MET activity model must return null activity TDEE in production."""
    profile = UserActivityProfile(
        id=uuid.uuid4(),
        user_id=uuid.UUID(USER_A_ID),
        lifestyle_activity_level="moderately_active",
        sports_experience_level="intermediate",
        resistance_days_per_week=3,
        resistance_minutes_per_session=45,
        cardio_sessions_per_week=2,
    )

    orch_res = EnergyEstimateOrchestrator.evaluate(
        user_id=uuid.UUID(USER_A_ID),
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("75.0"),
        height_cm=Decimal("178.0"),
        birth_year=1995,
        biological_sex="male",
        user_activity_profile=profile,
    )
    assert orch_res.activity_tdee_kcal is None
    assert orch_res.effective_tdee_kcal is None
    assert orch_res.overall_status == EnergyCalculationStatus.INSUFFICIENT_ACTIVITY_MODEL


def test_legacy_pal_no_unapproved_production_bypass() -> None:
    """Legacy PAL multiplier must not bypass structured activity precedence or age eligibility."""
    # 1. Structured profile takes precedence over legacy multiplier
    profile = UserActivityProfile(
        id=uuid.uuid4(),
        user_id=uuid.UUID(USER_A_ID),
        lifestyle_activity_level="sedentary",
        sports_experience_level="beginner",
        resistance_days_per_week=0,
        cardio_sessions_per_week=0,
    )
    orch_res_struct = EnergyEstimateOrchestrator.evaluate(
        user_id=uuid.UUID(USER_A_ID),
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("75.0"),
        height_cm=Decimal("178.0"),
        birth_year=1995,
        biological_sex="male",
        legacy_activity_level="very_active",  # Multiplier 1.725
        user_activity_profile=profile,
    )
    assert orch_res_struct.activity_tdee_kcal is None
    assert orch_res_struct.overall_status == EnergyCalculationStatus.INSUFFICIENT_ACTIVITY_MODEL

    # 2. Legacy multiplier cannot calculate TDEE if user is age 18
    orch_res_minor = EnergyEstimateOrchestrator.evaluate(
        user_id=uuid.UUID(USER_A_ID),
        estimate_date=date(2026, 6, 1),
        weight_kg=Decimal("75.0"),
        height_cm=Decimal("178.0"),
        birth_year=2008,  # Age 18
        biological_sex="male",
        legacy_activity_level="very_active",
        user_activity_profile=None,
    )
    assert orch_res_minor.overall_status == EnergyCalculationStatus.AGE_NOT_ELIGIBLE
    assert orch_res_minor.bmr_result.bmr_kcal is None
    assert orch_res_minor.activity_tdee_kcal is None


def test_missing_activity_log_remains_unknown_not_rest() -> None:
    """Missing daily activity logs must evaluate to UNKNOWN, not confirmed rest."""
    obs = ActivityAccountant.evaluate_daily_observation(
        log_date=date(2026, 6, 1),
        workout_sessions=(),
        daily_logs=(),
        user_activity_profile=None,
        explicit_rest_declared=False,
    )
    assert obs.observation_state == ActivityObservationState.UNKNOWN
    assert obs.gross_energy_kcal is None
    assert obs.net_energy_kcal is None
    assert obs.energy_semantics == EnergySemantics.UNKNOWN


def test_empirical_tdee_no_second_tef_addition() -> None:
    """Empirical TDEE is a top-down total expenditure and must never have TEF added a second time."""
    intake = Decimal("2000.0")
    delta_w = Decimal("-0.5")  # Lost 0.5 kg over 7 days
    kappa = 7700.0
    days = 7

    res = EmpiricalInverter.calculate_raw_tdee(
        mean_confirmed_intake_kcal=float(intake),
        weight_change_kg=float(delta_w),
        observation_days=days,
        kappa=kappa,
    )
    assert res.status == "success"
    # Energy lost from tissue: (-0.5 * 7700) / 7 = -550 kcal/day
    # raw_tdee = intake - delta = 2000 - (-550) = 2550 kcal
    assert res.raw_tdee_kcal == 2550
    # Confirm no second TEF (e.g. + 10% of intake = 200 kcal -> 2750) is added!
    assert res.raw_tdee_kcal != 2750


# ==============================================================================
# HTTP API & Snapshot Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_http_api_age_18_returns_age_not_eligible(session_factory, client_a: AsyncClient) -> None:
    """GET /api/v1/analytics/energy for an 18-year-old user returns calculation_status='age_not_eligible'."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="MinorUser",
            email="minor@example.com",
            biological_sex="female",
            birth_year=2008,  # Age 18 in 2026
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            target_weight_kg=Decimal("55.0"),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("165.0"),
            weight_kg=Decimal("55.0"),
            measured_at=datetime(2026, 6, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([prof, goal, bm])
        await session.commit()

    resp = await client_a.get("/api/v1/analytics/energy")
    assert resp.status_code == 200
    data = resp.json()

    assert data["calculation_status"] == "age_not_eligible"
    assert data["bmr_kcal"] is None
    assert data["activity_tdee_kcal"] is None
    assert data["effective_tdee_kcal"] is None
    assert data["confidence_level"] == "insufficient_data"


@pytest.mark.asyncio
async def test_http_api_age_19_returns_ree_and_model_uncertainty(session_factory, client_a: AsyncClient) -> None:
    """GET /api/v1/analytics/energy for a 19-year-old user returns valid REE and separate model uncertainty."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="Adult19User",
            email="adult19@example.com",
            biological_sex="male",
            birth_year=2007,  # Age 19 in 2026
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            target_weight_kg=Decimal("70.0"),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("175.0"),
            weight_kg=Decimal("70.0"),
            measured_at=datetime(2026, 6, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([prof, goal, bm])
        await session.commit()

    resp = await client_a.get("/api/v1/analytics/energy")
    assert resp.status_code == 200
    data = resp.json()

    # Weight 70kg, Height 175cm, Age 19 Male:
    # 10*70 + 6.25*175 - 5*19 + 5 = 700 + 1093.75 - 95 + 5 = 1703.75 -> 1704 kcal
    assert data["bmr_kcal"] == 1704
    assert data["is_bmr_approximate"] is True
    assert "Estimated resting energy expenditure (REE)" in data["bmr_notes"]
    assert data["model_uncertainty_notes"] is not None
    assert "standard error of ~10-15%" in data["model_uncertainty_notes"]


@pytest.mark.asyncio
async def test_historical_snapshot_compatibility_and_idempotency(session_factory, client_a: AsyncClient) -> None:
    """Snapshots distinguish calculation versions (v2.5.2) and preserve idempotency across repeated calls."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        # Seed an existing historical snapshot from v2.2
        historical_snap = EnergyCalculationSnapshot(
            user_id=user_id,
            snapshot_timestamp=datetime(2026, 5, 1, 12, 0, tzinfo=timezone.utc),
            estimate_date=date(2026, 5, 1),
            calculation_version="energy_engine_v2.2",
            activity_model_version="v2.2-unapproved-baseline",
            parameter_versions="mifflin_st_jeor:1990;activity:unapproved",
            calculation_status="partial_ree_only",
            formula_name="mifflin_st_jeor",
            confidence_level="insufficient_data",
            input_demographics={"weight_kg": "70.0", "height_cm": "175.0", "birth_year": 1990},
            input_activity={"has_structured_profile": False},
            input_nutrition={"logged_nutrition_days": 0},
            input_weight_evidence={"measurement_count": 1},
            input_wearable_evidence={"daily_logs_count": 0},
            output_bmr_kcal=1649,
            output_activity_tdee_kcal=None,
            output_adaptive_tdee_kcal=None,
            output_effective_tdee_kcal=None,
        )
        prof = UserProfile(
            id=user_id,
            display_name="SnapshotUser",
            email="snap@example.com",
            biological_sex="male",
            birth_year=1990,
        )
        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            target_weight_kg=Decimal("70.0"),
        )
        bm = BodyMeasurement(
            user_id=user_id,
            height_cm=Decimal("175.0"),
            weight_kg=Decimal("70.0"),
            measured_at=datetime(2026, 6, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([historical_snap, prof, goal, bm])
        await session.commit()

    # Call endpoint twice
    resp1 = await client_a.get("/api/v1/analytics/energy")
    assert resp1.status_code == 200

    resp2 = await client_a.get("/api/v1/analytics/energy")
    assert resp2.status_code == 200

    async with session_factory() as session:
        # Check that historical v2.2 snapshot is untouched
        hist = await session.scalar(
            select(EnergyCalculationSnapshot).where(
                EnergyCalculationSnapshot.user_id == user_id,
                EnergyCalculationSnapshot.calculation_version == "energy_engine_v2.2",
            )
        )
        assert hist is not None
        assert hist.calculation_status == "partial_ree_only"

        # Check new v2.5.2 snapshots: exactly 1 snapshot persisted (idempotent across repeated calls)
        v252_snaps = list((await session.scalars(
            select(EnergyCalculationSnapshot).where(
                EnergyCalculationSnapshot.user_id == user_id,
                EnergyCalculationSnapshot.calculation_version == "energy_engine_v2.5.2",
            )
        )).all())
        assert len(v252_snaps) == 1


@pytest.mark.asyncio
async def test_user_isolation_and_authorization(session_factory, client_a: AsyncClient, client_b: AsyncClient) -> None:
    """User B cannot see or calculate energy estimates or snapshots belonging to User A."""
    user_a = uuid.UUID(USER_A_ID)
    user_b = uuid.UUID(USER_B_ID)

    async with session_factory() as session:
        prof_a = UserProfile(
            id=user_a,
            display_name="UserA",
            email="a@example.com",
            biological_sex="male",
            birth_year=1992,
        )
        goal_a = FitnessGoal(
            user_id=user_a,
            primary_goal="maintain_weight",
            target_weight_kg=Decimal("75.0"),
        )
        bm_a = BodyMeasurement(
            user_id=user_a,
            height_cm=Decimal("180.0"),
            weight_kg=Decimal("75.0"),
            measured_at=datetime(2026, 6, 1, 8, 0, tzinfo=timezone.utc),
        )

        prof_b = UserProfile(
            id=user_b,
            display_name="UserB",
            email="b@example.com",
            biological_sex="female",
            birth_year=1998,
        )
        goal_b = FitnessGoal(
            user_id=user_b,
            primary_goal="maintain_weight",
            target_weight_kg=Decimal("60.0"),
        )
        bm_b = BodyMeasurement(
            user_id=user_b,
            height_cm=Decimal("168.0"),
            weight_kg=Decimal("60.0"),
            measured_at=datetime(2026, 6, 1, 8, 0, tzinfo=timezone.utc),
        )
        session.add_all([prof_a, goal_a, bm_a, prof_b, goal_b, bm_b])
        await session.commit()

    resp_a = await client_a.get("/api/v1/analytics/energy")
    assert resp_a.status_code == 200
    data_a = resp_a.json()
    assert data_a["user_id"] == USER_A_ID
    # User A REE: 10*75 + 6.25*180 - 5*34 + 5 = 750 + 1125 - 170 + 5 = 1710 kcal
    assert data_a["bmr_kcal"] == 1710

    resp_b = await client_b.get("/api/v1/analytics/energy")
    assert resp_b.status_code == 200
    data_b = resp_b.json()
    assert data_b["user_id"] == USER_B_ID
    # User B REE: 10*60 + 6.25*168 - 5*28 - 161 = 600 + 1050 - 140 - 161 = 1349 kcal
    assert data_b["bmr_kcal"] == 1349
