"""Service layer for Nutrition: Food Catalog, Meal Logging, Summaries, Hydration, and AI Food Analysis."""

from __future__ import annotations

import uuid
from datetime import date, datetime, timezone
from decimal import Decimal
from typing import Any

from fastapi import HTTPException, status
from sqlalchemy import and_, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.base import utc_now
from app.models.domain_values import (
    DEFAULT_NUTRITION_LOGGING_STATUS,
    NUTRITION_LOGGING_STATUSES,
)
from app.models.nutrition import (
    AIFoodAnalysis,
    AIFoodAnalysisItem,
    FoodCatalogItem,
    MealEntry,
    NutritionDay,
)
from app.models.user_profile import FitnessGoal
from app.schemas.nutrition import (
    AIDetectedFoodItemResponse,
    AIFoodAnalysisConfirmRequest,
    AIFoodAnalysisCreate,
    AIFoodAnalysisItemCreate,
    AIFoodAnalysisItemUpdate,
    AIFoodAnalysisMultiConfirmRequest,
    CatalogMatchCandidateResponse,
    DailyNutritionSummaryResponse,
    FoodCatalogItemCreate,
    FoodCatalogItemResponse,
    FoodCatalogItemUpdate,
    MealEntryCreate,
    MealEntryResponse,
    MealEntryUpdate,
    MealTypeSummary,
)
from app.services.nutrition_catalog_matcher import (
    CatalogMatchCandidate,
    find_catalog_matches_for_item,
    run_catalog_matching_for_analysis,
)
from app.services.profile_service import get_or_create_profile

VALID_MEAL_TYPES = ("breakfast", "lunch", "dinner", "snacks")
VALID_MEAL_SOURCES = ("catalog", "manual", "ai_assisted", "quick_add")
VALID_AI_SOURCES = ("text_description", "photo_placeholder", "barcode", "voice_note", "meal_photo")


# ==============================================================================
# Food Catalog Services
# ==============================================================================


async def search_food_catalog(
    session: AsyncSession,
    user_id: uuid.UUID,
    query: str | None = None,
    category: str | None = None,
    limit: int = 50,
    offset: int = 0,
) -> list[FoodCatalogItem]:
    """Search accessible food catalog items (global verified items + current user's custom items).

    Strictly excludes other users' custom items.
    """
    stmt = select(FoodCatalogItem).where(
        or_(
            FoodCatalogItem.created_by_user_id.is_(None),
            FoodCatalogItem.created_by_user_id == user_id,
        )
    )

    if query and query.strip():
        search_pattern = f"%{query.strip().lower()}%"
        stmt = stmt.where(
            or_(
                func.lower(FoodCatalogItem.name_en).like(search_pattern),
                func.lower(FoodCatalogItem.name_tr).like(search_pattern),
            )
        )

    if category and category.strip():
        stmt = stmt.where(FoodCatalogItem.category == category.strip().lower())

    stmt = (
        stmt.order_by(FoodCatalogItem.name_tr.asc(), FoodCatalogItem.name_en.asc())
        .offset(offset)
        .limit(limit)
    )
    return list((await session.scalars(stmt)).all())


async def get_food_catalog_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    food_id: uuid.UUID,
) -> FoodCatalogItem:
    """Retrieve a single food catalog item if it is global verified or owned by the user."""
    stmt = select(FoodCatalogItem).where(
        FoodCatalogItem.id == food_id,
        or_(
            FoodCatalogItem.created_by_user_id.is_(None),
            FoodCatalogItem.created_by_user_id == user_id,
        ),
    )
    food = await session.scalar(stmt)
    if food is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Food catalog item not found or not accessible.",
        )
    return food


async def create_food_catalog_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: FoodCatalogItemCreate,
) -> FoodCatalogItem:
    """Create a new user-owned custom food catalog item.

    Forces is_verified=False and created_by_user_id=user_id. Clients cannot elevate privileges.
    """
    await get_or_create_profile(session, user_id)

    food = FoodCatalogItem(
        code=data.code,
        name_en=data.name_en,
        name_tr=data.name_tr,
        category=data.category.lower(),
        default_portion_grams=data.default_portion_grams,
        calories_per_100g=data.calories_per_100g,
        protein_per_100g=data.protein_per_100g,
        carbs_per_100g=data.carbs_per_100g,
        fat_per_100g=data.fat_per_100g,
        fiber_per_100g=data.fiber_per_100g,
        is_verified=False,
        is_mock_catalog_item=False,
        created_by_user_id=user_id,
    )
    session.add(food)
    await session.flush()
    return food


async def update_food_catalog_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    food_id: uuid.UUID,
    data: FoodCatalogItemUpdate,
) -> FoodCatalogItem:
    """Update a user-owned custom food item. Rejects modifications to global catalog items."""
    stmt = select(FoodCatalogItem).where(FoodCatalogItem.id == food_id)
    food = await session.scalar(stmt)
    if food is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Food catalog item not found.",
        )

    if food.created_by_user_id is None:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Global verified catalog items cannot be modified.",
        )

    if food.created_by_user_id != user_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Food catalog item not found.",
        )

    updates = data.model_dump(exclude_unset=True)
    for field, val in updates.items():
        if field == "category" and val:
            val = val.lower()
        setattr(food, field, val)

    await session.flush()
    return food


async def delete_food_catalog_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    food_id: uuid.UUID,
) -> None:
    """Delete a user-owned custom food item. Global catalog items cannot be deleted."""
    stmt = select(FoodCatalogItem).where(FoodCatalogItem.id == food_id)
    food = await session.scalar(stmt)
    if food is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Food catalog item not found.",
        )

    if food.created_by_user_id is None:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Global verified catalog items cannot be deleted.",
        )

    if food.created_by_user_id != user_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Food catalog item not found.",
        )

    await session.delete(food)
    await session.flush()


# ==============================================================================
# Nutrition Day & Meal Logging Services
# ==============================================================================


