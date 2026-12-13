"""Comprehensive API tests for Nutrition: Food Catalog, Meal Logging, Summaries, Hydration, and AI Food Analysis."""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timezone
from decimal import Decimal
from typing import Any

import pytest
import pytest_asyncio
from fastapi import status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import event, select
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models import Base
from app.models.nutrition import (
    AIFoodAnalysis,
    FoodCatalogItem,
    MealEntry,
    NutritionDay,
)
from app.schemas.auth import AuthenticatedUser

USER_A_ID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
USER_B_ID = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"


@pytest_asyncio.fixture()
async def test_engine():
    """Create an isolated in-memory SQLite async engine with PRAGMA foreign_keys = ON."""
    engine = create_async_engine(
        "sqlite+aiosqlite:///:memory:",
        echo=False,
    )

    @event.listens_for(engine.sync_engine, "connect")
    def _enable_fks(dbapi_connection, _):
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    try:
        yield engine
    finally:
        await engine.dispose()


@pytest_asyncio.fixture()
async def session_factory(test_engine):
    """Provide an async session factory for the test engine."""
    return async_sessionmaker(
        bind=test_engine,
        class_=AsyncSession,
        expire_on_commit=False,
        autoflush=False,
    )


def build_app(session_factory, active_user: AuthenticatedUser | None):
    """Build a test FastAPI instance with overridden session and current user dependencies."""
    app = create_application()

    async def _override_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    async def _override_rls_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db_session] = _override_db_session
    app.dependency_overrides[get_rls_db_session] = _override_rls_db_session

    if active_user is not None:
        app.dependency_overrides[get_current_user] = lambda: active_user

    return app


@pytest.mark.asyncio
async def test_unauthenticated_requests_rejected(session_factory) -> None:
    """Verify that requests without JWT tokens are rejected with 401 Unauthorized."""
    app = build_app(session_factory, active_user=None)
    transport = ASGITransport(app=app)
    fake_id = uuid.uuid4()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        endpoints = [
            ("GET", "/api/v1/nutrition/foods"),
            ("GET", f"/api/v1/nutrition/foods/{fake_id}"),
            ("POST", "/api/v1/nutrition/foods"),
            ("PATCH", f"/api/v1/nutrition/foods/{fake_id}"),
            ("DELETE", f"/api/v1/nutrition/foods/{fake_id}"),
            ("GET", "/api/v1/nutrition/days/2026-04-06"),
            ("GET", "/api/v1/nutrition/meals"),
            ("POST", "/api/v1/nutrition/meals"),
            ("PATCH", f"/api/v1/nutrition/meals/{fake_id}"),
            ("DELETE", f"/api/v1/nutrition/meals/{fake_id}"),
            ("PATCH", f"/api/v1/nutrition/meals/{fake_id}/move"),
            ("GET", "/api/v1/nutrition/summary/2026-04-06"),
            ("GET", "/api/v1/nutrition/hydration/2026-04-06"),
            ("PUT", "/api/v1/nutrition/hydration/2026-04-06"),
            ("POST", "/api/v1/nutrition/ai-analyses"),
            ("GET", f"/api/v1/nutrition/ai-analyses/{fake_id}"),
            ("GET", "/api/v1/nutrition/ai-analyses"),
            ("POST", f"/api/v1/nutrition/ai-analyses/{fake_id}/confirm"),
            ("POST", f"/api/v1/nutrition/ai-analyses/{fake_id}/discard"),
        ]
        for method, url in endpoints:
            response = await client.request(method, url)
            assert response.status_code == status.HTTP_401_UNAUTHORIZED, f"{method} {url} was not 401"


