"""Authorized user-scoped context assembly for Kibo AI Companion.

Strictly retrieves only confirmed records owned by `user_id`.
Never exposes emails, tokens, secrets, or another user's data.
Missing data remains `None` (never fabricated as zero or confirmed rest).
"""

from __future__ import annotations

import uuid
from datetime import date, datetime, timedelta, timezone

from sqlalchemy import and_, case, desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.activity import DailyActivityLog
from app.models.analytics import WeightMeasurement
from app.models.nutrition import MealEntry, NutritionDay
from app.models.user_profile import FitnessGoal, UserProfile
from app.models.workout import WorkoutSession
from app.services.kibo.interface import KiboContextSnapshot


async def build_kibo_user_context(
    session: AsyncSession,
    user_id: uuid.UUID,
    *,
    reference_date: date | None = None,
) -> KiboContextSnapshot:
    """Assemble a minimal, PII-free, user-scoped context snapshot from confirmed records."""
    today = reference_date or datetime.now(timezone.utc).date()
    seven_days_ago = today - timedelta(days=7)
    today_start_utc = datetime.combine(today, datetime.min.time(), tzinfo=timezone.utc)
    seven_days_ago_utc = datetime.combine(seven_days_ago, datetime.min.time(), tzinfo=timezone.utc)

    profile = await session.scalar(select(UserProfile).where(UserProfile.id == user_id))
    language_code = profile.preferred_language if profile else "en"

    goal = await session.scalar(select(FitnessGoal).where(FitnessGoal.user_id == user_id))
    primary_goal = goal.primary_goal if goal else None
    has_confirmed_targets = bool(
        goal and goal.targets_status in ("user_set", "recommendation_accepted")
    )
    confirmed_target = goal.daily_calorie_target_kcal if has_confirmed_targets else None
    confirmed_protein_target = goal.daily_protein_target_grams if has_confirmed_targets else None

    # Today's confirmed nutrition entries (strictly MealEntry; never unconfirmed AIFoodAnalysis drafts)
    nutrition_day = await session.scalar(
        select(NutritionDay).where(
            NutritionDay.user_id == user_id,
            NutritionDay.log_date == today,
        )
    )
    today_meals_count: int | None = None
    today_calories: float | None = None
    today_protein: float | None = None
    today_carbs: float | None = None
    today_fat: float | None = None
    today_water_ml: int | None = None
    if nutrition_day is not None:
        if nutrition_day.water_ml and int(nutrition_day.water_ml) > 0:
            today_water_ml = int(nutrition_day.water_ml)
        meal_row = (
            await session.execute(
                select(
                    func.count(MealEntry.id),
                    func.sum(MealEntry.calories_kcal_snapshot),
                    func.sum(MealEntry.protein_grams_snapshot),
                    func.sum(MealEntry.carbs_grams_snapshot),
                    func.sum(MealEntry.fat_grams_snapshot),
                ).where(
                    MealEntry.user_id == user_id,
                    MealEntry.nutrition_day_id == nutrition_day.id,
                )
            )
        ).one()
        count_val = int(meal_row[0] or 0)
        if count_val > 0:
            today_meals_count = count_val
            today_calories = float(meal_row[1] or 0.0)
            today_protein = float(meal_row[2] or 0.0)
            today_carbs = float(meal_row[3] or 0.0)
            today_fat = float(meal_row[4] or 0.0)

    # Completed workouts today and in last 7 days (single conditional aggregation query)
    workout_agg = (
        await session.execute(
            select(
                func.count(WorkoutSession.id),
                func.sum(
                    case(
                        (WorkoutSession.started_at >= today_start_utc, 1),
                        else_=0,
                    )
                ),
            ).where(
                WorkoutSession.user_id == user_id,
                WorkoutSession.status == "completed",
                WorkoutSession.started_at >= seven_days_ago_utc,
            )
        )
    ).one()
    workout_count = int(workout_agg[0] or 0)
    today_workout_count = int(workout_agg[1] or 0)
    today_completed_workouts = today_workout_count if today_workout_count > 0 else None
    recent_workouts = workout_count if workout_count > 0 else None

    # Logged daily activities today and in last 7 days (single conditional aggregation query)
    activity_agg = (
        await session.execute(
            select(
                func.count(DailyActivityLog.id),
                func.sum(
                    case(
                        (DailyActivityLog.log_date == today, 1),
                        else_=0,
                    )
                ),
                func.sum(
                    case(
                        (DailyActivityLog.log_date == today, DailyActivityLog.duration_minutes),
                        else_=0,
                    )
                ),
                func.sum(
                    case(
                        (
                            and_(
                                DailyActivityLog.log_date == today,
                                DailyActivityLog.activity_category == "walking",
                            ),
                            DailyActivityLog.duration_minutes,
                        ),
                        else_=0,
                    )
                ),
            ).where(
                DailyActivityLog.user_id == user_id,
                DailyActivityLog.log_date >= seven_days_ago,
                DailyActivityLog.source_deleted_at.is_(None),
                DailyActivityLog.dedup_status != "duplicate",
            )
        )
    ).one()
    recent_activity_total = int(activity_agg[0] or 0)
    today_activity_total = int(activity_agg[1] or 0)
    today_minutes_total = int(activity_agg[2] or 0)
    today_walking_total = int(activity_agg[3] or 0)
    recent_activities = recent_activity_total if recent_activity_total > 0 else None
    today_activity_logs_count: int | None = today_activity_total if today_activity_total > 0 else None
    today_activity_minutes: int | None = today_minutes_total if today_activity_total > 0 else None
    today_walking_minutes: int | None = today_walking_total if today_walking_total > 0 else None

    # Weight measurements: total count + latest 2 weights in a single window query
    weight_rows = (
        await session.execute(
            select(
                WeightMeasurement.weight_kg,
                func.count(WeightMeasurement.id).over().label("total_count"),
            )
            .where(WeightMeasurement.user_id == user_id)
            .order_by(desc(WeightMeasurement.log_date), desc(WeightMeasurement.measured_at))
            .limit(2)
        )
    ).all()
    weight_count: int | None = int(weight_rows[0][1]) if weight_rows else None
    latest_weight_kg: float | None = float(weight_rows[0][0]) if weight_rows else None
    previous_weight_kg: float | None = float(weight_rows[1][0]) if len(weight_rows) >= 2 else None

    return KiboContextSnapshot(
        language_code=language_code,
        primary_goal=primary_goal,
        confirmed_calorie_target_kcal=confirmed_target,
        confirmed_protein_target_g=confirmed_protein_target,
        today_confirmed_meals_count=today_meals_count,
        today_confirmed_calories_kcal=today_calories,
        today_confirmed_protein_g=today_protein,
        today_confirmed_carbs_g=today_carbs,
        today_confirmed_fat_g=today_fat,
        today_water_ml=today_water_ml,
        today_activity_logs_count=today_activity_logs_count,
        today_activity_minutes=today_activity_minutes,
        today_walking_minutes=today_walking_minutes,
        today_completed_workouts=today_completed_workouts,
        recent_completed_workouts_7d=recent_workouts,
        recent_activity_logs_7d=recent_activities,
        latest_weight_kg=latest_weight_kg,
        previous_weight_kg=previous_weight_kg,
        weight_measurements_count=weight_count,
    )