async def get_or_create_nutrition_day(
    session: AsyncSession,
    user_id: uuid.UUID,
    log_date: date,
) -> NutritionDay:
    """Retrieve existing NutritionDay or initialize one for the date, snapshotting active targets."""
    await get_or_create_profile(session, user_id)

    stmt = select(NutritionDay).where(
        NutritionDay.user_id == user_id,
        NutritionDay.log_date == log_date,
    )
    day = await session.scalar(stmt)
    if day is None:
        # Snapshot confirmed targets from active FitnessGoal if present
        goal_stmt = select(FitnessGoal).where(FitnessGoal.user_id == user_id)
        goal = await session.scalar(goal_stmt)

        cal_snap = None
        prot_snap = None
        carbs_snap = None
        fat_snap = None
        water_snap = None

        if goal and goal.targets_status in ("user_set", "recommendation_accepted"):
            cal_snap = goal.daily_calorie_target_kcal
            prot_snap = goal.daily_protein_target_grams
            carbs_snap = goal.daily_carbs_target_grams
            fat_snap = goal.daily_fat_target_grams
            water_snap = goal.daily_water_target_ml

        day = NutritionDay(
            user_id=user_id,
            log_date=log_date,
            water_ml=0,
            calorie_target_kcal_snapshot=cal_snap,
            protein_target_grams_snapshot=prot_snap,
            carbs_target_grams_snapshot=carbs_snap,
            fat_target_grams_snapshot=fat_snap,
            water_target_ml_snapshot=water_snap,
        )
        try:
            async with session.begin_nested():
                session.add(day)
                await session.flush()
        except IntegrityError:
            # Concurrent transaction created it in parallel; reload the existing row
            day = await session.scalar(stmt)
            if day is None:
                raise
    return day


async def update_nutrition_day_logging_status(
    session: AsyncSession,
    user_id: uuid.UUID,
    log_date: date,
    logging_status: str,
) -> NutritionDay:
    """Update the logging status of a nutrition day (e.g., mark as completed, partial, or confirmed_zero)."""
    if logging_status not in NUTRITION_LOGGING_STATUSES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid logging_status '{logging_status}'. Must be one of: {list(NUTRITION_LOGGING_STATUSES)}.",
        )

    day = await get_or_create_nutrition_day(session, user_id, log_date)

    # Idempotent early-return if state is already desired status
    if day.logging_status == logging_status:
        return day

    meals_count_stmt = (
        select(func.count())
        .select_from(MealEntry)
        .where(
            MealEntry.nutrition_day_id == day.id,
            MealEntry.user_id == user_id,
        )
    )
    meal_count = (await session.scalar(meals_count_stmt)) or 0

    if logging_status == "completed" and meal_count == 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Cannot mark day as completed when no meal entries exist for this date.",
        )
    if logging_status == "confirmed_zero" and meal_count > 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Cannot mark day as confirmed_zero when meal entries exist for this date.",
        )
    if logging_status == "no_records" and meal_count > 0:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Cannot mark day as no_records when meal entries exist for this date.",
        )

    day.logging_status = logging_status
    await session.flush()
    return day


async def create_meal_entry(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: MealEntryCreate,
) -> MealEntry:
    """Create a logged meal entry and calculate immutable historical macro snapshots.

    Does NOT trust client-supplied macro totals; scales per-100g values deterministically.
    """
    if data.meal_type not in VALID_MEAL_TYPES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid meal_type '{data.meal_type}'. Must be one of: {list(VALID_MEAL_TYPES)}.",
        )

    if data.source not in VALID_MEAL_SOURCES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid source '{data.source}'. Must be one of: {list(VALID_MEAL_SOURCES)}.",
        )

    nutrition_day = await get_or_create_nutrition_day(session, user_id, data.log_date)

    ratio = data.portion_grams / Decimal("100.0")

    if data.food_catalog_item_id is not None:
        food = await get_food_catalog_item(session, user_id, data.food_catalog_item_id)
        name_en = food.name_en
        name_tr = food.name_tr
        cal = (food.calories_per_100g * ratio).quantize(Decimal("0.01"))
        prot = (food.protein_per_100g * ratio).quantize(Decimal("0.01"))
        carbs = (food.carbs_per_100g * ratio).quantize(Decimal("0.01"))
        fat = (food.fat_per_100g * ratio).quantize(Decimal("0.01"))
    else:
        name_en = data.food_name_en or data.food_name_tr or "Custom Food"
        name_tr = data.food_name_tr or data.food_name_en or "Özel Yemek"
        c_100 = data.calories_per_100g if data.calories_per_100g is not None else Decimal("0.0")
        p_100 = data.protein_per_100g if data.protein_per_100g is not None else Decimal("0.0")
        cb_100 = data.carbs_per_100g if data.carbs_per_100g is not None else Decimal("0.0")
        f_100 = data.fat_per_100g if data.fat_per_100g is not None else Decimal("0.0")

        cal = (c_100 * ratio).quantize(Decimal("0.01"))
        prot = (p_100 * ratio).quantize(Decimal("0.01"))
        carbs = (cb_100 * ratio).quantize(Decimal("0.01"))
        fat = (f_100 * ratio).quantize(Decimal("0.01"))

    logged_at = data.logged_at or utc_now()

    meal = MealEntry(
        nutrition_day_id=nutrition_day.id,
        user_id=user_id,
        meal_type=data.meal_type,
        source=data.source,
        food_catalog_item_id=data.food_catalog_item_id,
        food_name_en_snapshot=name_en,
        food_name_tr_snapshot=name_tr,
        portion_grams=data.portion_grams,
        calories_kcal_snapshot=cal,
        protein_grams_snapshot=prot,
        carbs_grams_snapshot=carbs,
        fat_grams_snapshot=fat,
        logged_at=logged_at,
        notes=data.notes,
    )
    session.add(meal)
    if nutrition_day.logging_status in ("no_records", "confirmed_zero", "completed"):
        nutrition_day.logging_status = "partial"
    await session.flush()
    return meal


