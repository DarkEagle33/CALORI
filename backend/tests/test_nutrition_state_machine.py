"""Phase 2.4 Nutrition Logging State Machine & Energy Calibration Integrity Tests.

Verifies:
1. Canonical states: no_records, partial, completed, confirmed_zero
2. State transitions upon meal creation, editing, deletion, and date movement
3. Empty day forbidden from completed (HTTP 422)
4. Confirmed zero forbidden when meals exist (HTTP 422)
5. Adding meal to confirmed_zero reopens day as partial
6. Idempotent repeated requests
7. Calibration protection: partial and no_records excluded; completed and confirmed_zero included
"""

from __future__ import annotations

import asyncio
import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal

import pytest
import pytest_asyncio
from fastapi import HTTPException, status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import event
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models import Base
from app.models.nutrition import MealEntry, NutritionDay
from app.models.user_profile import BodyMeasurement, FitnessGoal, UserProfile
from app.schemas.auth import AuthenticatedUser
from app.schemas.nutrition import MealEntryCreate, MealEntryUpdate
from app.services.nutrition_service import (
    create_meal_entry,
    delete_meal_entry,
    get_or_create_nutrition_day,
    move_meal_entry,
    update_meal_entry,
    update_nutrition_day_logging_status,
)

USER_A_ID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"


@pytest_asyncio.fixture()
async def test_engine():
    """Create an isolated in-memory SQLite async engine with PRAGMA foreign_keys = ON."""
    engine = create_async_engine("sqlite+aiosqlite:///:memory:", echo=False)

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


@pytest_asyncio.fixture()
async def client_a(session_factory):
    """AsyncClient authenticated as USER_A_ID."""
    user = AuthenticatedUser(
        user_id=USER_A_ID,
        email="user_a@example.com",
        role="authenticated",
    )
    app = create_application()

    async def _override_db():
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db_session] = _override_db
    app.dependency_overrides[get_rls_db_session] = _override_db
    app.dependency_overrides[get_current_user] = lambda: user

    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        yield client


@pytest.mark.asyncio
async def test_fsm_first_meal_transitions_no_records_to_partial(session_factory) -> None:
    """1. Creating the first meal must transition no_records to partial."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 1)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_first_meal@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "no_records"

        meal_data = MealEntryCreate(
            log_date=log_d,
            meal_type="breakfast",
            source="manual",
            portion_grams=Decimal("100.0"),
            food_name_en="Apple",
            calories_per_100g=Decimal("52.0"),
            protein_per_100g=Decimal("0.3"),
            carbs_per_100g=Decimal("14.0"),
            fat_per_100g=Decimal("0.2"),
        )
        meal = await create_meal_entry(session, uid, meal_data)
        await session.commit()

        updated_day = await session.get(NutritionDay, day.id)
        assert updated_day.logging_status == "partial"


@pytest.mark.asyncio
async def test_fsm_completed_day_reopens_to_partial_on_add_or_edit(session_factory) -> None:
    """2. Adding or editing meals after completed must reopen the day as partial."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 2)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_reopen@calori.app")
        session.add(prof)
        await session.commit()

    # Step A: Add meal and complete day
    async with session_factory() as session:
        meal_1 = await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=log_d,
                meal_type="breakfast",
                source="manual",
                portion_grams=Decimal("100.0"),
                food_name_en="Oats",
                calories_per_100g=Decimal("380.0"),
                protein_per_100g=Decimal("13.0"),
                carbs_per_100g=Decimal("68.0"),
                fat_per_100g=Decimal("7.0"),
            ),
        )
        await update_nutrition_day_logging_status(session, uid, log_d, "completed")
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "completed"

    # Step B: Adding another meal reopens completed day to partial
    async with session_factory() as session:
        await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=log_d,
                meal_type="lunch",
                source="manual",
                portion_grams=Decimal("200.0"),
                food_name_en="Salad",
                calories_per_100g=Decimal("40.0"),
                protein_per_100g=Decimal("2.0"),
                carbs_per_100g=Decimal("8.0"),
                fat_per_100g=Decimal("1.0"),
            ),
        )
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "partial"

    # Step C: Re-complete day, then edit meal portion -> must reopen to partial
    async with session_factory() as session:
        await update_nutrition_day_logging_status(session, uid, log_d, "completed")
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "completed"

        await update_meal_entry(
            session,
            uid,
            meal_1.id,
            MealEntryUpdate(portion_grams=Decimal("150.0")),
        )
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "partial"


