"""Service layer for Analytics: Weight Trends, Nutrition, Workouts, Energy Estimation, and Recommendations."""

from __future__ import annotations

import uuid
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
from typing import Any

from fastapi import HTTPException, status
from sqlalchemy import and_, desc, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.analytics import (
    CalorieTargetRecommendation,
    EnergyCalculationSnapshot,
    EnergyEstimate,
    WeightMeasurement,
)
from app.models.activity import DailyActivityLog, UserActivityProfile
from app.models.base import utc_now
from app.models.nutrition import MealEntry, NutritionDay
from app.models.user_profile import BodyMeasurement, FitnessGoal, UserProfile
from app.models.workout import WorkoutSession, WorkoutSessionExercise, WorkoutSet
from app.services.energy import (
    ActivityAccountant,
    ActivityObservationState,
    BmrCalculator,
    EnergyCalculationStatus,
    EnergyEstimateOrchestrator,
)
from app.schemas.analytics import (
    CalibrationStatusResponse,
    CalorieTargetRecommendationResponse,
    DailyNutritionAnalyticsPointResponse,
    EnergyEstimateResponse,
    EnergyEvidenceResponse,
    ExercisePerformanceEntryResponse,
    MealCategoryDistributionResponse,
    NutritionAnalyticsSummaryResponse,
    WeeklyNutritionBucketResponse,
    WeightAnalyticsListResponse,
    WeightMeasurementResponse,
    WeightTrendPointResponse,
    WeightTrendSummaryResponse,
    WorkoutAnalyticsSummaryResponse,
    WorkoutVolumeBreakdownResponse,
)
from app.services.profile_service import get_or_create_fitness_goal, get_or_create_profile
from app.services.workout_service import (
    calculate_estimated_1rm,
    calculate_set_volume,
    calculate_user_personal_records,
    is_valid_completed_set,
)


# ==============================================================================
# Helper Functions: Date Range & Trend Math
# ==============================================================================


def validate_date_range(start_date: date | None, end_date: date | None) -> tuple[date, date]:
    """Validate date range ensuring start_date <= end_date. Defaults to last 30 days."""
    today = utc_now().date()
    eff_end = end_date or today
    eff_start = start_date or (eff_end - timedelta(days=29))

    if eff_start > eff_end:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="start_date cannot be later than end_date.",
        )
    return eff_start, eff_end


def round_metric(val: float | Decimal) -> Decimal:
    """Round a metric to 1 decimal place."""
    return Decimal(str(val)).quantize(Decimal("0.1"))


# ==============================================================================
# Weight Analytics Services
# ==============================================================================


async def get_weight_measurements(
    session: AsyncSession,
    user_id: uuid.UUID,
    start_date: date | None = None,
    end_date: date | None = None,
    limit: int = 50,
    offset: int = 0,
) -> WeightAnalyticsListResponse:
    """Retrieve historical weight measurements with date filtering and pagination."""
    stmt = select(WeightMeasurement).where(WeightMeasurement.user_id == user_id)

    if start_date:
        stmt = stmt.where(WeightMeasurement.log_date >= start_date)
    if end_date:
        stmt = stmt.where(WeightMeasurement.log_date <= end_date)

    count_stmt = select(func.count()).select_from(stmt.subquery())
    total_count = (await session.scalar(count_stmt)) or 0

    stmt = stmt.order_by(WeightMeasurement.log_date.desc(), WeightMeasurement.measured_at.desc()).offset(offset).limit(limit)
    rows = (await session.scalars(stmt)).all()

    items = [WeightMeasurementResponse.model_validate(r) for r in rows]
    return WeightAnalyticsListResponse(
        measurements=items,
        total_count=total_count,
        limit=limit,
        offset=offset,
    )


async def get_weight_trend_summary(
    session: AsyncSession,
    user_id: uuid.UUID,
    start_date: date | None = None,
    end_date: date | None = None,
) -> WeightTrendSummaryResponse:
    """Calculate deterministic weight trend summary with rolling moving average and goal alignment."""
    eff_start, eff_end = validate_date_range(start_date, end_date)

    # Fetch all measurements in the window ordered chronologically
    stmt = (
        select(WeightMeasurement)
        .where(
            WeightMeasurement.user_id == user_id,
            WeightMeasurement.log_date >= eff_start,
            WeightMeasurement.log_date <= eff_end,
        )
        .order_by(WeightMeasurement.log_date.asc())
    )
    rows = list((await session.scalars(stmt)).all())

    # Fetch user's active fitness goal for alignment evaluation
    goal = await get_or_create_fitness_goal(session, user_id)
    primary_goal = goal.primary_goal
    target_weight = goal.target_weight_kg

    if not rows:
        return WeightTrendSummaryResponse(
            measurement_count=0,
            has_sufficient_data_for_trend=False,
            goal_comparison="insufficient_data",
            points=[],
            period_start_date=eff_start,
            period_end_date=eff_end,
        )

    count = len(rows)
    has_sufficient = count >= 3
    latest = rows[-1]
    previous = rows[-2] if count >= 2 else None

    change_from_prev = (latest.weight_kg - previous.weight_kg).quantize(Decimal("0.1")) if previous else None
    period_change = (latest.weight_kg - rows[0].weight_kg).quantize(Decimal("0.1")) if count >= 2 else None

    weekly_avg: Decimal | None = None
    if has_sufficient:
        recent_window = rows if count <= 7 else rows[-7:]
        weekly_avg = (sum((r.weight_kg for r in recent_window), Decimal("0.0")) / Decimal(len(recent_window))).quantize(Decimal("0.1"))

    # Compute smoothed moving average points (3-point trailing rolling mean)
    points: list[WeightTrendPointResponse] = []
    for i, r in enumerate(rows):
        smoothed: Decimal | None = None
        if has_sufficient:
            start_idx = max(0, i - 2)
            window = rows[start_idx : i + 1]
            smoothed = (sum((w.weight_kg for w in window), Decimal("0.0")) / Decimal(len(window))).quantize(Decimal("0.1"))

        points.append(
            WeightTrendPointResponse(
                date=r.log_date,
                raw_weight_kg=r.weight_kg,
                smoothed_weight_kg=smoothed,
            )
        )

    # Evaluate goal alignment
    goal_comparison = "insufficient_data"
    if has_sufficient and points:
        first_smoothed = points[0].smoothed_weight_kg or points[0].raw_weight_kg
        last_smoothed = points[-1].smoothed_weight_kg or points[-1].raw_weight_kg
        smoothed_delta = last_smoothed - first_smoothed

        normal_variance = Decimal("0.25")
        if abs(smoothed_delta) <= normal_variance:
            if primary_goal in ("maintain_weight", "improve_general_fitness"):
                goal_comparison = "aligned_with_goal"
            else:
                goal_comparison = "stable_variance"
        elif primary_goal == "lose_weight":
            goal_comparison = "aligned_with_goal" if smoothed_delta < -normal_variance else "diverging_from_goal"
        elif primary_goal in ("gain_weight", "build_muscle"):
            goal_comparison = "aligned_with_goal" if smoothed_delta > normal_variance else "diverging_from_goal"
        elif primary_goal in ("maintain_weight", "improve_general_fitness"):
            goal_comparison = "aligned_with_goal" if abs(smoothed_delta) <= Decimal("0.50") else "diverging_from_goal"
        elif target_weight is not None:
            moving_toward = (target_weight < first_smoothed and smoothed_delta < 0) or (target_weight > first_smoothed and smoothed_delta > 0)
            goal_comparison = "aligned_with_goal" if moving_toward else "diverging_from_goal"
        else:
            goal_comparison = "stable_variance"

    return WeightTrendSummaryResponse(
        measurement_count=count,
        latest_weight_kg=latest.weight_kg,
        previous_weight_kg=previous.weight_kg if previous else None,
        change_from_previous_kg=change_from_prev,
        period_change_kg=period_change,
        weekly_average_weight_kg=weekly_avg,
        has_sufficient_data_for_trend=has_sufficient,
        goal_comparison=goal_comparison,
        points=points,
        period_start_date=eff_start,
        period_end_date=eff_end,
    )