async def get_meal_entry(
    session: AsyncSession,
    user_id: uuid.UUID,
    meal_id: uuid.UUID,
) -> MealEntry:
    """Retrieve a specific meal entry ensuring user ownership."""
    stmt = select(MealEntry).where(
        MealEntry.id == meal_id,
        MealEntry.user_id == user_id,
    )
    meal = await session.scalar(stmt)
    if meal is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Meal entry not found or not owned by user.",
        )
    return meal


async def list_meal_entries(
    session: AsyncSession,
    user_id: uuid.UUID,
    log_date: date | None = None,
    meal_type: str | None = None,
    limit: int = 100,
    offset: int = 0,
) -> list[MealEntry]:
    """List meal entries for the authenticated user, optionally filtered by date or meal type."""
    stmt = select(MealEntry).where(MealEntry.user_id == user_id)

    if log_date is not None:
        stmt = stmt.join(NutritionDay, MealEntry.nutrition_day_id == NutritionDay.id).where(
            NutritionDay.log_date == log_date
        )

    if meal_type is not None:
        if meal_type not in VALID_MEAL_TYPES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid meal_type '{meal_type}'. Must be one of: {list(VALID_MEAL_TYPES)}.",
            )
        stmt = stmt.where(MealEntry.meal_type == meal_type)

    stmt = stmt.order_by(MealEntry.logged_at.desc(), MealEntry.created_at.desc()).offset(offset).limit(limit)
    return list((await session.scalars(stmt)).all())


async def update_meal_entry(
    session: AsyncSession,
    user_id: uuid.UUID,
    meal_id: uuid.UUID,
    data: MealEntryUpdate,
) -> MealEntry:
    """Update portion, meal category, or notes. Recalculates snapshots when portion changes."""
    meal = await get_meal_entry(session, user_id, meal_id)
    updates = data.model_dump(exclude_unset=True)

    if "meal_type" in updates:
        val = updates["meal_type"]
        if val not in VALID_MEAL_TYPES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid meal_type '{val}'. Must be one of: {list(VALID_MEAL_TYPES)}.",
            )
        meal.meal_type = val

    if "notes" in updates:
        meal.notes = updates["notes"]

    if "logged_at" in updates and updates["logged_at"] is not None:
        meal.logged_at = updates["logged_at"]

    if "portion_grams" in updates and updates["portion_grams"] is not None:
        new_portion = updates["portion_grams"]
        if new_portion != meal.portion_grams:
            # Recompute macro snapshots based on food catalog item or proportional ratio
            if meal.food_catalog_item_id is not None:
                food = await session.get(FoodCatalogItem, meal.food_catalog_item_id)
                if food:
                    ratio = new_portion / Decimal("100.0")
                    meal.calories_kcal_snapshot = (food.calories_per_100g * ratio).quantize(Decimal("0.01"))
                    meal.protein_grams_snapshot = (food.protein_per_100g * ratio).quantize(Decimal("0.01"))
                    meal.carbs_grams_snapshot = (food.carbs_per_100g * ratio).quantize(Decimal("0.01"))
                    meal.fat_grams_snapshot = (food.fat_per_100g * ratio).quantize(Decimal("0.01"))
                else:
                    scale = new_portion / meal.portion_grams
                    meal.calories_kcal_snapshot = (meal.calories_kcal_snapshot * scale).quantize(Decimal("0.01"))
                    meal.protein_grams_snapshot = (meal.protein_grams_snapshot * scale).quantize(Decimal("0.01"))
                    meal.carbs_grams_snapshot = (meal.carbs_grams_snapshot * scale).quantize(Decimal("0.01"))
                    meal.fat_grams_snapshot = (meal.fat_grams_snapshot * scale).quantize(Decimal("0.01"))
            else:
                scale = new_portion / meal.portion_grams
                meal.calories_kcal_snapshot = (meal.calories_kcal_snapshot * scale).quantize(Decimal("0.01"))
                meal.protein_grams_snapshot = (meal.protein_grams_snapshot * scale).quantize(Decimal("0.01"))
                meal.carbs_grams_snapshot = (meal.carbs_grams_snapshot * scale).quantize(Decimal("0.01"))
                meal.fat_grams_snapshot = (meal.fat_grams_snapshot * scale).quantize(Decimal("0.01"))

            meal.portion_grams = new_portion

    # Reopen day to partial if it was previously marked completed
    day = await session.get(NutritionDay, meal.nutrition_day_id)
    if day and day.logging_status == "completed":
        day.logging_status = "partial"

    await session.flush()
    return meal


async def move_meal_entry(
    session: AsyncSession,
    user_id: uuid.UUID,
    meal_id: uuid.UUID,
    destination_date: date,
    destination_meal_type: str | None = None,
) -> MealEntry:
    """Move a meal entry to a different log date and/or meal category, updating statuses of both days."""
    meal = await get_meal_entry(session, user_id, meal_id)
    source_day_id = meal.nutrition_day_id
    dest_day = await get_or_create_nutrition_day(session, user_id, destination_date)

    meal.nutrition_day_id = dest_day.id

    if destination_meal_type is not None:
        if destination_meal_type not in VALID_MEAL_TYPES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid destination_meal_type '{destination_meal_type}'. Must be one of: {list(VALID_MEAL_TYPES)}.",
            )
        meal.meal_type = destination_meal_type

    # Keep original time of day, but update date
    orig_time = meal.logged_at.timetz()
    meal.logged_at = datetime.combine(destination_date, orig_time)

    await session.flush()

    # Update source day status if date changed
    if source_day_id != dest_day.id:
        source_day = await session.get(NutritionDay, source_day_id)
        if source_day:
            rem_stmt = (
                select(func.count())
                .select_from(MealEntry)
                .where(
                    MealEntry.nutrition_day_id == source_day.id,
                    MealEntry.user_id == user_id,
                )
            )
            source_remaining = (await session.scalar(rem_stmt)) or 0
            if source_remaining == 0:
                if source_day.logging_status != "confirmed_zero":
                    source_day.logging_status = "no_records"
            else:
                if source_day.logging_status == "completed":
                    source_day.logging_status = "partial"

    # Destination day receives meal: reopen to partial if no_records, confirmed_zero, or completed
    if dest_day.logging_status in ("no_records", "confirmed_zero", "completed"):
        dest_day.logging_status = "partial"

    await session.flush()
    return meal


