"""Integration and Unit Tests for Multi-Item Food Review, Catalog Matching & Atomic Confirmation (Package 5C).

Verifies:
1. Catalog Matching Engine:
   - Exact bilingual name matching (English & Turkish).
   - Preparation state sensitivity (grilled bonus, raw vs cooked conflict penalty).
   - Low similarity food classified as 'unmatched' without hallucinated entries.
   - Verified catalog items prioritized over unverified items.
2. Multi-Item Review Endpoints:
   - GET /api/v1/nutrition/ai-analyses/{analysis_id} returns items with candidates.
   - POST /api/v1/nutrition/ai-analyses/{analysis_id}/match triggers matching.
   - POST /api/v1/nutrition/ai-analyses/{analysis_id}/items adds item to draft.
   - PATCH /api/v1/nutrition/ai-analyses/{analysis_id}/items/{item_id} updates portion/catalog item.
   - DELETE /api/v1/nutrition/ai-analyses/{analysis_id}/items/{item_id} removes item from draft.
3. Atomic Confirmation:
   - Atomically logs all items into MealEntry records.
   - Updates NutritionDay totals and transitions FSM status from no_records to partial.
   - Row-locking & status guard: already confirmed analysis is idempotent; non-pending fails with 409.
   - Portion & Nutrient Discipline: rejects unknown portions (estimated_grams is None) with 422.
   - Rejection causes complete transaction rollback with ZERO meal entries created.
4. Multi-Tenant Security & Isolation:
   - User B cannot view, edit, or confirm User A's draft.
"""

from __future__ import annotations

import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timezone
from decimal import Decimal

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
    AIFoodAnalysisItem,
    FoodCatalogItem,
    MealEntry,
    NutritionDay,
)
from app.models.user_profile import UserProfile
from app.schemas.auth import AuthenticatedUser
from app.services.nutrition_catalog_matcher import (
    compute_match_score,
    find_catalog_matches_for_item,
)

USER_A_ID = "11111111-1111-1111-1111-111111111111"
USER_B_ID = "22222222-2222-2222-2222-222222222222"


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


def build_test_app(session_factory, active_user: AuthenticatedUser | None):
    """Build a test FastAPI instance with overridden session and auth."""
    app = create_application()

    async def _override_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            try:
                yield session
            except Exception:
                await session.rollback()
                raise

    async def _override_current_user() -> AuthenticatedUser:
        if active_user is None:
            raise pytest.fail("Unexpected call to get_current_user while unauthenticated")
        return active_user

    app.dependency_overrides[get_db_session] = _override_db_session
    app.dependency_overrides[get_rls_db_session] = _override_db_session
    if active_user is not None:
        app.dependency_overrides[get_current_user] = _override_current_user

    return app


async def seed_users_and_catalog(session: AsyncSession) -> dict[str, FoodCatalogItem]:
    """Seed test user profiles and verified catalog items."""
    user_a = UserProfile(
        id=uuid.UUID(USER_A_ID),
        email="usera@calori.app",
    )
    user_b = UserProfile(
        id=uuid.UUID(USER_B_ID),
        email="userb@calori.app",
    )
    session.add_all([user_a, user_b])

    # Verified Catalog Items
    chicken_grilled = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Grilled Chicken Breast",
        name_tr="Izgara Tavuk Göğsü",
        category="Poultry",
        default_portion_grams=Decimal("150.0"),
        calories_per_100g=Decimal("165.0"),
        protein_per_100g=Decimal("31.0"),
        carbs_per_100g=Decimal("0.0"),
        fat_per_100g=Decimal("3.6"),
        is_verified=True,
    )
    chicken_raw = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Raw Chicken Breast",
        name_tr="Çiğ Tavuk Göğsü",
        category="Poultry",
        default_portion_grams=Decimal("150.0"),
        calories_per_100g=Decimal("120.0"),
        protein_per_100g=Decimal("22.5"),
        carbs_per_100g=Decimal("0.0"),
        fat_per_100g=Decimal("2.6"),
        is_verified=True,
    )
    white_rice = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Cooked White Rice",
        name_tr="Pişmiş Beyaz Pirinç",
        category="Grains",
        default_portion_grams=Decimal("180.0"),
        calories_per_100g=Decimal("130.0"),
        protein_per_100g=Decimal("2.7"),
        carbs_per_100g=Decimal("28.2"),
        fat_per_100g=Decimal("0.3"),
        is_verified=True,
    )
    salad = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Mixed Green Salad",
        name_tr="Karışık Yeşil Salata",
        category="Salad",
        default_portion_grams=Decimal("120.0"),
        calories_per_100g=Decimal("25.0"),
        protein_per_100g=Decimal("1.5"),
        carbs_per_100g=Decimal("4.0"),
        fat_per_100g=Decimal("0.5"),
        is_verified=True,
    )

    session.add_all([chicken_grilled, chicken_raw, white_rice, salad])
    await session.commit()

    return {
        "chicken_grilled": chicken_grilled,
        "chicken_raw": chicken_raw,
        "white_rice": white_rice,
        "salad": salad,
    }