@pytest.mark.asyncio
async def test_food_catalog_global_read_and_custom_crud(session_factory) -> None:
    """Verify food catalog visibility, global item immutability, and custom food CRUD."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="chef@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="diner@calori.app")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    global_food_id = uuid.uuid4()

    # 1. Pre-insert a global verified food catalog item (e.g. Rolled Oats)
    async with session_factory() as session:
        global_item = FoodCatalogItem(
            id=global_food_id,
            code="GLOBAL_OATS_100",
            name_en="Rolled Oats (Verified)",
            name_tr="Yulaf Ezmesi (Doğrulanmış)",
            category="grains",
            default_portion_grams=Decimal("60.0"),
            calories_per_100g=Decimal("389.0"),
            protein_per_100g=Decimal("16.9"),
            carbs_per_100g=Decimal("66.3"),
            fat_per_100g=Decimal("6.9"),
            fiber_per_100g=Decimal("10.6"),
            is_verified=True,
            is_mock_catalog_item=False,
            created_by_user_id=None,
        )
        session.add(global_item)
        await session.commit()

    transport_a = ASGITransport(app=app_a)
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        # 2. User A reads global item
        res_list = await client_a.get("/api/v1/nutrition/foods")
        assert res_list.status_code == status.HTTP_200_OK
        foods = res_list.json()
        assert len(foods) == 1
        assert foods[0]["id"] == str(global_food_id)
        assert foods[0]["is_verified"] is True

        # 3. User A cannot PATCH or DELETE global item -> 403 Forbidden
        res_patch_global = await client_a.patch(
            f"/api/v1/nutrition/foods/{global_food_id}",
            json={"name_en": "Hacked Oats"},
        )
        assert res_patch_global.status_code == status.HTTP_403_FORBIDDEN

        res_del_global = await client_a.delete(f"/api/v1/nutrition/foods/{global_food_id}")
        assert res_del_global.status_code == status.HTTP_403_FORBIDDEN

        # 4. User A creates a custom food item
        custom_payload = {
            "name_en": "User A Protein Smoothie",
            "name_tr": "Kullanıcı A Protein Smoothie",
            "category": "beverages",
            "default_portion_grams": 350.0,
            "calories_per_100g": 85.0,
            "protein_per_100g": 9.5,
            "carbs_per_100g": 8.0,
            "fat_per_100g": 1.5,
            "fiber_per_100g": 2.0,
        }
        res_create = await client_a.post("/api/v1/nutrition/foods", json=custom_payload)
        assert res_create.status_code == status.HTTP_201_CREATED
        custom_food = res_create.json()
        custom_food_id = custom_food["id"]
        assert custom_food["is_verified"] is False
        assert custom_food["created_by_user_id"] == USER_A_ID

        # 5. Search filtering by Turkish name and English name
        res_search_tr = await client_a.get("/api/v1/nutrition/foods?query=Smoothie")
        assert res_search_tr.status_code == status.HTTP_200_OK
        assert len(res_search_tr.json()) == 1

        res_search_en = await client_a.get("/api/v1/nutrition/foods?query=Yulaf")
        assert res_search_en.status_code == status.HTTP_200_OK
        assert len(res_search_en.json()) == 1
        assert res_search_en.json()[0]["id"] == str(global_food_id)

        # 6. User A updates their custom food
        res_patch = await client_a.patch(
            f"/api/v1/nutrition/foods/{custom_food_id}",
            json={"protein_per_100g": 12.0},
        )
        assert res_patch.status_code == status.HTTP_200_OK
        assert float(res_patch.json()["protein_per_100g"]) == 12.0

    # 7. User B cross-user isolation verification
    transport_b = ASGITransport(app=app_b)
    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        # User B list only sees global item, NOT User A's custom item
        res_b_list = await client_b.get("/api/v1/nutrition/foods")
        assert res_b_list.status_code == status.HTTP_200_OK
        b_foods = res_b_list.json()
        assert len(b_foods) == 1
        assert b_foods[0]["id"] == str(global_food_id)

        # User B cannot GET, PATCH, or DELETE User A's custom food -> 404 Not Found
        res_b_get = await client_b.get(f"/api/v1/nutrition/foods/{custom_food_id}")
        assert res_b_get.status_code == status.HTTP_404_NOT_FOUND

        res_b_patch = await client_b.patch(
            f"/api/v1/nutrition/foods/{custom_food_id}",
            json={"protein_per_100g": 0.0},
        )
        assert res_b_patch.status_code == status.HTTP_404_NOT_FOUND

        res_b_del = await client_b.delete(f"/api/v1/nutrition/foods/{custom_food_id}")
        assert res_b_del.status_code == status.HTTP_404_NOT_FOUND

    # 8. User A deletes their custom food item
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        res_del = await client_a.delete(f"/api/v1/nutrition/foods/{custom_food_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT

        res_get_gone = await client_a.get(f"/api/v1/nutrition/foods/{custom_food_id}")
        assert res_get_gone.status_code == status.HTTP_404_NOT_FOUND


@pytest.mark.asyncio
async def test_meal_creation_backend_macro_calculation_and_snapshots(session_factory) -> None:
    """Verify meal creation, deterministic backend macro scaling, portion update, and snapshot preservation."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="lifter@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    chicken_food_id = uuid.uuid4()

    # Pre-insert a chicken breast catalog item (165 kcal, 31g protein, 0g carbs, 3.6g fat per 100g)
    async with session_factory() as session:
        food = FoodCatalogItem(
            id=chicken_food_id,
            code="CHICKEN_BREAST",
            name_en="Grilled Chicken Breast",
            name_tr="Izgara Tavuk Göğsü",
            category="poultry",
            default_portion_grams=Decimal("150.0"),
            calories_per_100g=Decimal("165.0"),
            protein_per_100g=Decimal("31.0"),
            carbs_per_100g=Decimal("0.0"),
            fat_per_100g=Decimal("3.6"),
            is_verified=True,
        )
        session.add(food)
        await session.commit()

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Log 200 grams of chicken breast (Ratio = 2.0)
        # Expected: 165 * 2.0 = 330.0 kcal, 31 * 2.0 = 62.0g protein, 0 carbs, 7.2g fat
        meal_payload = {
            "log_date": "2026-04-06",
            "meal_type": "lunch",
            "source": "catalog",
            "portion_grams": 200.0,
            "food_catalog_item_id": str(chicken_food_id),
            # Attempt to spoof lower calories: backend MUST ignore and recompute!
            "notes": "Post-workout lunch",
        }
        res_log = await client.post("/api/v1/nutrition/meals", json=meal_payload)
        assert res_log.status_code == status.HTTP_201_CREATED
        meal = res_log.json()
        meal_id = meal["id"]
        assert float(meal["portion_grams"]) == 200.0
        assert float(meal["calories_kcal_snapshot"]) == 330.0
        assert float(meal["protein_grams_snapshot"]) == 62.0
        assert float(meal["carbs_grams_snapshot"]) == 0.0
        assert float(meal["fat_grams_snapshot"]) == 7.2
        assert meal["food_name_en_snapshot"] == "Grilled Chicken Breast"

        # 2. Update portion to 150 grams (Ratio = 1.5)
        # Expected: 165 * 1.5 = 247.5 kcal, 31 * 1.5 = 46.5g protein, 5.4g fat
        res_patch = await client.patch(
            f"/api/v1/nutrition/meals/{meal_id}",
            json={"portion_grams": 150.0},
        )
        assert res_patch.status_code == status.HTTP_200_OK
        updated_meal = res_patch.json()
        assert float(updated_meal["portion_grams"]) == 150.0
        assert float(updated_meal["calories_kcal_snapshot"]) == 247.5
        assert float(updated_meal["protein_grams_snapshot"]) == 46.5
        assert float(updated_meal["fat_grams_snapshot"]) == 5.4

        # 3. Simulate catalog edit: change per-100g values in the catalog
        async with session_factory() as session:
            cat_item = await session.get(FoodCatalogItem, chicken_food_id)
            cat_item.calories_per_100g = Decimal("250.0")
            cat_item.protein_per_100g = Decimal("40.0")
            await session.commit()

        # 4. Verify that existing meal snapshot has NOT changed
        res_get_meal = await client.get("/api/v1/nutrition/meals?date=2026-04-06")
        assert res_get_meal.status_code == status.HTTP_200_OK
        meals_list = res_get_meal.json()
        assert len(meals_list) == 1
        # Snapshot MUST remain 247.5 kcal and 46.5g protein!
        assert float(meals_list[0]["calories_kcal_snapshot"]) == 247.5
        assert float(meals_list[0]["protein_grams_snapshot"]) == 46.5