async def delete_meal_entry(
    session: AsyncSession,
    user_id: uuid.UUID,
    meal_id: uuid.UUID,
) -> None:
    """Delete a meal entry belonging to the authenticated user and update day logging status."""
    meal = await get_meal_entry(session, user_id, meal_id)
    day_id = meal.nutrition_day_id
    await session.delete(meal)
    await session.flush()

    day = await session.get(NutritionDay, day_id)
    if day:
        meals_count_stmt = (
            select(func.count())
            .select_from(MealEntry)
            .where(
                MealEntry.nutrition_day_id == day.id,
                MealEntry.user_id == user_id,
            )
        )
        remaining_count = (await session.scalar(meals_count_stmt)) or 0
        if remaining_count == 0:
            if day.logging_status != "confirmed_zero":
                day.logging_status = "no_records"
        else:
            if day.logging_status == "completed":
                day.logging_status = "partial"
        await session.flush()


# ==============================================================================
# Daily Nutrition Summary & Hydration Services
# ==============================================================================


async def get_daily_nutrition_summary(
    session: AsyncSession,
    user_id: uuid.UUID,
    log_date: date,
) -> dict[str, Any]:
    """Calculate aggregated daily nutrition totals, meal type breakdowns, and target comparisons."""
    day_stmt = select(NutritionDay).where(
        NutritionDay.user_id == user_id,
        NutritionDay.log_date == log_date,
    )
    day = await session.scalar(day_stmt)

    meals_stmt = (
        select(MealEntry)
        .join(NutritionDay, MealEntry.nutrition_day_id == NutritionDay.id)
        .where(
            MealEntry.user_id == user_id,
            NutritionDay.log_date == log_date,
        )
        .order_by(MealEntry.logged_at, MealEntry.created_at)
    )
    meals = list((await session.scalars(meals_stmt)).all())

    total_cal = Decimal("0.00")
    total_prot = Decimal("0.00")
    total_carbs = Decimal("0.00")
    total_fat = Decimal("0.00")

    breakdowns = {
        m_type: MealTypeSummary(
            meal_type=m_type,
            item_count=0,
            calories_kcal=Decimal("0.00"),
            protein_grams=Decimal("0.00"),
            carbs_grams=Decimal("0.00"),
            fat_grams=Decimal("0.00"),
            items=[],
        )
        for m_type in VALID_MEAL_TYPES
    }

    for m in meals:
        total_cal += m.calories_kcal_snapshot
        total_prot += m.protein_grams_snapshot
        total_carbs += m.carbs_grams_snapshot
        total_fat += m.fat_grams_snapshot

        b = breakdowns[m.meal_type]
        b.item_count += 1
        b.calories_kcal += m.calories_kcal_snapshot
        b.protein_grams += m.protein_grams_snapshot
        b.carbs_grams += m.carbs_grams_snapshot
        b.fat_grams += m.fat_grams_snapshot
        b.items.append(MealEntryResponse.model_validate(m))

    categories_with_entries = sum(1 for b in breakdowns.values() if b.item_count > 0)

    # Active confirmed targets from FitnessGoal
    goal_stmt = select(FitnessGoal).where(FitnessGoal.user_id == user_id)
    goal = await session.scalar(goal_stmt)

    has_confirmed_targets = (
        goal is not None
        and goal.targets_status in ("user_set", "recommendation_accepted")
        and goal.daily_calorie_target_kcal is not None
    )

    target_cal = goal.daily_calorie_target_kcal if has_confirmed_targets else None
    target_prot = goal.daily_protein_target_grams if has_confirmed_targets else None
    target_carbs = goal.daily_carbs_target_grams if has_confirmed_targets else None
    target_fat = goal.daily_fat_target_grams if has_confirmed_targets else None
    target_water = goal.daily_water_target_ml if (goal and goal.daily_water_target_ml) else None

    rem_cal = (Decimal(target_cal) - total_cal) if target_cal is not None else None
    rem_prot = (Decimal(target_prot) - total_prot) if target_prot is not None else None
    rem_carbs = (Decimal(target_carbs) - total_carbs) if target_carbs is not None else None
    rem_fat = (Decimal(target_fat) - total_fat) if target_fat is not None else None

    water_ml = day.water_ml if day else 0

    return {
        "log_date": log_date,
        "logging_status": day.logging_status if day else DEFAULT_NUTRITION_LOGGING_STATUS,
        "total_calories_kcal": total_cal,
        "total_protein_grams": total_prot,
        "total_carbs_grams": total_carbs,
        "total_fat_grams": total_fat,
        "total_fiber_grams": None,
        "meal_count": len(meals),
        "categories_with_entries_count": categories_with_entries,
        "breakdown_by_meal_type": breakdowns,
        "target_calories_kcal": target_cal,
        "target_protein_grams": target_prot,
        "target_carbs_grams": target_carbs,
        "target_fat_grams": target_fat,
        "remaining_calories_kcal": rem_cal,
        "remaining_protein_grams": rem_prot,
        "remaining_carbs_grams": rem_carbs,
        "remaining_fat_grams": rem_fat,
        "water_intake_ml": water_ml,
        "target_water_ml": target_water,
    }


