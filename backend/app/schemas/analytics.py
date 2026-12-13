"""Pydantic v2 schemas for Analytics: Weight, Nutrition, Workouts, Energy Estimation, and Recommendations."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Any

from pydantic import BaseModel, ConfigDict, Field, field_validator


# ==============================================================================
# Weight Analytics Schemas
# ==============================================================================


class WeightMeasurementResponse(BaseModel):
    """Canonical weight measurement response."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    log_date: date
    measured_at: datetime
    weight_kg: Decimal
    body_fat_percentage: Decimal | None = None
    source: str
    notes: str | None = None
    created_at: datetime
    updated_at: datetime


class WeightTrendPointResponse(BaseModel):
    """Single point in a weight trend chart showing raw and smoothed values."""

    date: date
    raw_weight_kg: Decimal
    smoothed_weight_kg: Decimal | None = None


class WeightTrendSummaryResponse(BaseModel):
    """Weight trend metrics, smoothed points, and goal alignment."""

    measurement_count: int
    latest_weight_kg: Decimal | None = None
    previous_weight_kg: Decimal | None = None
    change_from_previous_kg: Decimal | None = None
    period_change_kg: Decimal | None = None
    weekly_average_weight_kg: Decimal | None = None
    has_sufficient_data_for_trend: bool
    goal_comparison: str
    points: list[WeightTrendPointResponse]
    period_start_date: date | None = None
    period_end_date: date | None = None


class WeightAnalyticsListResponse(BaseModel):
    """Paginated weight measurement logs."""

    measurements: list[WeightMeasurementResponse]
    total_count: int
    limit: int
    offset: int


# ==============================================================================
# Nutrition Analytics Schemas
# ==============================================================================


class DailyNutritionAnalyticsPointResponse(BaseModel):
    """Daily calorie, macronutrient, and hydration intake point."""

    date: date
    has_confirmed_logs: bool
    confirmed_calories_kcal: Decimal | None = None
    protein_grams: Decimal | None = None
    carbs_grams: Decimal | None = None
    fat_grams: Decimal | None = None
    water_intake_ml: int = 0


class MealCategoryDistributionResponse(BaseModel):
    """Meal category breakdown of logging frequency and energy."""

    breakfast_count: int = 0
    breakfast_calories_kcal: Decimal = Decimal("0.0")
    lunch_count: int = 0
    lunch_calories_kcal: Decimal = Decimal("0.0")
    dinner_count: int = 0
    dinner_calories_kcal: Decimal = Decimal("0.0")
    snack_count: int = 0
    snack_calories_kcal: Decimal = Decimal("0.0")


class NutritionAnalyticsSummaryResponse(BaseModel):
    """Aggregated nutrition summary over an inclusive date range."""

    start_date: date
    end_date: date
    total_days_in_range: int
    logged_days_count: int
    logging_consistency_ratio: Decimal
    total_calories_kcal: Decimal
    average_daily_calories_kcal: Decimal | None = None
    total_protein_grams: Decimal
    average_daily_protein_grams: Decimal | None = None
    total_carbs_grams: Decimal
    average_daily_carbs_grams: Decimal | None = None
    total_fat_grams: Decimal
    average_daily_fat_grams: Decimal | None = None
    average_water_intake_ml: int
    confirmed_calorie_target_kcal: int | None = None
    target_adherence_percentage: Decimal | None = None
    meal_count: int
    meal_distribution: MealCategoryDistributionResponse
    daily_points: list[DailyNutritionAnalyticsPointResponse] = []


class WeeklyNutritionBucketResponse(BaseModel):
    """Single ISO calendar week nutrition aggregation."""

    week_label: str
    start_date: date
    end_date: date
    logged_days_count: int
    total_calories_kcal: Decimal
    average_daily_calories_kcal: Decimal | None = None
    average_daily_protein_grams: Decimal | None = None
    average_daily_carbs_grams: Decimal | None = None
    average_daily_fat_grams: Decimal | None = None


