"""PostgreSQL 17.2 Concurrency, Row-Locking, and Immutability Integration Tests.

Targets the isolated local PostgreSQL 17 test cluster running on 127.0.0.1:54329.
Verifies:
1. SELECT ... FOR UPDATE row-locking under concurrent confirmation requests.
2. Only one set of MealEntry records is created across concurrent requests.
3. Both concurrent requests resolve consistently without race conditions or deadlocks.
4. NutritionDay totals and logging_status are updated exactly once.
5. Zero duplicate records or partial transaction states remain.
6. Post-confirmation immutability:
   - Repeated confirmation returns existing records idempotently.
   - PATCH /items returns 409 Conflict.
   - DELETE /items returns 409 Conflict.
   - POST /items returns 409 Conflict.
   - Re-running catalog matching returns 409 Conflict.
"""

from __future__ import annotations

import asyncio
import os
import sys
import uuid
from datetime import date, datetime, timezone
from decimal import Decimal

if sys.platform == "win32":
    asyncio.set_event_loop_policy(asyncio.WindowsSelectorEventLoopPolicy())

import pytest
import pytest_asyncio
from fastapi import HTTPException, status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import select, text
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models.nutrition import (
    AIFoodAnalysis,
    AIFoodAnalysisItem,
    FoodCatalogItem,
    MealEntry,
    NutritionDay,
)
from app.models.user_profile import UserProfile
from app.schemas.auth import AuthenticatedUser
from app.schemas.nutrition import (
    AIFoodAnalysisItemCreate,
    AIFoodAnalysisItemUpdate,
    AIFoodAnalysisMultiConfirmRequest,
)
from app.services.nutrition_service import (
    add_ai_analysis_item,
    confirm_multi_item_ai_analysis,
    delete_ai_analysis_item,
    get_daily_nutrition_summary,
    update_ai_analysis_item,
)

PG17_URL = "postgresql+psycopg://postgres@127.0.0.1:54329/postgres"
TEST_USER_ID = "33333333-3333-3333-3333-333333333333"


@pytest_asyncio.fixture()
async def pg17_session_factory():
    """Create an async sessionmaker for the isolated PostgreSQL 17 test instance."""
    engine = create_async_engine(PG17_URL, echo=False)
    session_factory = async_sessionmaker(engine, expire_on_commit=False, class_=AsyncSession)

    # Ensure test user and auth mock exist
    async with session_factory() as session:
        await session.execute(
            text("INSERT INTO auth.users (id, email) VALUES (:id, :email) ON CONFLICT (id) DO NOTHING"),
            {"id": TEST_USER_ID, "email": "pg17_concurrency_user@calori.app"},
        )
        await session.execute(
            text(
                "INSERT INTO user_profiles (id, display_name, email, preferred_language, created_at, updated_at) "
                "VALUES (:id, 'PG17 Concurrency User', :email, 'en', NOW(), NOW()) "
                "ON CONFLICT (id) DO NOTHING"
            ),
            {"id": TEST_USER_ID, "email": "pg17_concurrency_user@calori.app"},
        )
        await session.commit()

    try:
        yield session_factory
    finally:
        await engine.dispose()


@pytest.fixture()
def seeded_catalog():
    """Return dictionary of verified catalog items to seed."""
    chicken_id = uuid.uuid4()
    rice_id = uuid.uuid4()
    return {
        "chicken": FoodCatalogItem(
            id=chicken_id,
            name_en="Grilled Chicken Breast",
            name_tr="Izgara Tavuk Göğsü",
            category="Poultry",
            default_portion_grams=Decimal("150.0"),
            calories_per_100g=Decimal("165.0"),
            protein_per_100g=Decimal("31.0"),
            carbs_per_100g=Decimal("0.0"),
            fat_per_100g=Decimal("3.6"),
            is_verified=True,
        ),
        "rice": FoodCatalogItem(
            id=rice_id,
            name_en="Steamed White Rice",
            name_tr="Buharda Beyaz Pirinç",
            category="Grains",
            default_portion_grams=Decimal("200.0"),
            calories_per_100g=Decimal("130.0"),
            protein_per_100g=Decimal("2.7"),
            carbs_per_100g=Decimal("28.2"),
            fat_per_100g=Decimal("0.3"),
            is_verified=True,
        ),
    }