async def get_hydration(
    session: AsyncSession,
    user_id: uuid.UUID,
    log_date: date,
) -> dict[str, Any]:
    """Retrieve daily hydration intake and target for the user."""
    stmt = select(NutritionDay).where(
        NutritionDay.user_id == user_id,
        NutritionDay.log_date == log_date,
    )
    day = await session.scalar(stmt)

    goal_stmt = select(FitnessGoal.daily_water_target_ml).where(FitnessGoal.user_id == user_id)
    target_water = await session.scalar(goal_stmt)

    return {
        "log_date": log_date,
        "water_ml": day.water_ml if day else 0,
        "target_water_ml": target_water,
    }


async def update_hydration(
    session: AsyncSession,
    user_id: uuid.UUID,
    log_date: date,
    water_ml: int,
) -> dict[str, Any]:
    """Update water intake in milliliters for a date idempotently."""
    day = await get_or_create_nutrition_day(session, user_id, log_date)
    day.water_ml = water_ml
    await session.flush()

    goal_stmt = select(FitnessGoal.daily_water_target_ml).where(FitnessGoal.user_id == user_id)
    target_water = await session.scalar(goal_stmt)

    return {
        "log_date": log_date,
        "water_ml": day.water_ml,
        "target_water_ml": target_water,
    }


# ==============================================================================
# AI Food Analysis Persistence Services
# ==============================================================================


async def create_ai_analysis(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: AIFoodAnalysisCreate,
) -> AIFoodAnalysis:
    """Persist an AI-generated food recognition draft in 'pending_confirmation' status."""
    if data.source_type not in VALID_AI_SOURCES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid source_type '{data.source_type}'. Must be one of: {list(VALID_AI_SOURCES)}.",
        )

    await get_or_create_profile(session, user_id)

    analysis = AIFoodAnalysis(
        user_id=user_id,
        source_type=data.source_type,
        input_text=data.input_text,
        image_storage_path=data.image_storage_path,
        provider_name=data.provider_name,
        model_name=data.model_name,
        status="pending_confirmation",
        recognized_name_en=data.recognized_name_en,
        recognized_name_tr=data.recognized_name_tr,
        estimated_portion_grams=data.estimated_portion_grams,
        estimated_calories_kcal=data.estimated_calories_kcal,
        estimated_protein_grams=data.estimated_protein_grams,
        estimated_carbs_grams=data.estimated_carbs_grams,
        estimated_fat_grams=data.estimated_fat_grams,
        confidence_score=data.confidence_score,
        raw_response_json=data.raw_response_json,
    )
    session.add(analysis)
    await session.flush()
    return analysis


async def create_vision_recognition_analysis(
    session: AsyncSession,
    user_id: uuid.UUID,
    recognition_result: Any,
    meal_type_hint: str | None = None,
) -> AIFoodAnalysis:
    """Persist a multi-item AI vision recognition draft in 'pending_confirmation' status.

    SAFETY GUARANTEES:
    - Recognition creates a draft ONLY.
    - No MealEntry record is created.
    - NutritionDay totals are NEVER modified.
    - No calories or macros are fabricated.
    - Child items are stored with portion uncertainty and preparation states.
    """
    await get_or_create_profile(session, user_id)

    analysis = AIFoodAnalysis(
        user_id=user_id,
        source_type="meal_photo",
        provider_name=recognition_result.provider_name,
        model_name=recognition_result.model_name,
        status="pending_confirmation",
        raw_response_json=recognition_result.raw_metadata,
    )
    session.add(analysis)
    await session.flush()

    for item in recognition_result.detected_items:
        analysis_item = AIFoodAnalysisItem(
            ai_food_analysis_id=analysis.id,
            user_id=user_id,
            food_name_en=item.food_name_en,
            food_name_tr=item.food_name_tr,
            description=item.description,
            estimated_portion_quantity=item.estimated_portion_quantity,
            portion_unit=item.portion_unit,
            estimated_grams=item.estimated_grams,
            preparation_state=item.preparation_state,
            confidence_score=item.confidence_score,
            uncertainty_notes=item.uncertainty_notes,
            candidate_food_catalog_item_id=item.candidate_food_catalog_item_id,
        )
        session.add(analysis_item)

    await session.flush()

    stmt = (
        select(AIFoodAnalysis)
        .options(selectinload(AIFoodAnalysis.items))
        .where(AIFoodAnalysis.id == analysis.id, AIFoodAnalysis.user_id == user_id)
    )
    loaded = await session.scalar(stmt)
    return loaded or analysis


async def get_ai_analysis(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
    for_update: bool = False,
) -> AIFoodAnalysis:
    """Retrieve an AI food analysis ensuring user ownership."""
    stmt = (
        select(AIFoodAnalysis)
        .options(selectinload(AIFoodAnalysis.items))
        .where(
            AIFoodAnalysis.id == analysis_id,
            AIFoodAnalysis.user_id == user_id,
        )
    )
    if for_update:
        stmt = stmt.with_for_update()
    analysis = await session.scalar(stmt)
    if analysis is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="AI food analysis not found or not owned by user.",
        )
    return analysis


async def list_ai_analyses(
    session: AsyncSession,
    user_id: uuid.UUID,
    status_filter: str | None = None,
    limit: int = 50,
    offset: int = 0,
) -> list[AIFoodAnalysis]:
    """List AI food analyses for the user, optionally filtered by status."""
    stmt = (
        select(AIFoodAnalysis)
        .options(selectinload(AIFoodAnalysis.items))
        .where(AIFoodAnalysis.user_id == user_id)
    )
    if status_filter:
        stmt = stmt.where(AIFoodAnalysis.status == status_filter)
    stmt = stmt.order_by(AIFoodAnalysis.created_at.desc()).offset(offset).limit(limit)
    return list((await session.scalars(stmt)).all())