# ==============================================================================
# Workout Analytics Schemas
# ==============================================================================


class ExercisePerformanceEntryResponse(BaseModel):
    """Performance breakdown for an individual exercise over a date range."""

    exercise_id: uuid.UUID
    exercise_name_en: str
    exercise_name_tr: str
    primary_muscle_group: str
    sessions_count: int
    completed_sets_count: int
    max_weight_kg: Decimal
    peak_estimated_1rm_kg: Decimal | None = None
    total_volume_kg: Decimal


class WorkoutVolumeBreakdownResponse(BaseModel):
    """Daily or periodic volume point."""

    date: date
    completed_sets: int
    total_volume_kg: Decimal
    session_count: int


class WorkoutAnalyticsSummaryResponse(BaseModel):
    """Aggregated workout metrics and exercise distributions."""

    start_date: date
    end_date: date
    total_days_in_range: int
    completed_sessions_count: int
    weekly_frequency: Decimal
    total_duration_minutes: int
    total_completed_exercises: int
    total_completed_sets: int
    total_completed_reps: int
    total_volume_kg: Decimal
    personal_records_count: int
    weekly_distribution: dict[str, int] = {}
    exercises: list[ExercisePerformanceEntryResponse] = []


# ==============================================================================
# Energy Estimation Schemas
# ==============================================================================


class EnergyEvidenceResponse(BaseModel):
    """Supporting empirical evidence for adaptive energy expenditure."""

    period_start_date: date
    period_end_date: date
    observed_days: int
    logged_nutrition_days: int
    weight_measurements_count: int
    average_confirmed_intake_kcal: Decimal | None = None
    smoothed_weight_change_kg: Decimal
    data_completeness_ratio: Decimal
    missing_activity_data_detected: bool


class CalibrationStatusResponse(BaseModel):
    """Progress toward the mandatory 30-day adaptive calibration requirement."""

    initial_calibration_days_required: int = 30
    observed_days: int
    logged_nutrition_days: int
    weight_measurement_count: int
    is_calibration_complete: bool
    data_completeness_ratio: Decimal
    missing_activity_data_detected: bool
    status: str


class EnergyEstimateResponse(BaseModel):
    """Deterministic rough energy expenditure estimate combining BMR, activity, and adaptive feedback."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID | None = None
    user_id: uuid.UUID
    estimate_date: date
    bmr_kcal: int | None = None
    activity_tdee_kcal: int | None = None
    workout_expenditure_kcal: int | None = None
    adaptive_tdee_kcal: int | None = None
    effective_tdee_kcal: int | None = None
    confidence_level: str
    calculation_method_version: str
    calculation_status: str | None = None
    is_bmr_approximate: bool = False
    bmr_notes: str | None = None
    model_uncertainty_notes: str | None = None
    evidence: EnergyEvidenceResponse | None = None
    calibration_status: CalibrationStatusResponse
    created_at: datetime


class EnergyEstimateRequest(BaseModel):
    """Request payload to trigger energy estimation computation."""

    model_config = ConfigDict(extra="forbid")

    start_date: date | None = None
    end_date: date | None = None
    force_refresh: bool = False


# ==============================================================================
# Calorie Target Recommendation Schemas
# ==============================================================================


class CalorieTargetRecommendationResponse(BaseModel):
    """Proposed calorie target recommendation requiring explicit user approval."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    energy_estimate_id: uuid.UUID | None = None
    recommendation_signature: str
    generated_for_date: date
    current_calorie_target_kcal: int
    recommended_calorie_target_kcal: int
    delta_kcal: int
    recommended_protein_grams: int | None = None
    recommended_carbs_grams: int | None = None
    recommended_fat_grams: int | None = None
    confidence_level: str
    rationale_code: str
    status: str
    explanation_en: str
    explanation_tr: str
    responded_at: datetime | None = None
    created_at: datetime


class RecommendationDecisionResponse(BaseModel):
    """Response after accepting or dismissing a calorie target recommendation."""

    recommendation: CalorieTargetRecommendationResponse
    message: str