@pytest.mark.asyncio
async def test_fsm_deleting_last_meal_transitions_to_no_records(session_factory) -> None:
    """3. Deleting the last meal must transition an unconfirmed day to no_records."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 3)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_delete_last@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        meal = await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=log_d,
                meal_type="breakfast",
                source="manual",
                portion_grams=Decimal("100.0"),
                food_name_en="Yogurt",
                calories_per_100g=Decimal("60.0"),
                protein_per_100g=Decimal("4.0"),
                carbs_per_100g=Decimal("5.0"),
                fat_per_100g=Decimal("3.0"),
            ),
        )
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "partial"

        # Delete the only meal
        await delete_meal_entry(session, uid, meal.id)
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "no_records"


@pytest.mark.asyncio
async def test_fsm_deleting_meal_on_completed_day_reopens_to_partial(session_factory) -> None:
    """Deleting a meal from a completed day with remaining meals reopens to partial."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 4)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_delete_completed@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        m1 = await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=log_d,
                meal_type="breakfast",
                source="manual",
                portion_grams=Decimal("100.0"),
                food_name_en="Eggs",
                calories_per_100g=Decimal("150.0"),
                protein_per_100g=Decimal("13.0"),
                carbs_per_100g=Decimal("1.0"),
                fat_per_100g=Decimal("11.0"),
            ),
        )
        m2 = await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=log_d,
                meal_type="lunch",
                source="manual",
                portion_grams=Decimal("150.0"),
                food_name_en="Chicken",
                calories_per_100g=Decimal("165.0"),
                protein_per_100g=Decimal("31.0"),
                carbs_per_100g=Decimal("0.0"),
                fat_per_100g=Decimal("3.6"),
            ),
        )
        await update_nutrition_day_logging_status(session, uid, log_d, "completed")
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "completed"

        # Delete m1; m2 remains
        await delete_meal_entry(session, uid, m1.id)
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "partial"


@pytest.mark.asyncio
async def test_fsm_moving_meal_updates_both_days(session_factory) -> None:
    """4. Moving a meal between dates must update both affected days."""
    uid = uuid.uuid4()
    date_src = date(2026, 8, 5)
    date_dst = date(2026, 8, 6)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_move@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        m_src = await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=date_src,
                meal_type="dinner",
                source="manual",
                portion_grams=Decimal("200.0"),
                food_name_en="Rice",
                calories_per_100g=Decimal("130.0"),
                protein_per_100g=Decimal("2.7"),
                carbs_per_100g=Decimal("28.0"),
                fat_per_100g=Decimal("0.3"),
            ),
        )
        await session.commit()

        day_src = await get_or_create_nutrition_day(session, uid, date_src)
        assert day_src.logging_status == "partial"

        # Destination day starts with no records
        day_dst = await get_or_create_nutrition_day(session, uid, date_dst)
        assert day_dst.logging_status == "no_records"

        # Move meal from date_src to date_dst
        await move_meal_entry(session, uid, m_src.id, date_dst)
        await session.commit()

        # Source day has 0 meals left -> transitions to no_records
        day_src_after = await get_or_create_nutrition_day(session, uid, date_src)
        assert day_src_after.logging_status == "no_records"

        # Destination day receives meal -> transitions to partial
        day_dst_after = await get_or_create_nutrition_day(session, uid, date_dst)
        assert day_dst_after.logging_status == "partial"


@pytest.mark.asyncio
async def test_fsm_empty_day_cannot_be_completed(session_factory) -> None:
    """5. An empty day must not be allowed to become completed (HTTP 422)."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 7)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_empty_completed@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        with pytest.raises(HTTPException) as exc_info:
            await update_nutrition_day_logging_status(session, uid, log_d, "completed")
        assert exc_info.value.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "no meal entries exist" in exc_info.value.detail


@pytest.mark.asyncio
async def test_fsm_confirmed_zero_requires_zero_meals(session_factory) -> None:
    """6. confirmed_zero requires explicit user confirmation and zero meal records."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 8)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_zero_meals@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        # Step A: Empty day can be marked confirmed_zero
        day = await update_nutrition_day_logging_status(session, uid, log_d, "confirmed_zero")
        await session.commit()
        assert day.logging_status == "confirmed_zero"

        # Step B: Attempting confirmed_zero on a day with meals fails with 422
        await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=log_d,
                meal_type="breakfast",
                source="manual",
                portion_grams=Decimal("100.0"),
                food_name_en="Toast",
                calories_per_100g=Decimal("260.0"),
                protein_per_100g=Decimal("8.0"),
                carbs_per_100g=Decimal("49.0"),
                fat_per_100g=Decimal("3.0"),
            ),
        )
        await session.commit()

        with pytest.raises(HTTPException) as exc_info:
            await update_nutrition_day_logging_status(session, uid, log_d, "confirmed_zero")
        assert exc_info.value.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "meal entries exist" in exc_info.value.detail