# ==============================================================================
# Nutrition Analytics Services
# ==============================================================================


async def get_nutrition_analytics_summary(
    session: AsyncSession,
    user_id: uuid.UUID,
    start_date: date | None = None,
    end_date: date | None = None,
) -> NutritionAnalyticsSummaryResponse:
    """Aggregate confirmed nutrition logs, daily trends, macronutrients, and target adherence."""
    eff_start, eff_end = validate_date_range(start_date, end_date)
    total_days = (eff_end - eff_start).days + 1

    # Query meal entries joined with nutrition days in date range
    stmt = (
        select(MealEntry, NutritionDay.log_date)
        .join(NutritionDay, MealEntry.nutrition_day_id == NutritionDay.id)
        .where(
            MealEntry.user_id == user_id,
            NutritionDay.log_date >= eff_start,
            NutritionDay.log_date <= eff_end,
        )
        .order_by(NutritionDay.log_date.asc(), MealEntry.logged_at.asc())
    )
    meal_rows = list((await session.execute(stmt)).all())

    # Query nutrition days for hydration in date range
    hyd_stmt = select(NutritionDay).where(
        NutritionDay.user_id == user_id,
        NutritionDay.log_date >= eff_start,
        NutritionDay.log_date <= eff_end,
    )
    nutrition_days = list((await session.scalars(hyd_stmt)).all())
    hydration_map = {nd.log_date: nd.water_ml for nd in nutrition_days}

    # Group meals by date
    daily_meals_map: dict[date, list[MealEntry]] = {}
    for m, m_date in meal_rows:
        daily_meals_map.setdefault(m_date, []).append(m)

    logged_days_count = len(daily_meals_map)
    consistency_ratio = (Decimal(logged_days_count) / Decimal(total_days)).quantize(Decimal("0.01")) if total_days > 0 else Decimal("0.0")

    total_cals = Decimal("0.0")
    total_protein = Decimal("0.0")
    total_carbs = Decimal("0.0")
    total_fat = Decimal("0.0")

    dist = MealCategoryDistributionResponse()

    for m, _ in meal_rows:
        cals = Decimal(str(m.calories_kcal_snapshot or 0))
        prot = Decimal(str(m.protein_grams_snapshot or 0))
        carb = Decimal(str(m.carbs_grams_snapshot or 0))
        fat = Decimal(str(m.fat_grams_snapshot or 0))

        total_cals += cals
        total_protein += prot
        total_carbs += carb
        total_fat += fat

        if m.meal_type == "breakfast":
            dist.breakfast_count += 1
            dist.breakfast_calories_kcal += cals
        elif m.meal_type == "lunch":
            dist.lunch_count += 1
            dist.lunch_calories_kcal += cals
        elif m.meal_type == "dinner":
            dist.dinner_count += 1
            dist.dinner_calories_kcal += cals
        elif m.meal_type in ("snack", "snacks"):
            dist.snack_count += 1
            dist.snack_calories_kcal += cals

    # Average daily metrics use logged_days_count as denominator (missing days excluded!)
    avg_cals: Decimal | None = None
    avg_protein: Decimal | None = None
    avg_carbs: Decimal | None = None
    avg_fat: Decimal | None = None

    if logged_days_count > 0:
        d_count = Decimal(logged_days_count)
        avg_cals = (total_cals / d_count).quantize(Decimal("0.1"))
        avg_protein = (total_protein / d_count).quantize(Decimal("0.1"))
        avg_carbs = (total_carbs / d_count).quantize(Decimal("0.1"))
        avg_fat = (total_fat / d_count).quantize(Decimal("0.1"))

    total_water = sum(hydration_map.values())
    avg_water = total_water // total_days if total_days > 0 else 0

    # Build daily points across every calendar date in range
    points: list[DailyNutritionAnalyticsPointResponse] = []
    adherent_days = 0

    # Fetch user calorie target
    goal = await get_or_create_fitness_goal(session, user_id)
    target_cals = goal.daily_calorie_target_kcal if goal.targets_status in ("user_set", "recommendation_accepted") else None

    curr_date = eff_start
    while curr_date <= eff_end:
        day_meals = daily_meals_map.get(curr_date)
        has_logs = day_meals is not None and len(day_meals) > 0

        day_cals: Decimal | None = None
        day_prot: Decimal | None = None
        day_carb: Decimal | None = None
        day_fat: Decimal | None = None

        if has_logs:
            day_cals = sum((Decimal(str(m.calories_kcal_snapshot or 0)) for m in day_meals), Decimal("0.0")).quantize(Decimal("0.1"))
            day_prot = sum((Decimal(str(m.protein_grams_snapshot or 0)) for m in day_meals), Decimal("0.0")).quantize(Decimal("0.1"))
            day_carb = sum((Decimal(str(m.carbs_grams_snapshot or 0)) for m in day_meals), Decimal("0.0")).quantize(Decimal("0.1"))
            day_fat = sum((Decimal(str(m.fat_grams_snapshot or 0)) for m in day_meals), Decimal("0.0")).quantize(Decimal("0.1"))

            # Check adherence (within ±10% of confirmed target)
            if target_cals is not None and target_cals > 0:
                lower = Decimal(target_cals) * Decimal("0.90")
                upper = Decimal(target_cals) * Decimal("1.10")
                if lower <= day_cals <= upper:
                    adherent_days += 1

        points.append(
            DailyNutritionAnalyticsPointResponse(
                date=curr_date,
                has_confirmed_logs=has_logs,
                confirmed_calories_kcal=day_cals,
                protein_grams=day_prot,
                carbs_grams=day_carb,
                fat_grams=day_fat,
                water_intake_ml=hydration_map.get(curr_date, 0),
            )
        )
        curr_date += timedelta(days=1)

    target_adherence: Decimal | None = None
    if target_cals is not None and logged_days_count > 0:
        target_adherence = (Decimal(adherent_days) / Decimal(logged_days_count) * Decimal("100.0")).quantize(Decimal("0.1"))

    return NutritionAnalyticsSummaryResponse(
        start_date=eff_start,
        end_date=eff_end,
        total_days_in_range=total_days,
        logged_days_count=logged_days_count,
        logging_consistency_ratio=consistency_ratio,
        total_calories_kcal=total_cals.quantize(Decimal("0.1")),
        average_daily_calories_kcal=avg_cals,
        total_protein_grams=total_protein.quantize(Decimal("0.1")),
        average_daily_protein_grams=avg_protein,
        total_carbs_grams=total_carbs.quantize(Decimal("0.1")),
        average_daily_carbs_grams=avg_carbs,
        total_fat_grams=total_fat.quantize(Decimal("0.1")),
        average_daily_fat_grams=avg_fat,
        average_water_intake_ml=avg_water,
        confirmed_calorie_target_kcal=target_cals,
        target_adherence_percentage=target_adherence,
        meal_count=len(meal_rows),
        meal_distribution=dist,
        daily_points=points,
    )