# ==============================================================================
# 1. Catalog Matcher Service Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_catalog_matching_exact_fuzzy_and_preparation_states(session_factory) -> None:
    """Test bilingual matching, preparation state sensitivity, and raw vs cooked conflict penalty."""
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        # 1. Exact match on Turkish name
        score_tr, match_tr = compute_match_score(
            detected_en="Grilled Chicken Breast",
            detected_tr="Izgara Tavuk Göğsü",
            preparation_state="grilled",
            catalog_item=catalog["chicken_grilled"],
        )
        assert score_tr >= 0.95
        assert match_tr == "exact"

        # 2. Preparation state conflict: detected is 'grilled', catalog is 'Raw Chicken'
        score_conflict, match_conflict = compute_match_score(
            detected_en="Grilled Chicken Breast",
            detected_tr="Izgara Tavuk Göğsü",
            preparation_state="grilled",
            catalog_item=catalog["chicken_raw"],
        )
        # Should be penalized due to raw vs cooked conflict
        assert score_conflict < 0.70
        assert match_conflict != "exact"

        # 3. Preparation state conflict: detected is 'raw', catalog is 'Cooked White Rice'
        score_raw_vs_cooked, _ = compute_match_score(
            detected_en="Raw Rice",
            detected_tr="Çiğ Pirinç",
            preparation_state="raw",
            catalog_item=catalog["white_rice"],
        )
        assert score_raw_vs_cooked < 0.70

        # 4. Completely unrelated food yields unmatched
        score_unrelated, match_unrelated = compute_match_score(
            detected_en="Chocolate Ice Cream",
            detected_tr="Çikolatalı Dondurma",
            preparation_state="unknown",
            catalog_item=catalog["chicken_grilled"],
        )
        assert score_unrelated < 0.45
        assert match_unrelated == "unmatched"

        # 5. DB query matching helper
        matches = await find_catalog_matches_for_item(
            session=session,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Grilled Chicken Breast",
            food_name_tr="Izgara Tavuk Göğsü",
            preparation_state="grilled",
        )
        assert len(matches) >= 1
        assert matches[0].food_catalog_item_id == catalog["chicken_grilled"].id
        assert matches[0].match_type == "exact"