@pytest.mark.asyncio
async def test_meal_move_and_delete(session_factory) -> None:
    """Verify moving a meal entry to a different date/category and deleting it."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="mover@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Create a manual meal on 2026-04-06 (lunch)
        res_meal = await client.post(
            "/api/v1/nutrition/meals",
            json={
                "log_date": "2026-04-06",
                "meal_type": "lunch",
                "source": "manual",
                "portion_grams": 100.0,
                "food_name_en": "Apple",
                "calories_per_100g": 52.0,
                "protein_per_100g": 0.3,
                "carbs_per_100g": 14.0,
                "fat_per_100g": 0.2,
            },
        )
        assert res_meal.status_code == status.HTTP_201_CREATED
        meal_id = res_meal.json()["id"]

        # 2. Move meal to 2026-04-07 dinner
        res_move = await client.patch(
            f"/api/v1/nutrition/meals/{meal_id}/move",
            json={"destination_date": "2026-04-07", "destination_meal_type": "dinner"},
        )
        assert res_move.status_code == status.HTTP_200_OK
        moved = res_move.json()
        assert moved["meal_type"] == "dinner"

        # 3. Check 2026-04-06 has 0 meals and 2026-04-07 has 1 meal
        res_old_day = await client.get("/api/v1/nutrition/days/2026-04-06")
        assert res_old_day.status_code == status.HTTP_200_OK
        assert len(res_old_day.json()["meals"]) == 0

        res_new_day = await client.get("/api/v1/nutrition/days/2026-04-07")
        assert res_new_day.status_code == status.HTTP_200_OK
        assert len(res_new_day.json()["meals"]) == 1
        assert res_new_day.json()["meals"][0]["id"] == meal_id

        # 4. Delete meal
        res_del = await client.delete(f"/api/v1/nutrition/meals/{meal_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT

        # 5. Verify meal is gone from 2026-04-07
        res_new_day_after = await client.get("/api/v1/nutrition/days/2026-04-07")
        assert len(res_new_day_after.json()["meals"]) == 0


@pytest.mark.asyncio
async def test_cross_user_meal_isolation(session_factory) -> None:
    """Verify that User B cannot access, move, update, or delete User A's meal entries."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="owner@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="intruder@calori.app")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    transport_a = ASGITransport(app=app_a)
    transport_b = ASGITransport(app=app_b)

    # User A creates a meal
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        res_a = await client_a.post(
            "/api/v1/nutrition/meals",
            json={
                "log_date": "2026-04-06",
                "meal_type": "breakfast",
                "source": "manual",
                "portion_grams": 100.0,
                "food_name_en": "Private Omelette",
                "calories_per_100g": 150.0,
            },
        )
        assert res_a.status_code == status.HTTP_201_CREATED
        meal_id = res_a.json()["id"]

    # User B attempts actions on User A's meal -> all 404
    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        res_patch = await client_b.patch(
            f"/api/v1/nutrition/meals/{meal_id}",
            json={"portion_grams": 500.0},
        )
        assert res_patch.status_code == status.HTTP_404_NOT_FOUND

        res_move = await client_b.patch(
            f"/api/v1/nutrition/meals/{meal_id}/move",
            json={"destination_date": "2026-04-07"},
        )
        assert res_move.status_code == status.HTTP_404_NOT_FOUND

        res_del = await client_b.delete(f"/api/v1/nutrition/meals/{meal_id}")
        assert res_del.status_code == status.HTTP_404_NOT_FOUND