async def get_weekly_nutrition_analytics(
    session: AsyncSession,
    user_id: uuid.UUID,
    start_date: date | None = None,
    end_date: date | None = None,
) -> list[WeeklyNutritionBucketResponse]:
    """Group nutrition metrics into weekly ISO calendar buckets."""
    eff_start, eff_end = validate_date_range(start_date, end_date)
    summary = await get_nutrition_analytics_summary(session, user_id, eff_start, eff_end)

    weeks_map: dict[str, list[DailyNutritionAnalyticsPointResponse]] = {}
    for p in summary.daily_points:
        year, week, _ = p.date.isocalendar()
        key = f"{year}-W{week:02d}"
        weeks_map.setdefault(key, []).append(p)

    buckets: list[WeeklyNutritionBucketResponse] = []
    for week_key, days in sorted(weeks_map.items()):
        logged_days = [d for d in days if d.has_confirmed_logs and d.confirmed_calories_kcal is not None]
        logged_count = len(logged_days)

        tot_cals = sum((d.confirmed_calories_kcal for d in logged_days), Decimal("0.0"))
        tot_prot = sum((d.protein_grams for d in logged_days if d.protein_grams), Decimal("0.0"))
        tot_carb = sum((d.carbs_grams for d in logged_days if d.carbs_grams), Decimal("0.0"))
        tot_fat = sum((d.fat_grams for d in logged_days if d.fat_grams), Decimal("0.0"))

        avg_cals = (tot_cals / Decimal(logged_count)).quantize(Decimal("0.1")) if logged_count > 0 else None
        avg_prot = (tot_prot / Decimal(logged_count)).quantize(Decimal("0.1")) if logged_count > 0 else None
        avg_carb = (tot_carb / Decimal(logged_count)).quantize(Decimal("0.1")) if logged_count > 0 else None
        avg_fat = (tot_fat / Decimal(logged_count)).quantize(Decimal("0.1")) if logged_count > 0 else None

        buckets.append(
            WeeklyNutritionBucketResponse(
                week_label=week_key,
                start_date=days[0].date,
                end_date=days[-1].date,
                logged_days_count=logged_count,
                total_calories_kcal=tot_cals.quantize(Decimal("0.1")),
                average_daily_calories_kcal=avg_cals,
                average_daily_protein_grams=avg_prot,
                average_daily_carbs_grams=avg_carb,
                average_daily_fat_grams=avg_fat,
            )
        )

    return buckets


# ==============================================================================
# Workout Analytics Services
# ==============================================================================


async def get_workout_analytics_summary(
    session: AsyncSession,
    user_id: uuid.UUID,
    start_date: date | None = None,
    end_date: date | None = None,
) -> WorkoutAnalyticsSummaryResponse:
    """Aggregate completed workout sessions, exercise performance history, and external volume."""
    eff_start, eff_end = validate_date_range(start_date, end_date)
    total_days = (eff_end - eff_start).days + 1
    start_dt = datetime.combine(eff_start, datetime.min.time()).replace(tzinfo=timezone.utc)
    end_dt = datetime.combine(eff_end, datetime.max.time()).replace(tzinfo=timezone.utc)

    # Query completed sessions in date range
    stmt = (
        select(WorkoutSession)
        .where(
            WorkoutSession.user_id == user_id,
            WorkoutSession.status == "completed",
            WorkoutSession.started_at >= start_dt,
            WorkoutSession.started_at <= end_dt,
        )
        .options(
            selectinload(WorkoutSession.session_exercises).selectinload(WorkoutSessionExercise.sets),
        )
        .order_by(WorkoutSession.started_at.asc())
    )
    sessions = list((await session.scalars(stmt)).all())

    completed_sessions_count = len(sessions)
    weekly_frequency = (Decimal(completed_sessions_count) / (Decimal(total_days) / Decimal("7.0"))).quantize(Decimal("0.1")) if total_days > 0 else Decimal("0.0")

    total_duration_sec = sum(s.active_duration_seconds for s in sessions)
    total_duration_minutes = total_duration_sec // 60

    total_sets = 0
    total_reps = 0
    total_vol = Decimal("0.0")
    unique_ex_ids = set()

    weekly_dist: dict[str, int] = {}
    exercise_perf_map: dict[uuid.UUID, dict[str, Any]] = {}

    for s in sessions:
        year, week, _ = s.started_at.date().isocalendar()
        w_key = f"{year}-W{week:02d}"
        weekly_dist[w_key] = weekly_dist.get(w_key, 0) + 1

        for ex in s.session_exercises:
            ex_id = ex.exercise_id or ex.id
            if ex_id not in exercise_perf_map:
                exercise_perf_map[ex_id] = {
                    "exercise_id": ex_id,
                    "exercise_name_en": ex.exercise_name_en_snapshot,
                    "exercise_name_tr": ex.exercise_name_tr_snapshot,
                    "primary_muscle_group": ex.primary_muscle_group_snapshot,
                    "sessions_count": 0,
                    "completed_sets_count": 0,
                    "max_weight_kg": Decimal("0.0"),
                    "peak_estimated_1rm_kg": None,
                    "total_volume_kg": Decimal("0.0"),
                }

            exercise_perf_map[ex_id]["sessions_count"] += 1

            for st in ex.sets:
                if is_valid_completed_set(st):
                    total_sets += 1
                    unique_ex_ids.add(ex_id)
                    exercise_perf_map[ex_id]["completed_sets_count"] += 1

                    if st.reps is not None:
                        total_reps += st.reps

                    set_vol = calculate_set_volume(st.weight_kg, st.reps, st.is_completed)
                    total_vol += set_vol
                    exercise_perf_map[ex_id]["total_volume_kg"] += set_vol

                    # Warmup sets are excluded from personal records and peak 1RM calculations
                    if st.set_type != "warmup":
                        if st.weight_kg is not None and st.weight_kg > exercise_perf_map[ex_id]["max_weight_kg"]:
                            exercise_perf_map[ex_id]["max_weight_kg"] = st.weight_kg

                        est_1rm = calculate_estimated_1rm(st.weight_kg, st.reps, st.is_completed)
                        if est_1rm is not None:
                            curr_peak = exercise_perf_map[ex_id]["peak_estimated_1rm_kg"]
                            if curr_peak is None or est_1rm > curr_peak:
                                exercise_perf_map[ex_id]["peak_estimated_1rm_kg"] = est_1rm

    # Query all-time PRs for user
    prs = await calculate_user_personal_records(session, user_id)
    # Count PRs achieved during this date range
    range_prs = [p for p in prs if eff_start <= p.achieved_date <= eff_end]

    ex_entries = [
        ExercisePerformanceEntryResponse(
            exercise_id=d["exercise_id"],
            exercise_name_en=d["exercise_name_en"],
            exercise_name_tr=d["exercise_name_tr"],
            primary_muscle_group=d["primary_muscle_group"],
            sessions_count=d["sessions_count"],
            completed_sets_count=d["completed_sets_count"],
            max_weight_kg=d["max_weight_kg"],
            peak_estimated_1rm_kg=d["peak_estimated_1rm_kg"],
            total_volume_kg=d["total_volume_kg"].quantize(Decimal("0.1")),
        )
        for d in sorted(exercise_perf_map.values(), key=lambda x: x["exercise_name_en"])
    ]

    return WorkoutAnalyticsSummaryResponse(
        start_date=eff_start,
        end_date=eff_end,
        total_days_in_range=total_days,
        completed_sessions_count=completed_sessions_count,
        weekly_frequency=weekly_frequency,
        total_duration_minutes=total_duration_minutes,
        total_completed_exercises=len(unique_ex_ids),
        total_completed_sets=total_sets,
        total_completed_reps=total_reps,
        total_volume_kg=total_vol.quantize(Decimal("0.1")),
        personal_records_count=len(range_prs),
        weekly_distribution=weekly_dist,
        exercises=ex_entries,
    )