def test_catalog_matching_threshold_boundaries_and_penalties(monkeypatch) -> None:
    """Verify exact thresholds, boundary transitions, preparation bonuses and penalties.

    Exact Code Thresholds:
    - exact_threshold = 0.90 (final_score >= 0.90 -> 'exact')
    - min_score = 0.45 (0.45 <= final_score < 0.90 -> 'fuzzy', final_score < 0.45 -> 'unmatched')
    - preparation matching bonus: +0.08
    - preparation conflict penalty: -0.35
    - verified catalog bonus: +0.02
    """
    # 1. Verification of exact bonus/penalty values
    item_unverified = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Chicken Meat",
        name_tr="Tavuk Eti",
        category="Poultry",
        default_portion_grams=Decimal("100.0"),
        calories_per_100g=Decimal("150.0"),
        protein_per_100g=Decimal("20.0"),
        carbs_per_100g=Decimal("0.0"),
        fat_per_100g=Decimal("5.0"),
        is_verified=False,
    )
    item_verified = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Chicken Meat",
        name_tr="Tavuk Eti",
        category="Poultry",
        default_portion_grams=Decimal("100.0"),
        calories_per_100g=Decimal("150.0"),
        protein_per_100g=Decimal("20.0"),
        carbs_per_100g=Decimal("0.0"),
        fat_per_100g=Decimal("5.0"),
        is_verified=True,
    )

    # Verified bonus (+0.02)
    s_unver, _ = compute_match_score("Chicken", "Tavuk", "unknown", item_unverified)
    s_ver, _ = compute_match_score("Chicken", "Tavuk", "unknown", item_verified)
    assert round(s_ver - s_unver, 3) == 0.02

    # Preparation matching bonus (+0.08)
    item_grilled = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Grilled Chicken Meat",
        name_tr="Izgara Tavuk Eti",
        category="Poultry",
        default_portion_grams=Decimal("100.0"),
        calories_per_100g=Decimal("150.0"),
        protein_per_100g=Decimal("20.0"),
        carbs_per_100g=Decimal("0.0"),
        fat_per_100g=Decimal("5.0"),
        is_verified=False,
    )
    s_neutral, _ = compute_match_score("Chicken Meat", "Tavuk Eti", "unknown", item_grilled)
    s_bonus, _ = compute_match_score("Chicken Meat", "Tavuk Eti", "grilled", item_grilled)
    assert round(s_bonus - s_neutral, 3) == 0.08

    # Preparation conflict penalty (-0.35)
    item_raw = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Raw Chicken Meat",
        name_tr="Çiğ Tavuk Eti",
        category="Poultry",
        default_portion_grams=Decimal("100.0"),
        calories_per_100g=Decimal("150.0"),
        protein_per_100g=Decimal("20.0"),
        carbs_per_100g=Decimal("0.0"),
        fat_per_100g=Decimal("5.0"),
        is_verified=False,
    )
    s_raw_neutral, _ = compute_match_score("Chicken Meat", "Tavuk Eti", "unknown", item_raw)
    s_raw_conflict, _ = compute_match_score("Chicken Meat", "Tavuk Eti", "grilled", item_raw)
    assert round(s_raw_neutral - s_raw_conflict, 3) == 0.35

    # 2. Boundary transitions immediately below, equal to, and above thresholds
    cat_item = FoodCatalogItem(
        id=uuid.uuid4(),
        name_en="Apple Banana Orange",
        name_tr="Elma Muz Portakal",
        category="Fruit",
        default_portion_grams=Decimal("100.0"),
        calories_per_100g=Decimal("50.0"),
        protein_per_100g=Decimal("1.0"),
        carbs_per_100g=Decimal("10.0"),
        fat_per_100g=Decimal("0.0"),
        is_verified=False,
    )
    # Score for ("Apple Banana Fruit") with ("Apple Banana Orange") is 4/6 = 0.667
    base_score, _ = compute_match_score("Apple Banana Fruit", "Elma Muz Meyve", "unknown", cat_item)
    assert base_score == 0.667

    from app.core.config import Settings
    import app.services.nutrition_catalog_matcher as matcher

    # (A) Boundary at min_score (0.667):
    # Below: threshold = 0.668 -> score (0.667) is below threshold -> 'unmatched'
    class S_BelowMin(Settings):
        CATALOG_MATCH_MIN_SCORE: float = 0.668
        CATALOG_MATCH_EXACT_THRESHOLD: float = 0.90
    monkeypatch.setattr(matcher, "get_settings", lambda: S_BelowMin())
    _, type_below_min = compute_match_score("Apple Banana Fruit", "Elma Muz Meyve", "unknown", cat_item)
    assert type_below_min == "unmatched"

    # Equal: threshold = 0.667 -> score (0.667) is equal to threshold -> 'fuzzy'
    class S_EqualMin(Settings):
        CATALOG_MATCH_MIN_SCORE: float = 0.667
        CATALOG_MATCH_EXACT_THRESHOLD: float = 0.90
    monkeypatch.setattr(matcher, "get_settings", lambda: S_EqualMin())
    _, type_equal_min = compute_match_score("Apple Banana Fruit", "Elma Muz Meyve", "unknown", cat_item)
    assert type_equal_min == "fuzzy"

    # Above: threshold = 0.666 -> score (0.667) is above threshold -> 'fuzzy'
    class S_AboveMin(Settings):
        CATALOG_MATCH_MIN_SCORE: float = 0.666
        CATALOG_MATCH_EXACT_THRESHOLD: float = 0.90
    monkeypatch.setattr(matcher, "get_settings", lambda: S_AboveMin())
    _, type_above_min = compute_match_score("Apple Banana Fruit", "Elma Muz Meyve", "unknown", cat_item)
    assert type_above_min == "fuzzy"

    # (B) Boundary at exact_threshold (0.667):
    # Below: threshold = 0.668 -> score (0.667) is below threshold -> 'fuzzy'
    class S_BelowExact(Settings):
        CATALOG_MATCH_MIN_SCORE: float = 0.45
        CATALOG_MATCH_EXACT_THRESHOLD: float = 0.668
    monkeypatch.setattr(matcher, "get_settings", lambda: S_BelowExact())
    _, type_below_exact = compute_match_score("Apple Banana Fruit", "Elma Muz Meyve", "unknown", cat_item)
    assert type_below_exact == "fuzzy"

    # Equal: threshold = 0.667 -> score (0.667) is equal to threshold -> 'exact'
    class S_EqualExact(Settings):
        CATALOG_MATCH_MIN_SCORE: float = 0.45
        CATALOG_MATCH_EXACT_THRESHOLD: float = 0.667
    monkeypatch.setattr(matcher, "get_settings", lambda: S_EqualExact())
    _, type_equal_exact = compute_match_score("Apple Banana Fruit", "Elma Muz Meyve", "unknown", cat_item)
    assert type_equal_exact == "exact"

    # Above: threshold = 0.666 -> score (0.667) is above threshold -> 'exact'
    class S_AboveExact(Settings):
        CATALOG_MATCH_MIN_SCORE: float = 0.45
        CATALOG_MATCH_EXACT_THRESHOLD: float = 0.666
    monkeypatch.setattr(matcher, "get_settings", lambda: S_AboveExact())
    _, type_above_exact = compute_match_score("Apple Banana Fruit", "Elma Muz Meyve", "unknown", cat_item)
    assert type_above_exact == "exact"


