"""Domain data models and enums for the CALORI Energy Engine."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date
from decimal import Decimal
from enum import Enum
from typing import Any
import uuid


class EnergySemantics(str, Enum):
    """Energy semantics distinguishing BMR, gross/net exercise, wearable active, and total energy."""
    BMR_REE = "bmr_ree"
    GROSS_EXERCISE = "gross_exercise"
    NET_EXERCISE = "net_exercise"
    WEARABLE_ACTIVE = "wearable_active"
    TOTAL_DAILY = "total_daily"
    UNKNOWN = "unknown"
    CONFIRMED_ZERO = "confirmed_zero"


class ActivityParameterApprovalStatus(str, Enum):
    """Approval lifecycle states for scientific activity model parameters."""
    CANDIDATE = "candidate"
    VALIDATED_FOR_IMPLEMENTATION = "validated_for_implementation"
    APPROVED_FOR_PRODUCTION = "approved_for_production"


class ActivityObservationState(str, Enum):
    """Tripartite daily activity observation classification.

    Per CALORI energy accounting rules:
    - Missing workout records do NOT establish confirmed rest.
    - Missing wearable data does NOT establish zero activity.
    - Missing data must never be inferred as unrecorded active.
    """
    CONFIRMED_REST = "confirmed_rest"
    ACTIVITY_RECORDED = "activity_recorded"
    UNKNOWN = "unknown"


class EnergyCalculationStatus(str, Enum):
    """Explicit calculation and evidence readiness states.

    Prevents fabricated values when demographic or activity inputs are incomplete.
    """
    COMPLETE = "complete"
    PARTIAL_REE_ONLY = "partial_ree_only"
    INSUFFICIENT_DEMOGRAPHICS = "insufficient_demographics"
    INSUFFICIENT_ACTIVITY_MODEL = "insufficient_activity_model"
    INSUFFICIENT_EVIDENCE = "insufficient_evidence"
    UNCALIBRATED = "uncalibrated"
    AGE_NOT_ELIGIBLE = "age_not_eligible"


@dataclass(frozen=True)
class BmrCalculationResult:
    """Explicit output of the BMR/REE calculation service."""
    bmr_kcal: int | None
    is_measured: bool = False
    is_approximate: bool = False
    formula_name: str = "mifflin_st_jeor"
    uncertainty_min_kcal: int = 0
    uncertainty_max_kcal: int = 0
    status: str = "success"
    missing_fields: tuple[str, ...] = ()
    notes: str | None = None


@dataclass(frozen=True)
class ActivityAccountingResult:
    """Explicit output of daily activity observation and energy accounting."""
    observation_state: ActivityObservationState
    source: str
    gross_energy_kcal: Decimal | None = None
    net_energy_kcal: Decimal | None = None
    is_net_available: bool = False
    energy_semantics: EnergySemantics = EnergySemantics.UNKNOWN
    step_count: int | None = None
    has_structured_profile: bool = False
    has_approved_energy_model: bool = False
    validation_errors: tuple[str, ...] = ()
    source_metadata: dict[str, Any] = field(default_factory=dict)
    notes: str | None = None


@dataclass(frozen=True)
class EmpiricalInversionResult:
    """Explicit output of empirical weight-trend and nutrition inversion."""
    status: str
    raw_tdee_kcal: int | None = None
    mean_intake_kcal: Decimal | None = None
    weight_change_kg: Decimal | None = None
    observation_days: int | None = None
    kappa_used: float | None = None
    error_reason: str | None = None


@dataclass(frozen=True)
class AdaptiveFilterResult:
    """Explicit output of discrete low-pass adaptive energy filtering."""
    status: str
    previous_smoothed_kcal: float | None = None
    new_smoothed_kcal: float | None = None
    raw_observation_kcal: float | None = None
    lambda_used: float | None = None
    state_held: bool = False
    notes: str | None = None


@dataclass(frozen=True)
class EnergyEstimateResult:
    """Consolidated orchestrator calculation package."""
    user_id: uuid.UUID
    estimate_date: date
    overall_status: EnergyCalculationStatus
    bmr_result: BmrCalculationResult
    activity_result: ActivityAccountingResult | None = None
    structured_activity_eval: Any | None = None
    inversion_result: EmpiricalInversionResult | None = None
    filter_result: AdaptiveFilterResult | None = None
    activity_tdee_kcal: int | None = None
    effective_tdee_kcal: int | None = None
    confidence_level: str = "insufficient_data"
    calculation_version: str = "energy_engine_v2.5.2"