# ==============================================================================
# Energy Estimation Engine
# ==============================================================================


def calculate_mifflin_st_jeor_bmr(
    weight_kg: Decimal | float | None,
    height_cm: Decimal | float | None,
    age_years: int | None,
    biological_sex: str | None,
    allow_unspecified_approximation: bool = True,
) -> tuple[int | None, bool, str]:
    """Calculate Basal Metabolic Rate using the Mifflin-St Jeor formula (1990).

    Formula:
        BMR = 10 * weight(kg) + 6.25 * height(cm) - 5 * age(years) + s

    Validated scientific coefficients (Mifflin et al., 1990):
        - Male: s = +5 kcal/day
        - Female: s = -161 kcal/day

    Requirements & Assumptions:
        - When essential anthropometric inputs (weight, height, age) are missing or non-positive,
          BMR is returned as None (unavailable). No phantom averages (e.g. 70kg, 175cm, 30y)
          are fabricated.
        - When biological_sex is None or 'unspecified', Mifflin-St Jeor does not define a
          validated ungendered coefficient. If allow_unspecified_approximation is True, an
          approximate sex-neutral midpoint of s = -78 kcal/day is computed and explicitly
          labeled with is_approximate=True. If allow_unspecified_approximation is False,
          BMR is returned as None.
    """
    if weight_kg is None or float(weight_kg) <= 0:
        return None, False, "Weight measurement is missing or non-positive; BMR is unavailable."
    if height_cm is None or float(height_cm) <= 0:
        return None, False, "Height measurement is missing or non-positive; BMR is unavailable."
    if age_years is None or age_years <= 0:
        return None, False, "Birth year / age is missing or non-positive; BMR is unavailable."

    w = float(weight_kg)
    h = float(height_cm)
    a = int(age_years)
    base = 10.0 * w + 6.25 * h - 5.0 * a

    if biological_sex == "male":
        bmr = base + 5.0
        return int(max(500, min(6000, round(bmr)))), False, "Standard Mifflin-St Jeor (1990) for male (s = +5 kcal/day)."
    elif biological_sex == "female":
        bmr = base - 161.0
        return int(max(500, min(6000, round(bmr)))), False, "Standard Mifflin-St Jeor (1990) for female (s = -161 kcal/day)."
    elif allow_unspecified_approximation:
        bmr = base - 78.0
        return (
            int(max(500, min(6000, round(bmr)))),
            True,
            "Approximation based on sex-neutral midpoint (-78 kcal/day); Mifflin-St Jeor does not define a validated ungendered coefficient.",
        )
    else:
        return None, False, "Biological sex is unspecified; standard Mifflin-St Jeor formula requires biological sex."


def get_activity_multiplier(activity_level: str | None) -> float | None:
    """Return standard physical activity level multiplier, or None if unspecified."""
    if not activity_level:
        return None
    multipliers = {
        "sedentary": 1.2,
        "lightly_active": 1.375,
        "moderately_active": 1.55,
        "very_active": 1.725,
        "extremely_active": 1.9,
    }
    return multipliers.get(activity_level)