# ==============================================================================
# 2. Multi-Item Review Endpoints & Item CRUD
# ==============================================================================


@pytest.mark.asyncio
async def test_review_endpoints_get_match_and_item_crud(session_factory) -> None:
    """Test GET draft detail, catalog matching trigger, and item CRUD operations."""
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        # Create multi-item analysis draft
        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            model_name="mock-model",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        item1 = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Grilled Chicken Breast",
            food_name_tr="Izgara Tavuk Göğsü",
            portion_unit="portion",
            estimated_portion_quantity=Decimal("1.0"),
            estimated_grams=Decimal("150.0"),
            preparation_state="grilled",
            confidence_score=Decimal("0.95"),
        )
        item2 = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Cooked White Rice",
            food_name_tr="Pişmiş Beyaz Pirinç",
            portion_unit="cup",
            estimated_portion_quantity=Decimal("1.0"),
            estimated_grams=Decimal("180.0"),
            preparation_state="cooked",
            confidence_score=Decimal("0.90"),
        )
        session.add_all([item1, item2])
        await session.commit()
        analysis_id = str(analysis.id)
        item1_id = str(item1.id)

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. GET analysis detail with items and candidates
        get_res = await client.get(f"/api/v1/nutrition/ai-analyses/{analysis_id}")
        assert get_res.status_code == status.HTTP_200_OK
        data = get_res.json()
        assert data["id"] == analysis_id
        assert len(data["items"]) == 2
        # Candidates should be populated
        chicken_item = next(i for i in data["items"] if i["id"] == item1_id)
        assert len(chicken_item["match_candidates"]) >= 1
        assert chicken_item["match_candidates"][0]["match_type"] == "exact"

        # 2. POST match endpoint (explicit catalog matching refresh & auto-link)
        match_res = await client.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/match")
        assert match_res.status_code == status.HTTP_200_OK
        match_data = match_res.json()
        assert len(match_data["items"]) == 2

        # 3. PATCH item: update portion and preparation state
        patch_res = await client.patch(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/items/{item1_id}",
            json={
                "estimated_grams": 200.0,
                "portion_unit": "g",
                "candidate_food_catalog_item_id": str(catalog["chicken_grilled"].id),
            },
        )
        assert patch_res.status_code == status.HTTP_200_OK
        patched_item = patch_res.json()
        assert Decimal(str(patched_item["estimated_grams"])) == Decimal("200.0")
        assert patched_item["candidate_food_catalog_item_id"] == str(catalog["chicken_grilled"].id)

        # 4. POST add item to draft (e.g. user manually adds salad)
        add_res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/items",
            json={
                "food_name_en": "Mixed Green Salad",
                "food_name_tr": "Karışık Yeşil Salata",
                "estimated_grams": 100.0,
                "portion_unit": "g",
                "preparation_state": "raw",
                "candidate_food_catalog_item_id": str(catalog["salad"].id),
            },
        )
        assert add_res.status_code == status.HTTP_201_CREATED
        new_item_id = add_res.json()["id"]

        # 5. DELETE item from draft
        del_res = await client.delete(f"/api/v1/nutrition/ai-analyses/{analysis_id}/items/{new_item_id}")
        assert del_res.status_code == status.HTTP_204_NO_CONTENT

        # Verify remaining item count is 2
        verify_res = await client.get(f"/api/v1/nutrition/ai-analyses/{analysis_id}")
        assert len(verify_res.json()["items"]) == 2


