"""Energy estimation orchestration service for the CALORI Energy Engine."""

from __future__ import annotations

from datetime import date
from decimal import Decimal
from typing import TYPE_CHECKING, Sequence
import uuid

from app.services.energy.activity_accountant import ActivityAccountant
from app.services.energy.activity_model import (
    ActivityEvaluationOutput,
    ActivityModelEvaluator,
    ActivityModelParameters,
)
from app.services.energy.adaptive_filter import AdaptiveEnergyFilter
from app.services.energy.bmr_calculator import BmrCalculator
from app.services.energy.empirical_inverter import EmpiricalInverter
from app.services.energy.models import (
    ActivityAccountingResult,
    AdaptiveFilterResult,
    BmrCalculationResult,
    EmpiricalInversionResult,
    EnergyCalculationStatus,
    EnergyEstimateResult,
)

if TYPE_CHECKING:
    from app.models.activity import DailyActivityLog, UserActivityProfile
    from app.models.workout import WorkoutSession

LEGACY_ACTIVITY_MULTIPLIERS: dict[str, float] = {
    "sedentary": 1.2,
    "lightly_active": 1.375,
    "moderately_active": 1.55,
    "very_active": 1.725,
    "extremely_active": 1.9,
}


class EnergyEstimateOrchestrator:
    """Orchestrates BMR calculation, activity accounting, and adaptive empirical updates.

    Enforces backend calculation authority and prevents fabricated numbers:
    - When demographics are missing -> returns INSUFFICIENT_DEMOGRAPHICS.
    - When BMR is valid but activity model is unapproved -> returns INSUFFICIENT_ACTIVITY_MODEL
      with valid BMR and null TDEE.
    - Preserves legacy activity_level multipliers for existing legacy users during transition.
    """

    @classmethod
    def evaluate(
        cls,
        user_id: uuid.UUID,
        estimate_date: date,
        weight_kg: Decimal | float | None,
        height_cm: Decimal | float | None,
        birth_year: int | None,
        biological_sex: str | None,
        legacy_activity_level: str | None = None,
        user_activity_profile: UserActivityProfile | None = None,
        daily_logs: Sequence[DailyActivityLog] | None = None,
        workout_sessions: Sequence[WorkoutSession] | None = None,
        explicit_rest_declared: bool = False,
        mean_confirmed_intake_kcal: Decimal | float | None = None,
        weight_change_kg: Decimal | float | None = None,
        observation_days: int | None = None,
        kappa: float | None = None,
        lambda_param: float | None = None,
        previous_smoothed_kcal: float | None = None,
        activity_parameters: ActivityModelParameters | None = None,
    ) -> EnergyEstimateResult:
        """Run the comprehensive Phase 2.2 energy evaluation."""
        # 1. BMR Calculation
        bmr_result = BmrCalculator.calculate_mifflin_st_jeor(
            weight_kg=weight_kg,
            height_cm=height_cm,
            birth_year=birth_year,
            biological_sex=biological_sex,
            evaluation_date=estimate_date,
        )

        if bmr_result.status != "success" or bmr_result.bmr_kcal is None:
            failure_status = (
                EnergyCalculationStatus.AGE_NOT_ELIGIBLE
                if bmr_result.status == "age_not_eligible"
                else EnergyCalculationStatus.INSUFFICIENT_DEMOGRAPHICS
            )
            return EnergyEstimateResult(
                user_id=user_id,
                estimate_date=estimate_date,
                overall_status=failure_status,
                bmr_result=bmr_result,
                activity_result=None,
                structured_activity_eval=None,
                inversion_result=None,
                filter_result=None,
                activity_tdee_kcal=None,
                effective_tdee_kcal=None,
                confidence_level="insufficient_data",
                calculation_version="energy_engine_v2.5.2",
            )

        # 2. Activity Accounting
        activity_result = ActivityAccountant.evaluate_daily_observation(
            log_date=estimate_date,
            workout_sessions=workout_sessions,
            daily_logs=daily_logs,
            user_activity_profile=user_activity_profile,
            explicit_rest_declared=explicit_rest_declared,
        )

        # 3. Determine Baseline Activity TDEE via Activity Energy Model or Legacy Fallback
        act_tdee: int | None = None
        structured_eval: ActivityEvaluationOutput | None = None

        # Structured activity profile has absolute precedence over legacy activity_level
        if user_activity_profile is not None:
            structured_eval = ActivityModelEvaluator.evaluate_profile(
                user_activity_profile=user_activity_profile,
                weight_kg=weight_kg,
                bmr_kcal=bmr_result.bmr_kcal,
                parameters=activity_parameters,
            )
            if structured_eval.is_approved_for_production and structured_eval.net_daily_exercise_kcal is not None:
                act_tdee = int(max(600, min(10000, round(bmr_result.bmr_kcal + float(structured_eval.net_daily_exercise_kcal)))))
            else:
                act_tdee = None
        elif legacy_activity_level and legacy_activity_level in LEGACY_ACTIVITY_MULTIPLIERS:
            # Isolated legacy compatibility path for users without structured profile
            mult = LEGACY_ACTIVITY_MULTIPLIERS[legacy_activity_level]
            act_tdee = int(max(600, min(10000, round(bmr_result.bmr_kcal * mult))))
        else:
            act_tdee = None

        # 4. Empirical Inversion (if parameters and data provided)
        inversion_result: EmpiricalInversionResult | None = None
        if kappa is not None and observation_days is not None and observation_days > 0:
            inversion_result = EmpiricalInverter.calculate_raw_tdee(
                mean_confirmed_intake_kcal=mean_confirmed_intake_kcal,
                weight_change_kg=weight_change_kg,
                observation_days=observation_days,
                kappa=kappa,
            )

        # 5. Adaptive Filtering (if lambda provided)
        filter_result: AdaptiveFilterResult | None = None
        if lambda_param is not None and 0.0 < lambda_param <= 1.0:
            raw_tdee = inversion_result.raw_tdee_kcal if (inversion_result and inversion_result.status == "success") else None
            filter_result = AdaptiveEnergyFilter.filter_step(
                previous_smoothed_kcal=previous_smoothed_kcal,
                raw_tdee_kcal=raw_tdee,
                lambda_param=lambda_param,
                baseline_tdee_kcal=act_tdee,
            )

        # Determine effective TDEE and overall calculation status
        adaptive_tdee = int(round(filter_result.new_smoothed_kcal)) if (filter_result and filter_result.new_smoothed_kcal) else None
        effective_tdee = adaptive_tdee if adaptive_tdee is not None else act_tdee

        if effective_tdee is not None:
            overall_status = EnergyCalculationStatus.COMPLETE
            confidence = "low"
        elif act_tdee is None and user_activity_profile is not None:
            overall_status = EnergyCalculationStatus.INSUFFICIENT_ACTIVITY_MODEL
            confidence = "insufficient_data"
        else:
            overall_status = EnergyCalculationStatus.PARTIAL_REE_ONLY
            confidence = "insufficient_data"

        return EnergyEstimateResult(
            user_id=user_id,
            estimate_date=estimate_date,
            overall_status=overall_status,
            bmr_result=bmr_result,
            activity_result=activity_result,
            structured_activity_eval=structured_eval,
            inversion_result=inversion_result,
            filter_result=filter_result,
            activity_tdee_kcal=act_tdee,
            effective_tdee_kcal=effective_tdee,
            confidence_level=confidence,
            calculation_version="energy_engine_v2.5.2",
        )