async def evaluate_or_get_energy_estimate(
    session: AsyncSession,
    user_id: uuid.UUID,
    start_date: date | None = None,
    end_date: date | None = None,
    force_refresh: bool = False,
    kappa: float | None = None,
    lambda_param: float | None = None,
    explicit_rest_dates: set[date] | None = None,
) -> EnergyEstimateResponse:
    """Evaluate empirical energy balance, calibration status, and adaptive TDEE.

    Enforces CALORI scientific evidence policies:
    - Minimum 7 observed days, 5 logged nutrition days, and 3 weight check-ins for preliminary estimate.
    - Initial 30-day calibration period required before generating full adaptive calorie recommendations.
    - Missing logging days are never averaged as zero intake (returns null when no nutrition logged).
    - Exercise calories are not double-counted on top of observed weight-intake balance.
    - Confirmed rest is distinct from missing activity data.
    - Delegates core calculations directly to EnergyEstimateOrchestrator without duplicate inline math.
    - Isolates legacy activity_level multiplier path; new structured profiles never use legacy multipliers.
    """
    profile = await get_or_create_profile(session, user_id)
    goal = await get_or_create_fitness_goal(session, user_id)

    eff_end = end_date or utc_now().date()
    eff_start = start_date or (eff_end - timedelta(days=29))
    observed_days = (eff_end - eff_start).days + 1
    safe_observed = max(1, observed_days)

    # 1. Query nutrition intake and completeness statuses in window
    nd_stmt = select(NutritionDay).where(
        NutritionDay.user_id == user_id,
        NutritionDay.log_date >= eff_start,
        NutritionDay.log_date <= eff_end,
    )
    nutrition_day_rows = list((await session.scalars(nd_stmt)).all())

    nut_stmt = (
        select(MealEntry, NutritionDay.log_date)
        .join(NutritionDay, MealEntry.nutrition_day_id == NutritionDay.id)
        .where(
            MealEntry.user_id == user_id,
            NutritionDay.log_date >= eff_start,
            NutritionDay.log_date <= eff_end,
        )
    )
    meal_rows = list((await session.execute(nut_stmt)).all())

    daily_meals: dict[date, list[MealEntry]] = {}
    for m, m_date in meal_rows:
        daily_meals.setdefault(m_date, []).append(m)

    # Days with confirmed intake (Phase 2.4 Calibration Protection):
    # - 'completed' days: complete intake observations, sum of logged meal entries
    # - 'confirmed_zero' days: explicitly declared fasting / zero-intake observations (0.0 kcal)
    # - 'partial' and 'no_records' days are strictly excluded from calibration intake
    confirmed_days_cals: dict[date, Decimal] = {}
    for nd in nutrition_day_rows:
        if nd.logging_status == "completed":
            meals = daily_meals.get(nd.log_date, [])
            day_cals = sum((Decimal(str(m.calories_kcal_snapshot or 0)) for m in meals), Decimal("0.0"))
            confirmed_days_cals[nd.log_date] = day_cals
        elif nd.logging_status == "confirmed_zero":
            confirmed_days_cals[nd.log_date] = Decimal("0.0")

    logged_nutrition_days = len(confirmed_days_cals)
    tot_cals = sum(confirmed_days_cals.values(), Decimal("0.0"))
    avg_confirmed_intake: Decimal | None = None
    if logged_nutrition_days > 0:
        avg_confirmed_intake = (tot_cals / Decimal(logged_nutrition_days)).quantize(Decimal("0.1"))

    # 2. Query weight measurements and calculate trend
    trend_summary = await get_weight_trend_summary(session, user_id, eff_start, eff_end)
    weight_count = trend_summary.measurement_count

    # Data completeness ratio (nutrition logging adherence)
    completeness = (Decimal(logged_nutrition_days) / Decimal(safe_observed)).quantize(Decimal("0.01"))

    # 3. Query workout sessions & daily activity logs in window
    wo_start_dt = datetime.combine(eff_start, datetime.min.time()).replace(tzinfo=timezone.utc)
    wo_end_dt = datetime.combine(eff_end, datetime.max.time()).replace(tzinfo=timezone.utc)
    wo_stmt = select(WorkoutSession).where(
        WorkoutSession.user_id == user_id,
        WorkoutSession.status == "completed",
        WorkoutSession.started_at >= wo_start_dt,
        WorkoutSession.started_at <= wo_end_dt,
    )
    workout_sessions = list((await session.scalars(wo_stmt)).all())

    act_stmt = select(DailyActivityLog).where(
        DailyActivityLog.user_id == user_id,
        DailyActivityLog.log_date >= eff_start,
        DailyActivityLog.log_date <= eff_end,
        DailyActivityLog.dedup_status != "duplicate",
        DailyActivityLog.source_deleted_at.is_(None),
    )
    daily_activity_logs = list((await session.scalars(act_stmt)).all())

    act_prof_stmt = (
        select(UserActivityProfile)
        .options(selectinload(UserActivityProfile.other_sports))
        .where(UserActivityProfile.user_id == user_id)
    )
    activity_profile = await session.scalar(act_prof_stmt)

    # 4. Activity accounting across window using ActivityAccountant
    # Missing activity data detected if ANY day in window has UNKNOWN observation state.
    # Confirmed rest is NOT missing activity.
    has_unknown_activity_day = False
    current_d = eff_start
    while current_d <= eff_end:
        is_rest = current_d in explicit_rest_dates if explicit_rest_dates else False
        day_obs = ActivityAccountant.evaluate_daily_observation(
            log_date=current_d,
            workout_sessions=workout_sessions,
            daily_logs=daily_activity_logs,
            user_activity_profile=activity_profile,
            explicit_rest_declared=is_rest,
        )
        if day_obs.observation_state == ActivityObservationState.UNKNOWN:
            has_unknown_activity_day = True
        current_d += timedelta(days=1)
    missing_activity = has_unknown_activity_day

    # Evaluate observation for estimate_date (eff_end)
    eff_end_is_rest = eff_end in explicit_rest_dates if explicit_rest_dates else False
    eff_end_obs = ActivityAccountant.evaluate_daily_observation(
        log_date=eff_end,
        workout_sessions=workout_sessions,
        daily_logs=daily_activity_logs,
        user_activity_profile=activity_profile,
        explicit_rest_declared=eff_end_is_rest,
    )
    workout_expenditure_kcal: int | None = None
    if eff_end_obs.observation_state == ActivityObservationState.CONFIRMED_REST:
        workout_expenditure_kcal = 0
    elif eff_end_obs.observation_state == ActivityObservationState.ACTIVITY_RECORDED:
        if eff_end_obs.net_energy_kcal is not None:
            workout_expenditure_kcal = int(round(eff_end_obs.net_energy_kcal))
        elif eff_end_obs.gross_energy_kcal is not None:
            workout_expenditure_kcal = int(round(eff_end_obs.gross_energy_kcal))
        else:
            workout_expenditure_kcal = None
    else:  # UNKNOWN
        workout_expenditure_kcal = None

    # 5. Calibration status
    is_calibration_complete = observed_days >= 30 and completeness >= Decimal("0.70") and weight_count >= 8
    calib_status_str = "calibration_complete" if is_calibration_complete else ("calibration_in_progress" if observed_days >= 7 and logged_nutrition_days >= 5 else "insufficient_data")

    calib_status = CalibrationStatusResponse(
        initial_calibration_days_required=30,
        observed_days=observed_days,
        logged_nutrition_days=logged_nutrition_days,
        weight_measurement_count=weight_count,
        is_calibration_complete=is_calibration_complete,
        data_completeness_ratio=completeness,
        missing_activity_data_detected=missing_activity,
        status=calib_status_str,
    )

    # 6. Fetch demographics for BMR
    curr_weight = trend_summary.latest_weight_kg
    if curr_weight is None:
        wm_stmt = (
            select(WeightMeasurement.weight_kg)
            .where(WeightMeasurement.user_id == user_id)
            .order_by(WeightMeasurement.measured_at.desc())
            .limit(1)
        )
        curr_weight = await session.scalar(wm_stmt)
    if curr_weight is None:
        bm_weight_stmt = (
            select(BodyMeasurement.weight_kg)
            .where(BodyMeasurement.user_id == user_id)
            .order_by(BodyMeasurement.measured_at.desc())
            .limit(1)
        )
        curr_weight = await session.scalar(bm_weight_stmt)

    bm_stmt = (
        select(BodyMeasurement.height_cm)
        .where(BodyMeasurement.user_id == user_id)
        .order_by(BodyMeasurement.measured_at.desc())
        .limit(1)
    )
    latest_height = await session.scalar(bm_stmt)

    # 7. Delegate to EnergyEstimateOrchestrator
    is_legacy = (goal.activity_level is not None and activity_profile is None)

    smoothed_delta_kg = Decimal("0.0")
    if trend_summary.points:
        first_smoothed = trend_summary.points[0].smoothed_weight_kg or trend_summary.points[0].raw_weight_kg
        last_smoothed = trend_summary.points[-1].smoothed_weight_kg or trend_summary.points[-1].raw_weight_kg
        smoothed_delta_kg = last_smoothed - first_smoothed

    # Determine empirical parameters:
    # Modern structured profiles: strictly require explicit parameter injection; no hardcoded defaults.
    # Legacy users: maintain isolated legacy empirical calculation when minimum evidence is met.
    has_min_evidence_for_inversion = (
        observed_days >= 7
        and logged_nutrition_days >= 5
        and weight_count >= 3
        and trend_summary.has_sufficient_data_for_trend
        and avg_confirmed_intake is not None
        and avg_confirmed_intake > Decimal("0.0")
    )

    # Inversion parameters: Under CALORI Phase 2.5 scientific policy, fixed 7700 kcal/kg
    # and lambda = 0.5 are unapproved for production. No implicit fallbacks are injected.
    effective_kappa: float | None = kappa
    effective_lambda: float | None = lambda_param

    orch_result = EnergyEstimateOrchestrator.evaluate(
        user_id=user_id,
        estimate_date=eff_end,
        weight_kg=curr_weight,
        height_cm=latest_height,
        birth_year=profile.birth_year,
        biological_sex=profile.biological_sex,
        legacy_activity_level=goal.activity_level if is_legacy else None,
        user_activity_profile=activity_profile,
        daily_logs=daily_activity_logs,
        workout_sessions=workout_sessions,
        explicit_rest_declared=eff_end_is_rest,
        mean_confirmed_intake_kcal=float(avg_confirmed_intake) if avg_confirmed_intake is not None else None,
        weight_change_kg=float(smoothed_delta_kg) if trend_summary.has_sufficient_data_for_trend else None,
        observation_days=observed_days,
        kappa=effective_kappa,
        lambda_param=effective_lambda,
    )

    bmr = orch_result.bmr_result.bmr_kcal
    is_bmr_approximate = orch_result.bmr_result.is_approximate
    bmr_notes = orch_result.bmr_result.notes
    act_tdee = orch_result.activity_tdee_kcal
    adaptive_tdee = int(round(orch_result.filter_result.new_smoothed_kcal)) if (orch_result.filter_result and orch_result.filter_result.new_smoothed_kcal) else None
    effective_tdee = orch_result.effective_tdee_kcal
    calculation_status = orch_result.overall_status.value

    # Confidence and Uncertainty Assessment:
    # Separate data completeness from physiological model uncertainty.
    # Predictive equations and top-down inversion are subject to inherent estimation variance
    # (~10-15% SEE on Mifflin-St Jeor; self-reporting bias on nutrition).
    # Therefore, confidence must not be labeled 'high' solely because logging adherence is high.
    confidence_level = "insufficient_data"
    if effective_tdee is not None:
        if observed_days >= 30 and completeness >= Decimal("0.85") and weight_count >= 8:
            confidence_level = "medium"
        elif observed_days >= 14 and completeness >= Decimal("0.70") and weight_count >= 5:
            confidence_level = "low"
        else:
            confidence_level = "low"

    model_uncertainty_notes = (
        "Mifflin-St Jeor REE has a population standard error of ~10-15%. "
        "Top-down empirical inversion is subject to dietary self-reporting bias and fluid fluctuations."
    ) if bmr is not None else None

    evidence = EnergyEvidenceResponse(
        period_start_date=eff_start,
        period_end_date=eff_end,
        observed_days=observed_days,
        logged_nutrition_days=logged_nutrition_days,
        weight_measurements_count=weight_count,
        average_confirmed_intake_kcal=avg_confirmed_intake,
        smoothed_weight_change_kg=smoothed_delta_kg,
        data_completeness_ratio=completeness,
        missing_activity_data_detected=missing_activity,
    )

    # 8. Upsert EnergyEstimate record (persisted only when valid baseline BMR and activity TDEE exist)
    est_obj: EnergyEstimate | None = None
    if bmr is not None and act_tdee is not None and effective_tdee is not None:
        est_stmt = select(EnergyEstimate).where(
            EnergyEstimate.user_id == user_id,
            EnergyEstimate.estimate_date == eff_end,
        )
        est_obj = await session.scalar(est_stmt)
        if est_obj is None:
            est_obj = EnergyEstimate(
                user_id=user_id,
                estimate_date=eff_end,
                bmr_kcal=bmr,
                activity_tdee_kcal=act_tdee,
                workout_expenditure_kcal=workout_expenditure_kcal or 0,
                adaptive_tdee_kcal=adaptive_tdee,
                effective_tdee_kcal=effective_tdee,
                confidence_level=confidence_level,
                logged_nutrition_days_14d=min(14, logged_nutrition_days),
                weight_entries_14d=min(14, weight_count),
                trend_weight_kg=trend_summary.latest_weight_kg,
                weekly_weight_change_kg=trend_summary.change_from_previous_kg,
            )
            session.add(est_obj)
            await session.flush()
        else:
            est_obj.bmr_kcal = bmr
            est_obj.activity_tdee_kcal = act_tdee
            est_obj.workout_expenditure_kcal = workout_expenditure_kcal or 0
            est_obj.adaptive_tdee_kcal = adaptive_tdee
            est_obj.effective_tdee_kcal = effective_tdee
            est_obj.confidence_level = confidence_level
            est_obj.logged_nutrition_days_14d = min(14, logged_nutrition_days)
            est_obj.weight_entries_14d = min(14, weight_count)
            est_obj.trend_weight_kg = trend_summary.latest_weight_kg
            est_obj.weekly_weight_change_kg = trend_summary.change_from_previous_kg
            await session.flush()

    # 8.5 Persist immutable EnergyCalculationSnapshot for ALL calculation requests (Phase 2.2 audit requirement)
    input_demo = {
        "weight_kg": float(curr_weight) if curr_weight is not None else None,
        "height_cm": float(latest_height) if latest_height is not None else None,
        "birth_year": profile.birth_year,
        "biological_sex": profile.biological_sex,
    }
    input_act = {
        "has_structured_profile": activity_profile is not None,
        "weekly_exercise_minutes": (
            orch_result.structured_activity_eval.total_weekly_exercise_minutes
            if orch_result.structured_activity_eval
            else None
        ),
        "weekly_resistance_minutes": (
            orch_result.structured_activity_eval.weekly_resistance_minutes
            if orch_result.structured_activity_eval
            else None
        ),
        "weekly_cardio_minutes": (
            orch_result.structured_activity_eval.weekly_cardio_minutes
            if orch_result.structured_activity_eval
            else None
        ),
        "weekly_walking_minutes": (
            orch_result.structured_activity_eval.weekly_walking_minutes
            if orch_result.structured_activity_eval
            else None
        ),
        "weekly_sports_minutes": (
            orch_result.structured_activity_eval.weekly_sports_minutes
            if orch_result.structured_activity_eval
            else None
        ),
        "workout_count_window": len(workout_sessions),
        "missing_activity_detected": missing_activity,
    }
    input_nutr = {
        "observed_days": observed_days,
        "logged_nutrition_days": logged_nutrition_days,
        "average_confirmed_intake_kcal": float(avg_confirmed_intake) if avg_confirmed_intake is not None else None,
        "completeness_ratio": float(completeness),
    }
    input_wt = {
        "measurement_count": weight_count,
        "smoothed_delta_kg": float(smoothed_delta_kg),
        "has_sufficient_trend": trend_summary.has_sufficient_data_for_trend,
    }
    input_wear = {
        "daily_logs_count": len(daily_activity_logs),
        "eff_end_source": eff_end_obs.source,
        "eff_end_observation_state": eff_end_obs.observation_state.value,
    }

    # Snapshot Idempotency check:
    # If a snapshot already exists for (user_id, eff_end, calculation_version) with identical inputs and outputs,
    # reuse it to avoid duplicate rows caused by client retries or network timeouts.
    existing_snap_stmt = (
        select(EnergyCalculationSnapshot)
        .where(
            EnergyCalculationSnapshot.user_id == user_id,
            EnergyCalculationSnapshot.estimate_date == eff_end,
            EnergyCalculationSnapshot.calculation_version == "energy_engine_v2.5.2",
        )
        .order_by(EnergyCalculationSnapshot.snapshot_timestamp.desc())
        .limit(1)
    )
    existing_snap = await session.scalar(existing_snap_stmt)

    is_duplicate_snapshot = False
    if existing_snap is not None:
        if (
            existing_snap.output_bmr_kcal == bmr
            and existing_snap.output_activity_tdee_kcal == act_tdee
            and existing_snap.output_adaptive_tdee_kcal == adaptive_tdee
            and existing_snap.output_effective_tdee_kcal == effective_tdee
            and existing_snap.evidence_window_days == observed_days
            and existing_snap.input_demographics == input_demo
            and existing_snap.input_activity == input_act
            and existing_snap.input_nutrition == input_nutr
            and existing_snap.input_weight_evidence == input_wt
            and existing_snap.input_wearable_evidence == input_wear
        ):
            is_duplicate_snapshot = True
            snapshot = existing_snap

    if not is_duplicate_snapshot:
        now_utc = utc_now()
        snapshot = EnergyCalculationSnapshot(
            user_id=user_id,
            snapshot_timestamp=now_utc,
            estimate_date=eff_end,
            calculation_version="energy_engine_v2.5.2",
            activity_model_version=(
                orch_result.structured_activity_eval.parameters_version
                if orch_result.structured_activity_eval
                else "v2.2-unapproved-baseline"
            ),
            parameter_versions="mifflin_st_jeor:1990;activity:unapproved",
            calculation_status=calculation_status,
            formula_name=orch_result.bmr_result.formula_name,
            confidence_level=confidence_level,
            input_demographics=input_demo,
            input_activity=input_act,
            input_nutrition=input_nutr,
            input_weight_evidence=input_wt,
            input_wearable_evidence=input_wear,
            output_bmr_kcal=bmr,
            output_activity_tdee_kcal=act_tdee,
            output_adaptive_tdee_kcal=adaptive_tdee,
            output_effective_tdee_kcal=effective_tdee,
            uncertainty_min_kcal=orch_result.bmr_result.uncertainty_min_kcal if bmr else None,
            uncertainty_max_kcal=orch_result.bmr_result.uncertainty_max_kcal if bmr else None,
            evidence_window_days=observed_days,
        )
        session.add(snapshot)
        await session.flush()

    # 9. Recommendations generated ONLY for legacy users with full 30-day calibration
    if is_legacy and is_calibration_complete and (adaptive_tdee is not None or effective_tdee is not None) and avg_confirmed_intake is not None:
        goal_adjustment = 0
        if goal.primary_goal == "lose_weight":
            goal_adjustment = -300
        elif goal.primary_goal in ("gain_weight", "build_muscle"):
            goal_adjustment = 200

        raw_proposed = effective_tdee + goal_adjustment
        proposed_target = int(max(1200, min(4500, round(raw_proposed / 10.0) * 10)))
        current_target = goal.daily_calorie_target_kcal or (act_tdee if act_tdee is not None else 2000)
        delta = proposed_target - current_target

        signature = (
            f"{eff_start}:{eff_end}:{logged_nutrition_days}:{weight_count}:"
            f"{int(avg_confirmed_intake)}:{float(smoothed_delta_kg):.1f}:{proposed_target}"
        )

        rec_stmt = select(CalorieTargetRecommendation).where(
            CalorieTargetRecommendation.user_id == user_id,
            CalorieTargetRecommendation.recommendation_signature == signature,
        )
        existing_rec = await session.scalar(rec_stmt)
        if existing_rec is None:
            new_rec = CalorieTargetRecommendation(
                user_id=user_id,
                energy_estimate_id=est_obj.id if est_obj is not None else None,
                recommendation_signature=signature,
                generated_for_date=eff_end,
                current_calorie_target_kcal=current_target,
                recommended_calorie_target_kcal=proposed_target,
                delta_kcal=delta,
                recommended_protein_grams=int(round(proposed_target * 0.30 / 4)),
                recommended_carbs_grams=int(round(proposed_target * 0.45 / 4)),
                recommended_fat_grams=int(round(proposed_target * 0.25 / 9)),
                confidence_level=confidence_level,
                rationale_code="adaptive_energy_balance_30d",
                status="pending",
                responded_at=None,
            )
            session.add(new_rec)
            await session.flush()

    if est_obj is not None:
        return EnergyEstimateResponse(
            id=est_obj.id,
            user_id=est_obj.user_id,
            estimate_date=est_obj.estimate_date,
            bmr_kcal=est_obj.bmr_kcal,
            activity_tdee_kcal=est_obj.activity_tdee_kcal,
            workout_expenditure_kcal=workout_expenditure_kcal,
            adaptive_tdee_kcal=est_obj.adaptive_tdee_kcal,
            effective_tdee_kcal=est_obj.effective_tdee_kcal,
            confidence_level=est_obj.confidence_level,
            calculation_method_version="adaptive_energy_balance_v1.0",
            calculation_status=calculation_status,
            is_bmr_approximate=is_bmr_approximate,
            bmr_notes=bmr_notes,
            model_uncertainty_notes=model_uncertainty_notes,
            evidence=evidence,
            calibration_status=calib_status,
            created_at=est_obj.created_at,
        )

    return EnergyEstimateResponse(
        id=None,
        user_id=user_id,
        estimate_date=eff_end,
        bmr_kcal=bmr,
        activity_tdee_kcal=act_tdee,
        workout_expenditure_kcal=workout_expenditure_kcal,
        adaptive_tdee_kcal=adaptive_tdee,
        effective_tdee_kcal=effective_tdee,
        confidence_level=confidence_level,
        calculation_method_version="adaptive_energy_balance_v1.0",
        calculation_status=calculation_status,
        is_bmr_approximate=is_bmr_approximate,
        bmr_notes=bmr_notes,
        model_uncertainty_notes=model_uncertainty_notes,
        evidence=evidence,
        calibration_status=calib_status,
        created_at=utc_now(),
    )