# ==============================================================================
# 3. Atomic Multi-Item Confirmation & Rollback Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_atomic_multi_item_confirmation_success(session_factory) -> None:
    """Verify atomic confirmation creates MealEntry records, updates NutritionDay, and transitions FSM."""
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        item1 = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Grilled Chicken Breast",
            food_name_tr="Izgara Tavuk Göğsü",
            portion_unit="g",
            estimated_grams=Decimal("200.0"),
            candidate_food_catalog_item_id=catalog["chicken_grilled"].id,
            preparation_state="grilled",
        )
        item2 = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Cooked White Rice",
            food_name_tr="Pişmiş Beyaz Pirinç",
            portion_unit="g",
            estimated_grams=Decimal("150.0"),
            candidate_food_catalog_item_id=catalog["white_rice"].id,
            preparation_state="cooked",
        )
        session.add_all([item1, item2])
        await session.commit()
        analysis_id = str(analysis.id)

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        confirm_payload = {
            "log_date": "2026-04-10",
            "meal_type": "lunch",
            "notes": "Post-workout lunch",
        }
        res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json=confirm_payload,
        )
        assert res.status_code == status.HTTP_200_OK
        data = res.json()

        # Check analysis status
        assert data["analysis"]["status"] == "confirmed"
        assert data["analysis"]["confirmed_at"] is not None

        # Check meal entries (2 items created)
        assert len(data["meal_entries"]) == 2
        # Check scaled macros for 200g chicken (165 kcal * 2 = 330 kcal, 31g prot * 2 = 62g)
        chicken_entry = next(m for m in data["meal_entries"] if "Chicken" in m["food_name_en_snapshot"])
        assert Decimal(str(chicken_entry["calories_kcal_snapshot"])) == Decimal("330.00")
        assert Decimal(str(chicken_entry["protein_grams_snapshot"])) == Decimal("62.00")
        assert chicken_entry["source"] == "ai_assisted"
        assert chicken_entry["ai_food_analysis_id"] == analysis_id

        # Verify NutritionDay logging status transitioned to partial
        assert data["nutrition_day_summary"]["logging_status"] == "partial"
        assert data["nutrition_day_summary"]["meal_count"] == 2

    # Verify Idempotency: calling confirm-multi a second time returns existing entries without duplicating
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res_repeat = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json=confirm_payload,
        )
        assert res_repeat.status_code == status.HTTP_200_OK
        assert len(res_repeat.json()["meal_entries"]) == 2

    # Verify in DB directly
    async with session_factory() as session:
        meals_stmt = select(MealEntry).where(MealEntry.ai_food_analysis_id == uuid.UUID(analysis_id))
        meals = (await session.execute(meals_stmt)).scalars().all()
        assert len(meals) == 2