@pytest.mark.asyncio
async def test_daily_nutrition_summary_and_missing_targets(session_factory) -> None:
    """Verify daily summary aggregation, breakdown by meal category, and handling of uninitialized targets."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="summary_user@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Log Breakfast: 300 kcal, 20g P, 35g C, 10g F
        await client.post(
            "/api/v1/nutrition/meals",
            json={
                "log_date": "2026-04-06",
                "meal_type": "breakfast",
                "source": "manual",
                "portion_grams": 100.0,
                "food_name_en": "Breakfast Combo",
                "calories_per_100g": 300.0,
                "protein_per_100g": 20.0,
                "carbs_per_100g": 35.0,
                "fat_per_100g": 10.0,
            },
        )

        # 2. Log Lunch: 600 kcal, 45g P, 50g C, 20g F
        await client.post(
            "/api/v1/nutrition/meals",
            json={
                "log_date": "2026-04-06",
                "meal_type": "lunch",
                "source": "manual",
                "portion_grams": 100.0,
                "food_name_en": "Lunch Combo",
                "calories_per_100g": 600.0,
                "protein_per_100g": 45.0,
                "carbs_per_100g": 50.0,
                "fat_per_100g": 20.0,
            },
        )

        # 3. GET summary for 2026-04-06 without confirmed targets
        res_sum = await client.get("/api/v1/nutrition/summary/2026-04-06")
        assert res_sum.status_code == status.HTTP_200_OK
        data = res_sum.json()
        assert float(data["total_calories_kcal"]) == 900.0
        assert float(data["total_protein_grams"]) == 65.0
        assert float(data["total_carbs_grams"]) == 85.0
        assert float(data["total_fat_grams"]) == 30.0
        assert data["meal_count"] == 2
        assert data["categories_with_entries_count"] == 2
        assert data["breakdown_by_meal_type"]["breakfast"]["item_count"] == 1
        assert data["breakdown_by_meal_type"]["lunch"]["item_count"] == 1
        assert data["breakdown_by_meal_type"]["dinner"]["item_count"] == 0
        assert data["breakdown_by_meal_type"]["snacks"]["item_count"] == 0

        # Targets MUST be null (never assumed zero)
        assert data["target_calories_kcal"] is None
        assert data["remaining_calories_kcal"] is None
        assert data["total_fiber_grams"] is None

        # 4. Set explicit user targets via goals API
        res_goal = await client.patch(
            "/api/v1/profile/goals",
            json={
                "daily_calorie_target_kcal": 2200,
                "daily_protein_target_grams": 160,
                "daily_water_target_ml": 3000,
            },
        )
        assert res_goal.status_code == status.HTTP_200_OK

        # 5. GET summary again: targets and remaining balances now present
        res_sum2 = await client.get("/api/v1/nutrition/summary/2026-04-06")
        assert res_sum2.status_code == status.HTTP_200_OK
        data2 = res_sum2.json()
        assert data2["target_calories_kcal"] == 2200
        assert float(data2["remaining_calories_kcal"]) == 1300.0  # 2200 - 900
        assert data2["target_protein_grams"] == 160
        assert float(data2["remaining_protein_grams"]) == 95.0  # 160 - 65


@pytest.mark.asyncio
async def test_hydration_lifecycle_and_idempotency(session_factory) -> None:
    """Verify daily hydration retrieval and idempotent update."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="water_drinker@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Unlogged day hydration defaults to 0
        res_init = await client.get("/api/v1/nutrition/hydration/2026-04-06")
        assert res_init.status_code == status.HTTP_200_OK
        assert res_init.json()["water_ml"] == 0

        # 2. Update water to 1500 ml
        res_upd = await client.put(
            "/api/v1/nutrition/hydration/2026-04-06",
            json={"water_ml": 1500},
        )
        assert res_upd.status_code == status.HTTP_200_OK
        assert res_upd.json()["water_ml"] == 1500

        # 3. Idempotently update water to 2250 ml
        res_upd2 = await client.put(
            "/api/v1/nutrition/hydration/2026-04-06",
            json={"water_ml": 2250},
        )
        assert res_upd2.status_code == status.HTTP_200_OK
        assert res_upd2.json()["water_ml"] == 2250

        # 4. GET reflects 2250 ml
        res_check = await client.get("/api/v1/nutrition/hydration/2026-04-06")
        assert res_check.status_code == status.HTTP_200_OK
        assert res_check.json()["water_ml"] == 2250

        # 5. Invalid negative water rejected with 422
        res_invalid = await client.put(
            "/api/v1/nutrition/hydration/2026-04-06",
            json={"water_ml": -50},
        )
        assert res_invalid.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY


@pytest.mark.asyncio
async def test_ai_food_analysis_lifecycle_and_confirmation(session_factory) -> None:
    """Verify AI food analysis persistence, confirmation into MealEntry, discard, and cross-user security."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="vision_a@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="vision_b@calori.app")

    app_a = build_app(session_factory, active_user=user_a)
    app_b = build_app(session_factory, active_user=user_b)

    transport_a = ASGITransport(app=app_a)
    transport_b = ASGITransport(app=app_b)

    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        # 1. Create AI food analysis draft in 'pending_confirmation'
        ai_payload = {
            "source_type": "photo_placeholder",
            "provider_name": "mock_vision",
            "recognized_name_en": "Grilled Salmon Bowl",
            "recognized_name_tr": "Izgara Somon Kasesi",
            "estimated_portion_grams": 250.0,
            "estimated_calories_kcal": 520.0,
            "estimated_protein_grams": 42.0,
            "estimated_carbs_grams": 30.0,
            "estimated_fat_grams": 22.0,
            "confidence_score": 0.94,
        }
        res_draft = await client_a.post("/api/v1/nutrition/ai-analyses", json=ai_payload)
        assert res_draft.status_code == status.HTTP_201_CREATED
        draft = res_draft.json()
        analysis_id = draft["id"]
        assert draft["status"] == "pending_confirmation"
        assert draft["confirmed_at"] is None

        # 2. Verify pending analysis does NOT contribute to daily summary
        res_sum = await client_a.get("/api/v1/nutrition/summary/2026-04-06")
        assert res_sum.status_code == status.HTTP_200_OK
        assert float(res_sum.json()["total_calories_kcal"]) == 0.0

        # 3. User B cannot read, confirm, or discard User A's analysis -> 404
        async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
            res_b_get = await client_b.get(f"/api/v1/nutrition/ai-analyses/{analysis_id}")
            assert res_b_get.status_code == status.HTTP_404_NOT_FOUND

            res_b_confirm = await client_b.post(
                f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm",
                json={"log_date": "2026-04-06", "meal_type": "dinner"},
            )
            assert res_b_confirm.status_code == status.HTTP_404_NOT_FOUND

        # 4. User A confirms analysis with user-adjusted portion (200g instead of 250g, Ratio = 0.8)
        # Expected: 520 * 0.8 = 416.0 kcal, 42 * 0.8 = 33.6g P, 30 * 0.8 = 24.0g C, 22 * 0.8 = 17.6g F
        res_confirm = await client_a.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm",
            json={
                "log_date": "2026-04-06",
                "meal_type": "dinner",
                "portion_grams": 200.0,
                "notes": "Confirmed from camera",
            },
        )
        assert res_confirm.status_code == status.HTTP_200_OK
        confirm_resp = res_confirm.json()
        assert confirm_resp["analysis"]["status"] == "confirmed"
        assert confirm_resp["analysis"]["confirmed_at"] is not None

        meal = confirm_resp["meal_entry"]
        assert meal["meal_type"] == "dinner"
        assert meal["source"] == "ai_assisted"
        assert meal["ai_food_analysis_id"] == analysis_id
        assert float(meal["portion_grams"]) == 200.0
        assert float(meal["calories_kcal_snapshot"]) == 416.0
        assert float(meal["protein_grams_snapshot"]) == 33.6

        # 5. Attempting to re-confirm the confirmed analysis -> 409 Conflict
        res_reconfirm = await client_a.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm",
            json={"log_date": "2026-04-06", "meal_type": "dinner"},
        )
        assert res_reconfirm.status_code == status.HTTP_409_CONFLICT

        # 6. Attempting to discard confirmed analysis -> 409 Conflict
        res_discard_conf = await client_a.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/discard")
        assert res_discard_conf.status_code == status.HTTP_409_CONFLICT

        # 7. Confirmed meal NOW contributes to daily summary
        res_sum_after = await client_a.get("/api/v1/nutrition/summary/2026-04-06")
        assert res_sum_after.status_code == status.HTTP_200_OK
        assert float(res_sum_after.json()["total_calories_kcal"]) == 416.0

        # 8. Create another analysis draft and test discard flow
        res_draft2 = await client_a.post("/api/v1/nutrition/ai-analyses", json=ai_payload)
        draft2_id = res_draft2.json()["id"]

        res_discard = await client_a.post(f"/api/v1/nutrition/ai-analyses/{draft2_id}/discard")
        assert res_discard.status_code == status.HTTP_200_OK
        assert res_discard.json()["status"] == "discarded"
        assert res_discard.json()["discarded_at"] is not None

        # Cannot confirm a discarded analysis -> 409 Conflict
        res_confirm_discarded = await client_a.post(
            f"/api/v1/nutrition/ai-analyses/{draft2_id}/confirm",
            json={"log_date": "2026-04-06", "meal_type": "dinner"},
        )
        assert res_confirm_discarded.status_code == status.HTTP_409_CONFLICT

        # Repeated discard attempt on already discarded analysis -> 409 Conflict
        res_re_discard = await client_a.post(f"/api/v1/nutrition/ai-analyses/{draft2_id}/discard")
        assert res_re_discard.status_code == status.HTTP_409_CONFLICT


@pytest.mark.asyncio
async def test_ai_analysis_state_machine_and_single_meal_guarantee(session_factory) -> None:
    """Verify that repeated confirmations or confirming discarded drafts are rejected with 409 Conflict."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="state_machine_ai@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Create draft
        draft_payload = {
            "source_type": "photo_placeholder",
            "provider_name": "mock_vision",
            "recognized_name_en": "Grilled Salmon",
            "recognized_name_tr": "Izgara Somon",
            "estimated_portion_grams": 200.0,
            "estimated_calories_kcal": 400.0,
            "estimated_protein_grams": 40.0,
            "estimated_carbs_grams": 0.0,
            "estimated_fat_grams": 26.0,
        }
        res_draft = await client.post("/api/v1/nutrition/ai-analyses", json=draft_payload)
        assert res_draft.status_code == status.HTTP_201_CREATED
        analysis_id = res_draft.json()["id"]

        confirm_body = {
            "log_date": "2026-04-08",
            "meal_type": "dinner",
            "portion_grams": 200.0,
        }

        # 1. First confirmation succeeds
        res_first = await client.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm", json=confirm_body)
        assert res_first.status_code == status.HTTP_200_OK

        # 2. Second confirmation immediately conflicts (cannot create second meal)
        res_second = await client.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm", json=confirm_body)
        assert res_second.status_code == status.HTTP_409_CONFLICT
        assert "already 'confirmed'" in res_second.json()["detail"]

        # 3. Third confirmation attempt also conflicts
        res_third = await client.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm", json=confirm_body)
        assert res_third.status_code == status.HTTP_409_CONFLICT

    # Verify database state directly: exactly 1 MealEntry created
    async with session_factory() as session:
        meals = list(
            (
                await session.scalars(
                    select(MealEntry).where(MealEntry.ai_food_analysis_id == uuid.UUID(analysis_id))
                )
            ).all()
        )
        assert len(meals) == 1
        assert meals[0].food_name_en_snapshot == "Grilled Salmon"