# ==============================================================================
# Recommendation Lifecycle Services
# ==============================================================================


def build_recommendation_response(rec: CalorieTargetRecommendation) -> CalorieTargetRecommendationResponse:
    """Format CalorieTargetRecommendation entity into explainable client response schema."""
    delta_sign = "+" if rec.delta_kcal >= 0 else ""
    return CalorieTargetRecommendationResponse(
        id=rec.id,
        user_id=rec.user_id,
        energy_estimate_id=rec.energy_estimate_id,
        recommendation_signature=rec.recommendation_signature,
        generated_for_date=rec.generated_for_date,
        current_calorie_target_kcal=rec.current_calorie_target_kcal,
        recommended_calorie_target_kcal=rec.recommended_calorie_target_kcal,
        delta_kcal=rec.delta_kcal,
        recommended_protein_grams=rec.recommended_protein_grams,
        recommended_carbs_grams=rec.recommended_carbs_grams,
        recommended_fat_grams=rec.recommended_fat_grams,
        confidence_level=rec.confidence_level,
        rationale_code=rec.rationale_code,
        status=rec.status,
        explanation_en=(
            f"Based on your 30-day adaptive energy calibration, your estimated daily expenditure suggests "
            f"a target adjustment of {delta_sign}{rec.delta_kcal} kcal to {rec.recommended_calorie_target_kcal} kcal/day. "
            f"Explicitly approve to apply this target to your goals."
        ),
        explanation_tr=(
            f"30 günlük adaptif enerji kalibrasyonunuza dayanarak, tahmini günlük harcamanız "
            f"{rec.recommended_calorie_target_kcal} kcal/gün hedefini ({delta_sign}{rec.delta_kcal} kcal) önermektedir. "
            f"Bu hedefi uygulamak için onaylayın."
        ),
        responded_at=rec.responded_at,
        created_at=rec.created_at,
    )