@pytest.mark.asyncio
async def test_confirmation_fails_on_unknown_portion_or_missing_catalog(session_factory) -> None:
    """Verify portion & nutrient discipline: unknown portion or unlinked catalog item halts confirmation."""
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        # Item with unknown portion
        item_unknown = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Green Salad",
            food_name_tr="Yeşil Salata",
            portion_unit="unknown",
            estimated_grams=None,  # Unknown!
            candidate_food_catalog_item_id=catalog["salad"].id,
        )
        session.add(item_unknown)
        await session.commit()
        analysis_id = str(analysis.id)

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json={"log_date": "2026-04-10", "meal_type": "lunch"},
        )
        assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "requires a valid portion" in res.json()["detail"]

    # Verify Full Rollback: zero MealEntry records created
    async with session_factory() as session:
        meals_stmt = select(MealEntry).where(MealEntry.ai_food_analysis_id == uuid.UUID(analysis_id))
        meals = (await session.execute(meals_stmt)).scalars().all()
        assert len(meals) == 0

        # Analysis remains in pending_confirmation
        an_stmt = select(AIFoodAnalysis).where(AIFoodAnalysis.id == uuid.UUID(analysis_id))
        db_analysis = await session.scalar(an_stmt)
        assert db_analysis.status == "pending_confirmation"


@pytest.mark.asyncio
async def test_cross_user_isolation(session_factory) -> None:
    """Verify that User B cannot access, modify, or confirm User A's draft."""
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        item = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Grilled Chicken",
            food_name_tr="Izgara Tavuk",
            portion_unit="g",
            estimated_grams=Decimal("150.0"),
            candidate_food_catalog_item_id=catalog["chicken_grilled"].id,
        )
        session.add(item)
        await session.commit()
        analysis_id = str(analysis.id)
        item_id = str(item.id)

    # Act as User B
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="userb@calori.app")
    app_b = build_test_app(session_factory, active_user=user_b)
    transport_b = ASGITransport(app=app_b)

    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        # User B cannot GET User A's draft
        res_get = await client_b.get(f"/api/v1/nutrition/ai-analyses/{analysis_id}")
        assert res_get.status_code == status.HTTP_404_NOT_FOUND

        # User B cannot PATCH User A's draft item
        res_patch = await client_b.patch(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/items/{item_id}",
            json={"estimated_grams": 250.0},
        )
        assert res_patch.status_code == status.HTTP_404_NOT_FOUND

        # User B cannot DELETE User A's draft item
        res_del = await client_b.delete(f"/api/v1/nutrition/ai-analyses/{analysis_id}/items/{item_id}")
        assert res_del.status_code == status.HTTP_404_NOT_FOUND

        # User B cannot confirm User A's draft
        res_confirm = await client_b.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json={"log_date": "2026-04-10", "meal_type": "lunch"},
        )
        assert res_confirm.status_code == status.HTTP_404_NOT_FOUND


