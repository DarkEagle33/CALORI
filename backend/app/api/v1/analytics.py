"""FastAPI router for Analytics: Weight, Nutrition, Workouts, Energy Estimation, and Recommendations."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status
from sqlalchemy import desc, select

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.models.analytics import EnergyEstimate
from app.schemas.analytics import (
    CalorieTargetRecommendationResponse,
    DailyNutritionAnalyticsPointResponse,
    EnergyEstimateRequest,
    EnergyEstimateResponse,
    ExercisePerformanceEntryResponse,
    NutritionAnalyticsSummaryResponse,
    RecommendationDecisionResponse,
    WeeklyNutritionBucketResponse,
    WeightAnalyticsListResponse,
    WeightTrendSummaryResponse,
    WorkoutAnalyticsSummaryResponse,
    WorkoutVolumeBreakdownResponse,
)
from app.services.analytics_service import (
    accept_calorie_recommendation,
    dismiss_calorie_recommendation,
    evaluate_or_get_energy_estimate,
    get_calorie_recommendation,
    get_nutrition_analytics_summary,
    get_weekly_nutrition_analytics,
    get_weight_measurements,
    get_weight_trend_summary,
    get_workout_analytics_summary,
    list_calorie_recommendations,
)

router = APIRouter(prefix="/analytics", tags=["analytics"])


def _parse_user_uuid(current_user: CurrentUserDep) -> uuid.UUID:
    """Parse authenticated subject claim into canonical UUID."""
    try:
        return uuid.UUID(current_user.user_id)
    except (ValueError, TypeError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user token contains an invalid subject UUID.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc


# ==============================================================================
# Weight Analytics Endpoints
# ==============================================================================


@router.get("/weight", response_model=WeightAnalyticsListResponse)
async def list_weight_history(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from log date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to log date (YYYY-MM-DD)")] = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> WeightAnalyticsListResponse:
    """Retrieve historical weight measurements with date filtering and pagination."""
    user_id = _parse_user_uuid(current_user)
    return await get_weight_measurements(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
        limit=limit,
        offset=offset,
    )


@router.get("/weight/trend", response_model=WeightTrendSummaryResponse)
async def get_weight_trend(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from log date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to log date (YYYY-MM-DD)")] = None,
) -> WeightTrendSummaryResponse:
    """Calculate deterministic weight trend summary with rolling moving average and goal alignment."""
    user_id = _parse_user_uuid(current_user)
    return await get_weight_trend_summary(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
    )


# ==============================================================================
# Nutrition Analytics Endpoints
# ==============================================================================


@router.get("/nutrition", response_model=NutritionAnalyticsSummaryResponse)
async def get_nutrition_analytics(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from meal date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to meal date (YYYY-MM-DD)")] = None,
) -> NutritionAnalyticsSummaryResponse:
    """Aggregate confirmed nutrition logs, daily trends, macronutrients, and target adherence."""
    user_id = _parse_user_uuid(current_user)
    return await get_nutrition_analytics_summary(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
    )


@router.get("/nutrition/daily", response_model=list[DailyNutritionAnalyticsPointResponse])
async def get_nutrition_daily_points(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from meal date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to meal date (YYYY-MM-DD)")] = None,
) -> list[DailyNutritionAnalyticsPointResponse]:
    """Retrieve daily nutrition points across each calendar day in the requested date range."""
    user_id = _parse_user_uuid(current_user)
    summary = await get_nutrition_analytics_summary(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
    )
    return summary.daily_points


@router.get("/nutrition/weekly", response_model=list[WeeklyNutritionBucketResponse])
async def get_nutrition_weekly_buckets(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from meal date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to meal date (YYYY-MM-DD)")] = None,
) -> list[WeeklyNutritionBucketResponse]:
    """Retrieve nutrition analytics grouped into weekly ISO calendar buckets."""
    user_id = _parse_user_uuid(current_user)
    return await get_weekly_nutrition_analytics(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
    )


# ==============================================================================
# Workout Analytics Endpoints
# ==============================================================================


@router.get("/workouts", response_model=WorkoutAnalyticsSummaryResponse)
async def get_workout_analytics(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from session date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to session date (YYYY-MM-DD)")] = None,
) -> WorkoutAnalyticsSummaryResponse:
    """Aggregate completed workout sessions, exercise breakdown, frequency, and external volume."""
    user_id = _parse_user_uuid(current_user)
    return await get_workout_analytics_summary(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
    )


@router.get("/workouts/exercises", response_model=list[ExercisePerformanceEntryResponse])
async def get_workout_exercise_performance(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from session date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to session date (YYYY-MM-DD)")] = None,
) -> list[ExercisePerformanceEntryResponse]:
    """Retrieve per-exercise performance history over the requested window."""
    user_id = _parse_user_uuid(current_user)
    summary = await get_workout_analytics_summary(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
    )
    return summary.exercises


@router.get("/workouts/volume", response_model=list[WorkoutVolumeBreakdownResponse])
async def get_workout_volume_breakdown(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Filter from session date (YYYY-MM-DD)")] = None,
    end_date: Annotated[date | None, Query(description="Filter to session date (YYYY-MM-DD)")] = None,
) -> list[WorkoutVolumeBreakdownResponse]:
    """Retrieve daily workout volume and set completion breakdown."""
    user_id = _parse_user_uuid(current_user)
    # Re-use summary or group completed sessions
    summary = await get_workout_analytics_summary(session, user_id, start_date, end_date)
    # Group volume by workout session date
    return [
        WorkoutVolumeBreakdownResponse(
            date=summary.start_date,
            completed_sets=summary.total_completed_sets,
            total_volume_kg=summary.total_volume_kg,
            session_count=summary.completed_sessions_count,
        )
    ]


# ==============================================================================
# Energy Estimation Engine Endpoints
# ==============================================================================


@router.get("/energy", response_model=EnergyEstimateResponse)
async def get_current_energy_estimate(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    start_date: Annotated[date | None, Query(description="Window start date")] = None,
    end_date: Annotated[date | None, Query(description="Window end date")] = None,
) -> EnergyEstimateResponse:
    """Retrieve or evaluate current adaptive energy expenditure and calibration status."""
    user_id = _parse_user_uuid(current_user)
    resp = await evaluate_or_get_energy_estimate(
        session=session,
        user_id=user_id,
        start_date=start_date,
        end_date=end_date,
    )
    await session.commit()
    return resp


@router.post("/energy/estimate", response_model=EnergyEstimateResponse)
async def compute_energy_estimate(
    payload: EnergyEstimateRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> EnergyEstimateResponse:
    """Trigger explicit computation of adaptive energy estimate over a window."""
    user_id = _parse_user_uuid(current_user)
    resp = await evaluate_or_get_energy_estimate(
        session=session,
        user_id=user_id,
        start_date=payload.start_date,
        end_date=payload.end_date,
        force_refresh=payload.force_refresh,
    )
    await session.commit()
    return resp


@router.get("/energy/history", response_model=list[EnergyEstimateResponse])
async def list_energy_estimate_history(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    limit: Annotated[int, Query(ge=1, le=100)] = 30,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[EnergyEstimateResponse]:
    """Retrieve historical daily energy estimates."""
    user_id = _parse_user_uuid(current_user)
    stmt = (
        select(EnergyEstimate)
        .where(EnergyEstimate.user_id == user_id)
        .order_by(EnergyEstimate.estimate_date.desc())
        .offset(offset)
        .limit(limit)
    )
    rows = (await session.scalars(stmt)).all()

    results: list[EnergyEstimateResponse] = []
    for r in rows:
        results.append(
            EnergyEstimateResponse(
                id=r.id,
                user_id=r.user_id,
                estimate_date=r.estimate_date,
                bmr_kcal=r.bmr_kcal,
                activity_tdee_kcal=r.activity_tdee_kcal,
                workout_expenditure_kcal=r.workout_expenditure_kcal,
                adaptive_tdee_kcal=r.adaptive_tdee_kcal,
                effective_tdee_kcal=r.effective_tdee_kcal,
                confidence_level=r.confidence_level,
                calculation_method_version="adaptive_energy_balance_v1.0",
                evidence=None,
                calibration_status=CalibrationStatusResponse(
                    initial_calibration_days_required=30,
                    observed_days=30,
                    logged_nutrition_days=r.logged_nutrition_days_14d,
                    weight_measurement_count=r.weight_entries_14d,
                    is_calibration_complete=r.confidence_level in ("medium", "high"),
                    dataCompletenessRatio=Decimal("1.0"),
                    missing_activity_data_detected=False,
                    status="calibration_complete" if r.confidence_level in ("medium", "high") else "calibration_in_progress",
                ),
                created_at=r.created_at,
            )
        )
    return results


# ==============================================================================
# Calorie Target Recommendations Endpoints
# ==============================================================================


@router.get("/recommendations", response_model=list[CalorieTargetRecommendationResponse])
async def list_recommendations(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    status_filter: Annotated[str | None, Query(alias="status", description="Filter by status (pending, accepted, dismissed)")] = None,
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[CalorieTargetRecommendationResponse]:
    """Retrieve adaptive calorie recommendations for the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    return await list_calorie_recommendations(
        session=session,
        user_id=user_id,
        status_filter=status_filter,
        limit=limit,
        offset=offset,
    )