async def list_calorie_recommendations(
    session: AsyncSession,
    user_id: uuid.UUID,
    status_filter: str | None = None,
    limit: int = 20,
    offset: int = 0,
) -> list[CalorieTargetRecommendationResponse]:
    """Retrieve historical and pending recommendations for the authenticated user."""
    stmt = select(CalorieTargetRecommendation).where(CalorieTargetRecommendation.user_id == user_id)
    if status_filter:
        stmt = stmt.where(CalorieTargetRecommendation.status == status_filter)

    stmt = stmt.order_by(CalorieTargetRecommendation.generated_for_date.desc(), CalorieTargetRecommendation.created_at.desc()).offset(offset).limit(limit)
    rows = (await session.scalars(stmt)).all()
    return [build_recommendation_response(r) for r in rows]


async def get_calorie_recommendation(
    session: AsyncSession,
    user_id: uuid.UUID,
    recommendation_id: uuid.UUID,
) -> CalorieTargetRecommendationResponse:
    """Retrieve details for a single owned recommendation."""
    stmt = select(CalorieTargetRecommendation).where(
        CalorieTargetRecommendation.id == recommendation_id,
        CalorieTargetRecommendation.user_id == user_id,
    )
    rec = await session.scalar(stmt)
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Calorie target recommendation not found or not owned by user.",
        )
    return build_recommendation_response(rec)