async def confirm_ai_analysis(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
    data: AIFoodAnalysisConfirmRequest,
) -> tuple[AIFoodAnalysis, MealEntry]:
    """Atomically confirm an AI food analysis and create the corresponding MealEntry.

    Prevents double confirmation or confirming discarded analyses.
    Uses row locking to guarantee safe state transitions under concurrent requests.
    """
    analysis = await get_ai_analysis(session, user_id, analysis_id, for_update=True)

    if analysis.status != "pending_confirmation":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"AI food analysis is already '{analysis.status}' and cannot be confirmed.",
        )

    if analysis.source_type == "meal_photo" or analysis.estimated_portion_grams is None:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Multi-item meal photo analyses cannot be confirmed via the single-item endpoint. Use the multi-item confirmation flow.",
        )

    # Secondary safeguard: verify no MealEntry already references this AI analysis
    existing_meal_stmt = select(MealEntry.id).where(
        MealEntry.ai_food_analysis_id == analysis_id,
        MealEntry.user_id == user_id,
    )
    if await session.scalar(existing_meal_stmt) is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A meal entry has already been created for this AI food analysis.",
        )

    if data.meal_type not in VALID_MEAL_TYPES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid meal_type '{data.meal_type}'. Must be one of: {list(VALID_MEAL_TYPES)}.",
        )

    now = utc_now()
    analysis.status = "confirmed"
    analysis.confirmed_at = now

    final_portion = data.portion_grams or analysis.estimated_portion_grams
    scale = final_portion / analysis.estimated_portion_grams

    cal = (analysis.estimated_calories_kcal * scale).quantize(Decimal("0.01"))
    prot = (analysis.estimated_protein_grams * scale).quantize(Decimal("0.01"))
    carbs = (analysis.estimated_carbs_grams * scale).quantize(Decimal("0.01"))
    fat = (analysis.estimated_fat_grams * scale).quantize(Decimal("0.01"))

    nutrition_day = await get_or_create_nutrition_day(session, user_id, data.log_date)

    meal = MealEntry(
        nutrition_day_id=nutrition_day.id,
        user_id=user_id,
        meal_type=data.meal_type,
        source="ai_assisted",
        ai_food_analysis_id=analysis.id,
        food_name_en_snapshot=analysis.recognized_name_en,
        food_name_tr_snapshot=analysis.recognized_name_tr,
        portion_grams=final_portion,
        calories_kcal_snapshot=cal,
        protein_grams_snapshot=prot,
        carbs_grams_snapshot=carbs,
        fat_grams_snapshot=fat,
        logged_at=now,
        notes=data.notes,
    )
    session.add(meal)
    if nutrition_day.logging_status in ("no_records", "confirmed_zero", "completed"):
        nutrition_day.logging_status = "partial"
    await session.flush()
    return analysis, meal


async def discard_ai_analysis(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
) -> AIFoodAnalysis:
    """Mark a pending AI analysis as discarded. Confirmed or already discarded analyses cannot be discarded."""
    analysis = await get_ai_analysis(session, user_id, analysis_id, for_update=True)

    if analysis.status != "pending_confirmation":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"AI food analysis is already '{analysis.status}' and cannot be discarded.",
        )

    analysis.status = "discarded"
    analysis.discarded_at = utc_now()
    await session.flush()
    return analysis


# ==============================================================================
# Multi-Item AI Food Review & Atomic Confirmation Services (Package 5C)
# ==============================================================================


def build_detected_food_item_response(
    item: AIFoodAnalysisItem,
    candidates: list[CatalogMatchCandidate] | None = None,
) -> AIDetectedFoodItemResponse:
    """Build response model for a detected food item with candidates and catalog item snapshot."""
    catalog_resp = None
    if "candidate_food_catalog_item" in item.__dict__ and item.__dict__["candidate_food_catalog_item"] is not None:
        catalog_resp = FoodCatalogItemResponse.model_validate(item.__dict__["candidate_food_catalog_item"])
    elif item.candidate_food_catalog_item_id is not None and candidates:
        matched_candidate = next(
            (c for c in candidates if c.food_catalog_item_id == item.candidate_food_catalog_item_id),
            None,
        )
        if matched_candidate is not None:
            catalog_resp = FoodCatalogItemResponse(
                id=matched_candidate.food_catalog_item_id,
                code=None,
                name_en=matched_candidate.name_en,
                name_tr=matched_candidate.name_tr,
                category=matched_candidate.category,
                default_portion_grams=matched_candidate.default_portion_grams,
                calories_per_100g=matched_candidate.calories_per_100g,
                protein_per_100g=matched_candidate.protein_per_100g,
                carbs_per_100g=matched_candidate.carbs_per_100g,
                fat_per_100g=matched_candidate.fat_per_100g,
                fiber_per_100g=matched_candidate.fiber_per_100g,
                is_verified=matched_candidate.is_verified,
                is_mock_catalog_item=False,
                created_by_user_id=None,
                created_at=item.created_at,
                updated_at=item.updated_at,
            )

    candidate_resps = []
    if candidates:
        candidate_resps = [
            CatalogMatchCandidateResponse(
                food_catalog_item_id=c.food_catalog_item_id,
                name_en=c.name_en,
                name_tr=c.name_tr,
                category=c.category,
                default_portion_grams=c.default_portion_grams,
                calories_per_100g=c.calories_per_100g,
                protein_per_100g=c.protein_per_100g,
                carbs_per_100g=c.carbs_per_100g,
                fat_per_100g=c.fat_per_100g,
                fiber_per_100g=c.fiber_per_100g,
                is_verified=c.is_verified,
                match_score=c.match_score,
                match_type=c.match_type,
            )
            for c in candidates
        ]

    return AIDetectedFoodItemResponse(
        id=item.id,
        ai_food_analysis_id=item.ai_food_analysis_id,
        food_name_en=item.food_name_en,
        food_name_tr=item.food_name_tr,
        description=item.description,
        estimated_portion_quantity=item.estimated_portion_quantity,
        portion_unit=item.portion_unit,
        estimated_grams=item.estimated_grams,
        preparation_state=item.preparation_state,
        confidence_score=item.confidence_score,
        uncertainty_notes=item.uncertainty_notes,
        candidate_food_catalog_item_id=item.candidate_food_catalog_item_id,
        candidate_food_catalog_item=catalog_resp,
        match_candidates=candidate_resps,
        created_at=item.created_at,
        updated_at=item.updated_at,
    )