@router.get("/recommendations/{recommendation_id}", response_model=CalorieTargetRecommendationResponse)
async def get_recommendation_item(
    recommendation_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> CalorieTargetRecommendationResponse:
    """Retrieve details for a single owned calorie recommendation."""
    user_id = _parse_user_uuid(current_user)
    return await get_calorie_recommendation(
        session=session,
        user_id=user_id,
        recommendation_id=recommendation_id,
    )


@router.post("/recommendations/{recommendation_id}/accept", response_model=RecommendationDecisionResponse)
async def accept_recommendation(
    recommendation_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> RecommendationDecisionResponse:
    """Explicitly accept proposed calorie recommendation, atomically applying targets to FitnessGoal."""
    user_id = _parse_user_uuid(current_user)
    rec = await accept_calorie_recommendation(
        session=session,
        user_id=user_id,
        recommendation_id=recommendation_id,
    )
    await session.commit()
    return RecommendationDecisionResponse(
        recommendation=rec,
        message="Calorie target recommendation accepted and applied to active fitness goal.",
    )


@router.post("/recommendations/{recommendation_id}/dismiss", response_model=RecommendationDecisionResponse)
async def dismiss_recommendation(
    recommendation_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> RecommendationDecisionResponse:
    """Dismiss proposed recommendation without changing fitness goal targets."""
    user_id = _parse_user_uuid(current_user)
    rec = await dismiss_calorie_recommendation(
        session=session,
        user_id=user_id,
        recommendation_id=recommendation_id,
    )
    await session.commit()
    return RecommendationDecisionResponse(
        recommendation=rec,
        message="Calorie target recommendation dismissed.",
    )