async def accept_calorie_recommendation(
    session: AsyncSession,
    user_id: uuid.UUID,
    recommendation_id: uuid.UUID,
) -> CalorieTargetRecommendationResponse:
    """Atomically accept recommendation, update FitnessGoal targets, and transition status with row lock."""
    stmt = select(CalorieTargetRecommendation).where(
        CalorieTargetRecommendation.id == recommendation_id,
        CalorieTargetRecommendation.user_id == user_id,
    ).with_for_update()
    rec = await session.scalar(stmt)
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Calorie target recommendation not found or not owned by user.",
        )
    if rec.status != "pending":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Recommendation is already '{rec.status}' and cannot be accepted.",
        )

    now = utc_now()
    goal = await get_or_create_fitness_goal(session, user_id)
    goal.daily_calorie_target_kcal = rec.recommended_calorie_target_kcal
    goal.daily_protein_target_grams = rec.recommended_protein_grams
    goal.daily_carbs_target_grams = rec.recommended_carbs_grams
    goal.daily_fat_target_grams = rec.recommended_fat_grams
    goal.targets_status = "recommendation_accepted"
    goal.targets_confirmed_at = now

    rec.status = "accepted"
    rec.responded_at = now
    await session.flush()

    return build_recommendation_response(rec)


async def dismiss_calorie_recommendation(
    session: AsyncSession,
    user_id: uuid.UUID,
    recommendation_id: uuid.UUID,
) -> CalorieTargetRecommendationResponse:
    """Dismiss a pending recommendation without modifying FitnessGoal targets with row lock."""
    stmt = select(CalorieTargetRecommendation).where(
        CalorieTargetRecommendation.id == recommendation_id,
        CalorieTargetRecommendation.user_id == user_id,
    ).with_for_update()
    rec = await session.scalar(stmt)
    if rec is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Calorie target recommendation not found or not owned by user.",
        )
    if rec.status != "pending":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Recommendation is already '{rec.status}' and cannot be dismissed.",
        )

    rec.status = "dismissed"
    rec.responded_at = utc_now()
    await session.flush()

    return build_recommendation_response(rec)