async def get_ai_analysis_with_matches(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
    run_matcher: bool = True,
    auto_link_exact: bool = False,
) -> tuple[AIFoodAnalysis, list[AIDetectedFoodItemResponse]]:
    """Retrieve an AI food analysis and compute catalog match candidates for each item."""
    analysis = await get_ai_analysis(session, user_id, analysis_id)
    candidates_by_item: dict[uuid.UUID, list[CatalogMatchCandidate]] = {}

    if run_matcher and analysis.status == "pending_confirmation":
        candidates_by_item = await run_catalog_matching_for_analysis(
            session=session,
            user_id=user_id,
            analysis=analysis,
            auto_link_exact=auto_link_exact,
        )

    item_responses = [
        build_detected_food_item_response(
            item,
            candidates=candidates_by_item.get(item.id),
        )
        for item in analysis.items
    ]
    return analysis, item_responses


async def update_ai_analysis_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
    item_id: uuid.UUID,
    data: AIFoodAnalysisItemUpdate,
) -> AIFoodAnalysisItem:
    """Partially update a detected food item within an unconfirmed analysis draft."""
    analysis = await get_ai_analysis(session, user_id, analysis_id, for_update=True)
    if analysis.status != "pending_confirmation":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cannot edit items in an analysis that is '{analysis.status}'.",
        )

    stmt = (
        select(AIFoodAnalysisItem)
        .where(
            AIFoodAnalysisItem.id == item_id,
            AIFoodAnalysisItem.ai_food_analysis_id == analysis_id,
            AIFoodAnalysisItem.user_id == user_id,
        )
        .options(selectinload(AIFoodAnalysisItem.candidate_food_catalog_item))
    )
    item = await session.scalar(stmt)
    if item is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="AI food analysis item not found.",
        )

    if data.candidate_food_catalog_item_id is not None:
        cat_stmt = select(FoodCatalogItem).where(
            FoodCatalogItem.id == data.candidate_food_catalog_item_id,
            or_(
                FoodCatalogItem.created_by_user_id.is_(None),
                FoodCatalogItem.created_by_user_id == user_id,
            ),
        )
        catalog_item = await session.scalar(cat_stmt)
        if catalog_item is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Selected food catalog item not found or inaccessible.",
            )
        item.candidate_food_catalog_item_id = catalog_item.id
        item.candidate_food_catalog_item = catalog_item

    if data.food_name_en is not None:
        item.food_name_en = data.food_name_en
    if data.food_name_tr is not None:
        item.food_name_tr = data.food_name_tr
    if data.description is not None:
        item.description = data.description
    if data.estimated_portion_quantity is not None:
        item.estimated_portion_quantity = data.estimated_portion_quantity
    if data.portion_unit is not None:
        item.portion_unit = data.portion_unit
    if data.estimated_grams is not None:
        item.estimated_grams = data.estimated_grams
    if data.preparation_state is not None:
        valid_states = ("raw", "cooked", "grilled", "fried", "steamed", "baked", "boiled", "roasted", "unknown")
        if data.preparation_state not in valid_states:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid preparation_state '{data.preparation_state}'. Must be one of: {valid_states}.",
            )
        item.preparation_state = data.preparation_state

    await session.flush()
    return item


async def delete_ai_analysis_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
    item_id: uuid.UUID,
) -> None:
    """Delete a food item from an unconfirmed AI analysis draft."""
    analysis = await get_ai_analysis(session, user_id, analysis_id, for_update=True)
    if analysis.status != "pending_confirmation":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cannot delete items from an analysis that is '{analysis.status}'.",
        )

    stmt = select(AIFoodAnalysisItem).where(
        AIFoodAnalysisItem.id == item_id,
        AIFoodAnalysisItem.ai_food_analysis_id == analysis_id,
        AIFoodAnalysisItem.user_id == user_id,
    )
    item = await session.scalar(stmt)
    if item is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="AI food analysis item not found.",
        )

    await session.delete(item)
    await session.flush()


async def add_ai_analysis_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
    data: AIFoodAnalysisItemCreate,
) -> AIFoodAnalysisItem:
    """Manually add an additional food item to an unconfirmed AI analysis draft."""
    analysis = await get_ai_analysis(session, user_id, analysis_id, for_update=True)
    if analysis.status != "pending_confirmation":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cannot add items to an analysis that is '{analysis.status}'.",
        )

    catalog_item = None
    if data.candidate_food_catalog_item_id is not None:
        cat_stmt = select(FoodCatalogItem).where(
            FoodCatalogItem.id == data.candidate_food_catalog_item_id,
            or_(
                FoodCatalogItem.created_by_user_id.is_(None),
                FoodCatalogItem.created_by_user_id == user_id,
            ),
        )
        catalog_item = await session.scalar(cat_stmt)
        if catalog_item is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Selected food catalog item not found or inaccessible.",
            )

    valid_states = ("raw", "cooked", "grilled", "fried", "steamed", "baked", "boiled", "roasted", "unknown")
    if data.preparation_state not in valid_states:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid preparation_state '{data.preparation_state}'. Must be one of: {valid_states}.",
        )

    new_item = AIFoodAnalysisItem(
        ai_food_analysis_id=analysis_id,
        user_id=user_id,
        food_name_en=data.food_name_en,
        food_name_tr=data.food_name_tr,
        description=data.description,
        estimated_portion_quantity=data.estimated_portion_quantity,
        portion_unit=data.portion_unit,
        estimated_grams=data.estimated_grams,
        preparation_state=data.preparation_state,
        confidence_score=data.confidence_score,
        uncertainty_notes=data.uncertainty_notes,
        candidate_food_catalog_item_id=catalog_item.id if catalog_item else None,
    )
    if catalog_item is not None:
        new_item.candidate_food_catalog_item = catalog_item
    session.add(new_item)
    await session.flush()
    return new_item