@pytest.mark.asyncio
async def test_pg17_concurrent_multi_item_confirmation_row_locking(
    pg17_session_factory, seeded_catalog
) -> None:
    """Verify that concurrent confirmation calls in PostgreSQL 17 serialize via SELECT ... FOR UPDATE

    and produce exactly one set of MealEntry records and exactly-once NutritionDay totals.
    """
    user_uuid = uuid.UUID(TEST_USER_ID)
    log_date = date(2026, 4, 25)

    # 1. Seed catalog items and pending multi-item draft
    analysis_id = uuid.uuid4()
    item1_id = uuid.uuid4()
    item2_id = uuid.uuid4()

    async with pg17_session_factory() as session:
        # Clean up any existing data for this test date
        await session.execute(
            text("DELETE FROM nutrition_days WHERE user_id = :uid AND log_date = :ld"),
            {"uid": user_uuid, "ld": log_date},
        )
        session.add(seeded_catalog["chicken"])
        session.add(seeded_catalog["rice"])

        analysis = AIFoodAnalysis(
            id=analysis_id,
            user_id=user_uuid,
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        item1 = AIFoodAnalysisItem(
            id=item1_id,
            ai_food_analysis_id=analysis_id,
            user_id=user_uuid,
            food_name_en="Grilled Chicken Breast",
            food_name_tr="Izgara Tavuk Göğsü",
            portion_unit="g",
            estimated_grams=Decimal("150.0"),
            candidate_food_catalog_item_id=seeded_catalog["chicken"].id,
            preparation_state="grilled",
        )
        item2 = AIFoodAnalysisItem(
            id=item2_id,
            ai_food_analysis_id=analysis_id,
            user_id=user_uuid,
            food_name_en="Steamed White Rice",
            food_name_tr="Buharda Beyaz Pirinç",
            portion_unit="g",
            estimated_grams=Decimal("200.0"),
            candidate_food_catalog_item_id=seeded_catalog["rice"].id,
            preparation_state="steamed",
        )
        session.add_all([item1, item2])
        await session.commit()

    # 2. Concurrently execute confirmation from two independent DB sessions
    payload = AIFoodAnalysisMultiConfirmRequest(
        log_date=log_date,
        meal_type="lunch",
    )

    async def execute_confirm():
        async with pg17_session_factory() as sess:
            res = await confirm_multi_item_ai_analysis(
                session=sess,
                user_id=user_uuid,
                analysis_id=analysis_id,
                data=payload,
            )
            await sess.commit()
            return res

    # Run simultaneously
    result1, result2 = await asyncio.gather(execute_confirm(), execute_confirm())

    # 3. Verify both calls resolved consistently
    analysis_res1, meals1, summary1 = result1
    analysis_res2, meals2, summary2 = result2

    assert analysis_res1.status == "confirmed"
    assert analysis_res2.status == "confirmed"
    assert len(meals1) == 2
    assert len(meals2) == 2

    # Meal entry IDs returned by both must match identically
    meal_ids_1 = {m.id for m in meals1}
    meal_ids_2 = {m.id for m in meals2}
    assert meal_ids_1 == meal_ids_2

    # 4. Verify in PostgreSQL that exactly 2 MealEntry records exist (ZERO duplicate records)
    async with pg17_session_factory() as session:
        stmt = (
            select(MealEntry)
            .where(
                MealEntry.ai_food_analysis_id == analysis_id,
                MealEntry.user_id == user_uuid,
            )
            .order_by(MealEntry.logged_at.asc())
        )
        db_meals = list((await session.scalars(stmt)).all())
        assert len(db_meals) == 2

        # 5. Verify NutritionDay totals updated exactly once
        # Chicken: 150g * 165 / 100 = 247.50 kcal
        # Rice: 200g * 130 / 100 = 260.00 kcal
        # Total expected: 507.50 kcal
        day_stmt = select(NutritionDay).where(
            NutritionDay.user_id == user_uuid,
            NutritionDay.log_date == log_date,
        )
        day = await session.scalar(day_stmt)
        assert day is not None
        assert day.logging_status == "partial"

        day_summary = await get_daily_nutrition_summary(session, user_uuid, log_date)
        assert day_summary["total_calories_kcal"] == Decimal("507.50")
        assert day_summary["total_protein_grams"] == Decimal("51.90")  # (31.0*1.5 + 2.7*2.0 = 46.50 + 5.40 = 51.90)
        assert day_summary["total_carbs_grams"] == Decimal("56.40")    # (0 + 28.2*2.0 = 56.40)
        assert day_summary["total_fat_grams"] == Decimal("6.00")       # (3.6*1.5 + 0.3*2.0 = 5.40 + 0.60 = 6.00)


@pytest.mark.asyncio
async def test_pg17_post_confirmation_immutability_and_mutation_rejection(
    pg17_session_factory, seeded_catalog
) -> None:
    """Verify that in PostgreSQL 17, once an analysis is confirmed:

    - Repeated confirmation is idempotent and returns existing records.
    - PATCH /items fails with 409 Conflict.
    - DELETE /items fails with 409 Conflict.
    - POST /items fails with 409 Conflict.
    - Catalog matching re-run fails with 409 Conflict.
    - Database records and totals remain completely unchanged.
    """
    user_uuid = uuid.UUID(TEST_USER_ID)
    log_date = date(2026, 4, 26)

    # 1. Create and confirm a draft
    analysis_id = uuid.uuid4()
    item_id = uuid.uuid4()

    async with pg17_session_factory() as session:
        session.add(seeded_catalog["chicken"])
        analysis = AIFoodAnalysis(
            id=analysis_id,
            user_id=user_uuid,
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        item = AIFoodAnalysisItem(
            id=item_id,
            ai_food_analysis_id=analysis_id,
            user_id=user_uuid,
            food_name_en="Grilled Chicken Breast",
            food_name_tr="Izgara Tavuk Göğsü",
            portion_unit="g",
            estimated_grams=Decimal("150.0"),
            candidate_food_catalog_item_id=seeded_catalog["chicken"].id,
        )
        session.add(item)
        await session.commit()

        # Confirm the draft
        payload = AIFoodAnalysisMultiConfirmRequest(
            log_date=log_date,
            meal_type="dinner",
        )
        _, initial_meals, _ = await confirm_multi_item_ai_analysis(
            session=session,
            user_id=user_uuid,
            analysis_id=analysis_id,
            data=payload,
        )
        await session.commit()
        assert len(initial_meals) == 1

    # 2. Repeated Confirmation: idempotent return of existing meal
    async with pg17_session_factory() as session:
        _, repeat_meals, _ = await confirm_multi_item_ai_analysis(
            session=session,
            user_id=user_uuid,
            analysis_id=analysis_id,
            data=payload,
        )
        assert len(repeat_meals) == 1
        assert repeat_meals[0].id == initial_meals[0].id

    # 3. PATCH after confirmation: fails with 409 Conflict
    async with pg17_session_factory() as session:
        with pytest.raises(HTTPException) as exc_patch:
            await update_ai_analysis_item(
                session=session,
                user_id=user_uuid,
                analysis_id=analysis_id,
                item_id=item_id,
                data=AIFoodAnalysisItemUpdate(estimated_grams=Decimal("250.0")),
            )
        assert exc_patch.value.status_code == status.HTTP_409_CONFLICT
        assert "Cannot edit items in an analysis that is 'confirmed'" in exc_patch.value.detail

    # 4. DELETE after confirmation: fails with 409 Conflict
    async with pg17_session_factory() as session:
        with pytest.raises(HTTPException) as exc_del:
            await delete_ai_analysis_item(
                session=session,
                user_id=user_uuid,
                analysis_id=analysis_id,
                item_id=item_id,
            )
        assert exc_del.value.status_code == status.HTTP_409_CONFLICT
        assert "Cannot delete items from an analysis that is 'confirmed'" in exc_del.value.detail

    # 5. POST new item after confirmation: fails with 409 Conflict
    async with pg17_session_factory() as session:
        with pytest.raises(HTTPException) as exc_add:
            await add_ai_analysis_item(
                session=session,
                user_id=user_uuid,
                analysis_id=analysis_id,
                data=AIFoodAnalysisItemCreate(
                    food_name_en="Post-confirm bread",
                    food_name_tr="Ekmek",
                    estimated_grams=Decimal("50.0"),
                ),
            )
        assert exc_add.value.status_code == status.HTTP_409_CONFLICT
        assert "Cannot add items to an analysis that is 'confirmed'" in exc_add.value.detail

    # 6. Re-running catalog matching via POST /match: fails with 409 Conflict
    app = create_application()

    async def override_get_db():
        async with pg17_session_factory() as s:
            yield s

    user = AuthenticatedUser(user_id=TEST_USER_ID, email="pg17_concurrency_user@calori.app")
    app.dependency_overrides[get_db_session] = override_get_db
    app.dependency_overrides[get_rls_db_session] = override_get_db
    app.dependency_overrides[get_current_user] = lambda: user

    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res_match = await client.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/match")
        assert res_match.status_code == status.HTTP_409_CONFLICT
        assert "Cannot run catalog matching on an analysis that is 'confirmed'" in res_match.json()["detail"]

    # 7. Verify zero change in database state
    async with pg17_session_factory() as session:
        meals = (
            await session.execute(
                select(MealEntry).where(MealEntry.ai_food_analysis_id == analysis_id)
            )
        ).scalars().all()
        assert len(meals) == 1
        assert meals[0].portion_grams == Decimal("150.0")

        items = (
            await session.execute(
                select(AIFoodAnalysisItem).where(AIFoodAnalysisItem.ai_food_analysis_id == analysis_id)
            )
        ).scalars().all()
        assert len(items) == 1
        assert items[0].estimated_grams == Decimal("150.0")