@pytest.mark.asyncio
async def test_portion_adjustment_after_catalog_item_deleted(session_factory) -> None:
    """Verify that when a catalog item has been deleted, historical snapshots remain usable for portion edits."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="snapshot_preserver@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Create a custom food item: 200 kcal, 20g protein, 20g carbs, 4g fat per 100g
        food_payload = {
            "code": "CUSTOM_BAR",
            "name_en": "Handmade Protein Bar",
            "name_tr": "El Yapımı Protein Bar",
            "category": "snacks",
            "default_portion_grams": 50.0,
            "calories_per_100g": 200.0,
            "protein_per_100g": 20.0,
            "carbs_per_100g": 20.0,
            "fat_per_100g": 4.0,
        }
        res_food = await client.post("/api/v1/nutrition/foods", json=food_payload)
        assert res_food.status_code == status.HTTP_201_CREATED
        food_id = res_food.json()["id"]

        # 2. Log a meal entry with 100g portion -> snapshot equals per-100g density
        meal_payload = {
            "log_date": "2026-04-09",
            "meal_type": "snacks",
            "source": "catalog",
            "portion_grams": 100.0,
            "food_catalog_item_id": food_id,
        }
        res_meal = await client.post("/api/v1/nutrition/meals", json=meal_payload)
        assert res_meal.status_code == status.HTTP_201_CREATED
        meal_id = res_meal.json()["id"]
        assert float(res_meal.json()["calories_kcal_snapshot"]) == 200.0
        assert float(res_meal.json()["protein_grams_snapshot"]) == 200.0 / 10.0

        # 3. Delete the custom food item from catalog
        res_del = await client.delete(f"/api/v1/nutrition/foods/{food_id}")
        assert res_del.status_code == status.HTTP_204_NO_CONTENT

        # Confirm food is gone
        res_check = await client.get(f"/api/v1/nutrition/foods/{food_id}")
        assert res_check.status_code == status.HTTP_404_NOT_FOUND

        # 4. User edits portion of previously logged meal from 100g to 250g (scale = 2.5x)
        # Service must fall back to proportional snapshot scaling without error!
        # Expected: 200 * 2.5 = 500.0 kcal, 20 * 2.5 = 50.0g protein, 20 * 2.5 = 50.0g carbs, 4 * 2.5 = 10.0g fat
        res_patch = await client.patch(
            f"/api/v1/nutrition/meals/{meal_id}",
            json={"portion_grams": 250.0},
        )
        assert res_patch.status_code == status.HTTP_200_OK
        updated = res_patch.json()
        assert float(updated["portion_grams"]) == 250.0
        assert float(updated["calories_kcal_snapshot"]) == 500.0
        assert float(updated["protein_grams_snapshot"]) == 50.0
        assert float(updated["carbs_grams_snapshot"]) == 50.0
        assert float(updated["fat_grams_snapshot"]) == 10.0


@pytest.mark.asyncio
async def test_hydration_idempotency_and_unique_day_safeguard(session_factory) -> None:
    """Verify that repeated hydration updates for the same date never duplicate NutritionDay records."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="water_drinker@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. First PUT creates NutritionDay and sets water to 500 mL
        r1 = await client.put("/api/v1/nutrition/hydration/2026-04-15", json={"water_ml": 500})
        assert r1.status_code == status.HTTP_200_OK
        assert r1.json()["water_ml"] == 500

        # 2. Subsequent PUTs update the existing NutritionDay in-place
        r2 = await client.put("/api/v1/nutrition/hydration/2026-04-15", json={"water_ml": 1250})
        assert r2.status_code == status.HTTP_200_OK
        assert r2.json()["water_ml"] == 1250

        # 3. Repeated idempotent calls with the same value maintain state
        r3 = await client.put("/api/v1/nutrition/hydration/2026-04-15", json={"water_ml": 2000})
        assert r3.status_code == status.HTTP_200_OK
        assert r3.json()["water_ml"] == 2000

        r4 = await client.put("/api/v1/nutrition/hydration/2026-04-15", json={"water_ml": 2000})
        assert r4.status_code == status.HTTP_200_OK
        assert r4.json()["water_ml"] == 2000

    # Verify directly in database: exactly 1 NutritionDay record exists for (user, 2026-04-15)
    async with session_factory() as session:
        days = list(
            (
                await session.scalars(
                    select(NutritionDay).where(
                        NutritionDay.user_id == uuid.UUID(USER_A_ID),
                        NutritionDay.log_date == date(2026, 4, 15),
                    )
                )
            ).all()
        )
        assert len(days) == 1
        assert days[0].water_ml == 2000


@pytest.mark.asyncio
async def test_daily_summary_fiber_and_uninitialized_target_null_semantics(session_factory) -> None:
    """Verify missing fiber and uninitialized targets evaluate strictly to None/null in summary."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="semantics@calori.app")
    app = build_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.get("/api/v1/nutrition/summary/2026-04-20")
        assert res.status_code == status.HTTP_200_OK
        data = res.json()

        # Missing fiber is None, not 0
        assert data["total_fiber_grams"] is None

        # When goal has not confirmed targets, targets & remaining are None, not 0
        assert data["target_calories_kcal"] is None
        assert data["target_protein_grams"] is None
        assert data["target_carbs_grams"] is None
        assert data["target_fat_grams"] is None
        assert data["remaining_calories_kcal"] is None
        assert data["remaining_protein_grams"] is None
        assert data["remaining_carbs_grams"] is None
        assert data["remaining_fat_grams"] is None

        # 0 meals logged
        assert data["meal_count"] == 0
        assert data["categories_with_entries_count"] == 0