async def confirm_multi_item_ai_analysis(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis_id: uuid.UUID,
    data: AIFoodAnalysisMultiConfirmRequest,
) -> tuple[AIFoodAnalysis, list[MealEntry], dict[str, Any]]:
    """Atomically confirm a multi-item AI food analysis and create corresponding MealEntry records.

    SAFETY & ATOMICITY GUARANTEES:
    - Executed in a single atomic transaction with row-level locking (FOR UPDATE).
    - Idempotency guard: If analysis is already 'confirmed', returns existing MealEntries without duplicating.
    - Strict validation: Requires at least 1 item remaining.
    - Portion & Nutrient Discipline: Each item MUST have a valid portion > 0 and resolved catalog item;
      never silently defaults to 100g or fabricated numbers.
    - Fully updates NutritionDay totals and transitions logging_status to 'partial' if needed.
    """
    analysis = await get_ai_analysis(session, user_id, analysis_id, for_update=True)

    # 1. Idempotency Check: if already confirmed, retrieve existing meal entries and return idempotently
    if analysis.status == "confirmed":
        existing_meals_stmt = (
            select(MealEntry)
            .where(
                MealEntry.ai_food_analysis_id == analysis_id,
                MealEntry.user_id == user_id,
            )
            .order_by(MealEntry.logged_at.asc())
        )
        existing_meals = list((await session.scalars(existing_meals_stmt)).all())
        target_date = data.log_date
        if existing_meals:
            first_day = await session.get(NutritionDay, existing_meals[0].nutrition_day_id)
            if first_day:
                target_date = first_day.log_date
        summary = await get_daily_nutrition_summary(session, user_id, target_date)
        return analysis, existing_meals, summary

    if analysis.status != "pending_confirmation":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"AI food analysis is already '{analysis.status}' and cannot be confirmed.",
        )

    if data.meal_type not in VALID_MEAL_TYPES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid meal_type '{data.meal_type}'. Must be one of: {list(VALID_MEAL_TYPES)}.",
        )

    if not analysis.items:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="AI food analysis has no detected items to confirm.",
        )

    # Map overrides by item_id
    overrides_by_id = {}
    if data.item_overrides:
        overrides_by_id = {ov.item_id: ov for ov in data.item_overrides}

    # 2. Validation & Macro Resolution Phase (Validate ALL items before creating any MealEntry)
    validated_items_plan: list[tuple[AIFoodAnalysisItem, FoodCatalogItem, Decimal]] = []

    for item in analysis.items:
        override = overrides_by_id.get(item.id)

        # Determine finalized portion grams
        portion_grams = None
        if override and override.portion_grams is not None:
            portion_grams = override.portion_grams
        elif item.estimated_grams is not None:
            portion_grams = item.estimated_grams

        if portion_grams is None or portion_grams <= Decimal("0.0"):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Item '{item.food_name_en}' requires a valid portion in grams before confirmation.",
            )

        # Determine resolved catalog item
        catalog_id = None
        if override and override.candidate_food_catalog_item_id is not None:
            catalog_id = override.candidate_food_catalog_item_id
        elif item.candidate_food_catalog_item_id is not None:
            catalog_id = item.candidate_food_catalog_item_id

        if catalog_id is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Item '{item.food_name_en}' requires a verified food catalog match before confirmation.",
            )

        cat_stmt = select(FoodCatalogItem).where(
            FoodCatalogItem.id == catalog_id,
            or_(
                FoodCatalogItem.created_by_user_id.is_(None),
                FoodCatalogItem.created_by_user_id == user_id,
            ),
        )
        catalog_item = await session.scalar(cat_stmt)
        if catalog_item is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Catalog item '{catalog_id}' not found or inaccessible for item '{item.food_name_en}'.",
            )

        validated_items_plan.append((item, catalog_item, portion_grams))

    # 3. Execution Phase (Atomic creation of MealEntry records)
    now = utc_now()
    nutrition_day = await get_or_create_nutrition_day(session, user_id, data.log_date)
    created_meals: list[MealEntry] = []

    for item, catalog, final_portion in validated_items_plan:
        scale = final_portion / Decimal("100.0")
        cal = (catalog.calories_per_100g * scale).quantize(Decimal("0.01"))
        prot = (catalog.protein_per_100g * scale).quantize(Decimal("0.01"))
        carbs = (catalog.carbs_per_100g * scale).quantize(Decimal("0.01"))
        fat = (catalog.fat_per_100g * scale).quantize(Decimal("0.01"))

        # Update item with confirmed portion & catalog item
        item.estimated_grams = final_portion
        item.candidate_food_catalog_item_id = catalog.id
        item.portion_unit = "g"

        meal = MealEntry(
            nutrition_day_id=nutrition_day.id,
            user_id=user_id,
            meal_type=data.meal_type,
            source="ai_assisted",
            food_catalog_item_id=catalog.id,
            ai_food_analysis_id=analysis.id,
            food_name_en_snapshot=catalog.name_en,
            food_name_tr_snapshot=catalog.name_tr,
            portion_grams=final_portion,
            calories_kcal_snapshot=cal,
            protein_grams_snapshot=prot,
            carbs_grams_snapshot=carbs,
            fat_grams_snapshot=fat,
            logged_at=now,
            notes=data.notes,
        )
        session.add(meal)
        created_meals.append(meal)

    # 4. FSM State Transition & Analysis Status Update
    if nutrition_day.logging_status in ("no_records", "confirmed_zero", "completed"):
        nutrition_day.logging_status = "partial"

    analysis.status = "confirmed"
    analysis.confirmed_at = now

    await session.flush()

    # 5. Compute Updated Day Summary
    summary = await get_daily_nutrition_summary(session, user_id, data.log_date)
    return analysis, created_meals, summary