@pytest.mark.asyncio
async def test_one_invalid_item_rolls_back_entire_multi_item_transaction(session_factory) -> None:
    """Verify that if even one item in a multi-item draft has an invalid portion,

    the entire confirmation transaction fails with 422 and ZERO meal entries are created.
    """
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        # Item 1: Valid portion and catalog match
        item1 = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Grilled Chicken Breast",
            food_name_tr="Izgara Tavuk Göğsü",
            portion_unit="g",
            estimated_grams=Decimal("150.0"),
            candidate_food_catalog_item_id=catalog["chicken_grilled"].id,
        )
        # Item 2: Invalid portion (None / unknown)
        item2 = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Green Salad",
            food_name_tr="Yeşil Salata",
            portion_unit="g",
            estimated_grams=None,  # Missing!
            candidate_food_catalog_item_id=catalog["salad"].id,
        )
        session.add_all([item1, item2])
        await session.commit()
        analysis_id = str(analysis.id)

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json={"log_date": "2026-04-10", "meal_type": "lunch"},
        )
        assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "requires a valid portion in grams" in res.json()["detail"]

    # Invariant: ZERO MealEntry records created for ANY item in this draft
    async with session_factory() as session:
        meals_stmt = select(MealEntry).where(MealEntry.ai_food_analysis_id == uuid.UUID(analysis_id))
        meals = (await session.execute(meals_stmt)).scalars().all()
        assert len(meals) == 0

        an_stmt = select(AIFoodAnalysis).where(AIFoodAnalysis.id == uuid.UUID(analysis_id))
        db_analysis = await session.scalar(an_stmt)
        assert db_analysis.status == "pending_confirmation"


@pytest.mark.asyncio
async def test_post_match_and_item_edits_blocked_on_confirmed_analysis(session_factory) -> None:
    """Verify that POST /match, POST /items, PATCH /items, DELETE /items return 409 Conflict

    when attempted on an analysis that is already 'confirmed'.
    """
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="confirmed",  # Already confirmed!
            confirmed_at=datetime.now(timezone.utc),
        )
        session.add(analysis)
        await session.flush()

        item = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Grilled Chicken Breast",
            food_name_tr="Izgara Tavuk Göğsü",
            portion_unit="g",
            estimated_grams=Decimal("150.0"),
            candidate_food_catalog_item_id=catalog["chicken_grilled"].id,
        )
        session.add(item)
        await session.commit()
        analysis_id = str(analysis.id)
        item_id = str(item.id)

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. POST /match fails with 409
        res_match = await client.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/match")
        assert res_match.status_code == status.HTTP_409_CONFLICT
        assert "Cannot run catalog matching on an analysis that is 'confirmed'" in res_match.json()["detail"]

        # 2. POST /items fails with 409
        res_add = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/items",
            json={
                "food_name_en": "Side Bread",
                "food_name_tr": "Ekmek",
                "estimated_grams": 50.0,
            },
        )
        assert res_add.status_code == status.HTTP_409_CONFLICT
        assert "Cannot add items to an analysis that is 'confirmed'" in res_add.json()["detail"]

        # 3. PATCH /items/{id} fails with 409
        res_patch = await client.patch(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/items/{item_id}",
            json={"estimated_grams": 200.0},
        )
        assert res_patch.status_code == status.HTTP_409_CONFLICT
        assert "Cannot edit items in an analysis that is 'confirmed'" in res_patch.json()["detail"]

        # 4. DELETE /items/{id} fails with 409
        res_del = await client.delete(f"/api/v1/nutrition/ai-analyses/{analysis_id}/items/{item_id}")
        assert res_del.status_code == status.HTTP_409_CONFLICT
        assert "Cannot delete items from an analysis that is 'confirmed'" in res_del.json()["detail"]