@pytest.mark.asyncio
async def test_fsm_adding_meal_to_confirmed_zero_reopens_to_partial(session_factory) -> None:
    """7. Adding a meal to a confirmed_zero day must reopen it as partial."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 9)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_add_to_zero@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        await update_nutrition_day_logging_status(session, uid, log_d, "confirmed_zero")
        await session.commit()

        day = await get_or_create_nutrition_day(session, uid, log_d)
        assert day.logging_status == "confirmed_zero"

        # Add a meal -> day must reopen to partial
        await create_meal_entry(
            session,
            uid,
            MealEntryCreate(
                log_date=log_d,
                meal_type="dinner",
                source="manual",
                portion_grams=Decimal("150.0"),
                food_name_en="Soup",
                calories_per_100g=Decimal("50.0"),
                protein_per_100g=Decimal("3.0"),
                carbs_per_100g=Decimal("7.0"),
                fat_per_100g=Decimal("1.5"),
            ),
        )
        await session.commit()

        day_after = await get_or_create_nutrition_day(session, uid, log_d)
        assert day_after.logging_status == "partial"


@pytest.mark.asyncio
async def test_fsm_repeated_status_updates_are_idempotent(session_factory) -> None:
    """9. Repeated requests must be idempotent."""
    uid = uuid.uuid4()
    log_d = date(2026, 8, 10)

    async with session_factory() as session:
        prof = UserProfile(id=uid, email="fsm_idempotent@calori.app")
        session.add(prof)
        await session.commit()

    async with session_factory() as session:
        day_1 = await update_nutrition_day_logging_status(session, uid, log_d, "confirmed_zero")
        await session.commit()
        assert day_1.logging_status == "confirmed_zero"

        # Repeated call with same status must succeed idempotently
        day_2 = await update_nutrition_day_logging_status(session, uid, log_d, "confirmed_zero")
        await session.commit()
        assert day_2.logging_status == "confirmed_zero"


@pytest.mark.asyncio
async def test_calibration_integrity_partial_and_no_records_excluded(session_factory, client_a: AsyncClient) -> None:
    """WP 3: partial and no_records are excluded; completed and confirmed_zero are included in energy calibration."""
    user_id = uuid.UUID(USER_A_ID)

    async with session_factory() as session:
        prof = UserProfile(
            id=user_id,
            display_name="CalibIntegrityUser",
            email="calib_fsm@calori.app",
            biological_sex="female",
            birth_year=1994,
        )
        session.add(prof)
        await session.commit()

    # Day 1: partial day (500 kcal snack) -> MUST BE EXCLUDED from calibration
    # Day 2: completed day (1800 kcal) -> MUST BE INCLUDED in calibration
    # Day 3: confirmed_zero day (0 kcal fasting) -> MUST BE INCLUDED in calibration as 0.0 kcal
    # Day 4: no_records day (no records) -> MUST BE EXCLUDED from calibration
    d1 = date(2026, 9, 1)
    d2 = date(2026, 9, 2)
    d3 = date(2026, 9, 3)
    d4 = date(2026, 9, 4)

    async with session_factory() as session:
        # Day 1: partial
        nd1 = NutritionDay(user_id=user_id, log_date=d1, water_ml=1500, logging_status="partial")
        session.add(nd1)
        await session.flush()
        session.add(
            MealEntry(
                user_id=user_id,
                nutrition_day_id=nd1.id,
                meal_type="snacks",
                source="manual",
                food_name_en_snapshot="Snack Bar",
                food_name_tr_snapshot="Bar",
                portion_grams=Decimal("100.0"),
                calories_kcal_snapshot=Decimal("500.0"),
                protein_grams_snapshot=Decimal("10.0"),
                carbs_grams_snapshot=Decimal("60.0"),
                fat_grams_snapshot=Decimal("15.0"),
                logged_at=datetime(2026, 9, 1, 15, 0, tzinfo=timezone.utc),
            )
        )

        # Day 2: completed
        nd2 = NutritionDay(user_id=user_id, log_date=d2, water_ml=2000, logging_status="completed")
        session.add(nd2)
        await session.flush()
        session.add(
            MealEntry(
                user_id=user_id,
                nutrition_day_id=nd2.id,
                meal_type="lunch",
                source="manual",
                food_name_en_snapshot="Full Meal",
                food_name_tr_snapshot="Tam Ogun",
                portion_grams=Decimal("500.0"),
                calories_kcal_snapshot=Decimal("1800.0"),
                protein_grams_snapshot=Decimal("100.0"),
                carbs_grams_snapshot=Decimal("150.0"),
                fat_grams_snapshot=Decimal("50.0"),
                logged_at=datetime(2026, 9, 2, 13, 0, tzinfo=timezone.utc),
            )
        )

        # Day 3: confirmed_zero
        nd3 = NutritionDay(user_id=user_id, log_date=d3, water_ml=2500, logging_status="confirmed_zero")
        session.add(nd3)

        # Day 4: no_records
        nd4 = NutritionDay(user_id=user_id, log_date=d4, water_ml=0, logging_status="no_records")
        session.add(nd4)

        await session.commit()

    # Query energy analytics for the 4-day window
    resp = await client_a.get(
        "/api/v1/analytics/energy",
        params={"start_date": "2026-09-01", "end_date": "2026-09-04"},
    )
    assert resp.status_code == 200
    data = resp.json()

    evidence = data["evidence"]
    # Only Day 2 (completed: 1800 kcal) and Day 3 (confirmed_zero: 0 kcal) are counted = 2 days
    assert evidence["logged_nutrition_days"] == 2
    # Average confirmed intake = (1800 + 0) / 2 = 900.0 kcal
    # (If Day 1 partial 500 kcal were mistakenly counted, avg would be (1800+500+0)/3 = 766.7 kcal)
    assert float(evidence["average_confirmed_intake_kcal"]) == 900.0