@pytest.mark.asyncio
async def test_empty_analysis_confirmation_blocked(session_factory) -> None:
    """Verify that an analysis draft with zero items fails confirmation with 422."""
    async with session_factory() as session:
        await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.commit()
        analysis_id = str(analysis.id)

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json={"log_date": "2026-04-10", "meal_type": "lunch"},
        )
        assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "no detected items to confirm" in res.json()["detail"]


@pytest.mark.asyncio
async def test_fuzzy_match_cannot_confirm_without_explicit_selection(session_factory) -> None:
    """Verify that a detected item with only fuzzy suggestions (candidate_food_catalog_item_id is None)

    cannot be confirmed without explicit user selection.
    """
    async with session_factory() as session:
        await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        item = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Grilled Poultry",
            food_name_tr="Izgara Kanatlı",
            portion_unit="g",
            estimated_grams=Decimal("150.0"),
            candidate_food_catalog_item_id=None,  # Unmatched / fuzzy candidate only
        )
        session.add(item)
        await session.commit()
        analysis_id = str(analysis.id)

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json={"log_date": "2026-04-10", "meal_type": "lunch"},
        )
        assert res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "requires a verified food catalog match" in res.json()["detail"]


@pytest.mark.asyncio
async def test_catalog_nutrient_values_preserved_over_ai_estimates(session_factory) -> None:
    """Verify that confirmed MealEntry snapshots strictly reflect verified FoodCatalogItem metrics

    scaled by portion ratio, preserving original AI detected name on the analysis item.
    """
    async with session_factory() as session:
        catalog = await seed_users_and_catalog(session)

        analysis = AIFoodAnalysis(
            id=uuid.uuid4(),
            user_id=uuid.UUID(USER_A_ID),
            source_type="meal_photo",
            provider_name="mock_vision",
            status="pending_confirmation",
        )
        session.add(analysis)
        await session.flush()

        # Catalog chicken has: 165 kcal, 31.0g P, 0.0g C, 3.6g F per 100g
        # At 200g portion -> 330 kcal, 62.0g P, 0.0g C, 7.2g F
        item = AIFoodAnalysisItem(
            id=uuid.uuid4(),
            ai_food_analysis_id=analysis.id,
            user_id=uuid.UUID(USER_A_ID),
            food_name_en="Chicken breast strip",
            food_name_tr="Tavuk göğüs şeridi",
            portion_unit="g",
            estimated_grams=Decimal("200.0"),
            candidate_food_catalog_item_id=catalog["chicken_grilled"].id,
        )
        session.add(item)
        await session.commit()
        analysis_id = str(analysis.id)
        item_id = item.id

    user = AuthenticatedUser(user_id=USER_A_ID, email="usera@calori.app")
    app = build_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json={"log_date": "2026-04-10", "meal_type": "lunch"},
        )
        assert res.status_code == status.HTTP_200_OK
        data = res.json()
        assert len(data["meal_entries"]) == 1
        entry = data["meal_entries"][0]

        # Verify snapshots match catalog metrics exactly
        assert Decimal(str(entry["calories_kcal_snapshot"])) == Decimal("330.00")
        assert Decimal(str(entry["protein_grams_snapshot"])) == Decimal("62.00")
        assert Decimal(str(entry["carbs_grams_snapshot"])) == Decimal("0.00")
        assert Decimal(str(entry["fat_grams_snapshot"])) == Decimal("7.20")
        assert entry["food_name_en_snapshot"] == "Grilled Chicken Breast"

    # Verify original AI detected name is retained intact on AIFoodAnalysisItem
    async with session_factory() as session:
        db_item = await session.get(AIFoodAnalysisItem, item_id)
        assert db_item is not None
        assert db_item.food_name_en == "Chicken breast strip"
        assert db_item.food_name_tr == "Tavuk göğüs şeridi"

