"""Comprehensive tests for Phase 2.4 Task 02 SQLAlchemy 2.0 domain models and Alembic migrations."""

from __future__ import annotations

import uuid
from datetime import date, datetime, timezone
from decimal import Decimal
from pathlib import Path

import pytest
from alembic import command
from alembic.config import Config
from sqlalchemy import create_engine, event, inspect, select, text
from sqlalchemy.dialects import postgresql
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session
from sqlalchemy.schema import CreateIndex, CreateTable

from app.core.config import Settings
from app.models import (
    ALL_CALORI_TABLES,
    PHASE_2_2_ENERGY_TABLES,
    PHASE_2_6_ACTIVITY_TABLES,
    PHASE_3_4_VISION_TABLES,
    AIConversation,
    AIConversationMessage,
    AIFoodAnalysis,
    Base,
    BodyMeasurement,
    CalorieTargetRecommendation,
    DailyActivityLog,
    EnergyCalculationSnapshot,
    EnergyEstimate,
    Exercise,
    FitnessGoal,
    FoodCatalogItem,
    MealEntry,
    NutritionDay,
    UserActivityProfile,
    UserActivityProfileSport,
    UserProfile,
    UserSettings,
    UserSubscription,
    WeightMeasurement,
    WorkoutSession,
    WorkoutSessionExercise,
    WorkoutSet,
    build_supabase_conditional_do_block,
    build_supabase_rls_statements,
)


@pytest.fixture()
def sqlite_engine(tmp_path: Path):
    """Create a temporary SQLite 3.49+ engine with PRAGMA foreign_keys=ON."""
    db_file = tmp_path / "calori_test.db"
    engine = create_engine(f"sqlite:///{db_file}")

    @event.listens_for(engine, "connect")
    def _enable_sqlite_fks(dbapi_connection, _connection_record) -> None:
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    Base.metadata.create_all(engine)
    try:
        yield engine
    finally:
        engine.dispose()


@pytest.fixture()
def db_session(sqlite_engine):
    """Provide a transactional SQLAlchemy Session bound to the SQLite test engine."""
    with Session(sqlite_engine) as session:
        yield session


def test_all_18_domain_models_registered_in_metadata() -> None:
    """Verify all 18 Phase 2.4 tables plus 3 Phase 2.6 activity tables plus 1 Phase 2.2 energy table plus 1 Phase 3.4 vision table (23 total) are registered on Base.metadata."""
    registered_tables = set(Base.metadata.tables.keys())
    assert len(ALL_CALORI_TABLES) == 18
    assert len(PHASE_2_6_ACTIVITY_TABLES) == 3
    assert len(PHASE_2_2_ENERGY_TABLES) == 1
    assert len(PHASE_3_4_VISION_TABLES) == 1
    expected_tables = (
        set(ALL_CALORI_TABLES)
        | set(PHASE_2_6_ACTIVITY_TABLES)
        | set(PHASE_2_2_ENERGY_TABLES)
        | set(PHASE_3_4_VISION_TABLES)
    )
    assert len(expected_tables) == 23
    assert registered_tables == expected_tables


def test_database_config_safe_defaults() -> None:
    """Verify DB_ECHO defaults to False and pool configuration settings are validated."""
    default_settings = Settings()
    assert default_settings.DB_ECHO is False
    assert default_settings.DB_POOL_SIZE == 5
    assert default_settings.DB_MAX_OVERFLOW == 10
    assert default_settings.DB_POOL_DISABLE_PREPARED_STATEMENTS is False

    # Verify theme palette and mode defaults match Flutter design system
    assert UserProfile.preferred_theme_palette.default.arg == "amber_warm"
    assert UserProfile.preferred_theme_mode.default.arg == "light"
    assert UserSettings.theme_palette.default.arg == "amber_warm"
    assert UserSettings.theme_mode.default.arg == "light"
    assert UserSettings.kibo_prompt_style.default.arg == "friendly"
    assert UserSettings.ai_provider_mode.default.arg == "google_gemini"


def test_postgresql_dialect_ddl_compilation() -> None:
    """Verify all 18 tables and indexes compile cleanly to PostgreSQL DDL."""
    pg_dialect = postgresql.dialect()
    compiled_tables: dict[str, str] = {}
    compiled_indexes: dict[str, str] = {}

    for table_name, table in Base.metadata.tables.items():
        ddl = str(CreateTable(table).compile(dialect=pg_dialect))
        compiled_tables[table_name] = ddl
        for index in table.indexes:
            compiled_indexes[index.name] = str(
                CreateIndex(index).compile(dialect=pg_dialect)
            )

    assert len(compiled_tables) == 23
    assert "UUID NOT NULL" in compiled_tables["user_profiles"]
    assert "TIMESTAMP WITH TIME ZONE" in compiled_tables["user_profiles"]
    assert "NUMERIC(5, 2)" in compiled_tables["body_measurements"]
    assert "user_activity_profiles" in compiled_tables
    assert "user_activity_profile_sports" in compiled_tables
    assert "daily_activity_logs" in compiled_tables
    assert "energy_calculation_snapshots" in compiled_tables
    assert "ai_food_analysis_items" in compiled_tables
    assert (
        "FOREIGN KEY(nutrition_day_id, user_id) REFERENCES nutrition_days (id, user_id) ON DELETE CASCADE"
        in compiled_tables["meal_entries"]
    )
    assert (
        "FOREIGN KEY(workout_session_id, user_id) REFERENCES workout_sessions (id, user_id) ON DELETE CASCADE"
        in compiled_tables["workout_session_exercises"]
    )
    assert (
        "FOREIGN KEY(workout_session_exercise_id, user_id) REFERENCES workout_session_exercises (id, user_id) ON DELETE CASCADE"
        in compiled_tables["workout_sets"]
    )
    assert (
        "FOREIGN KEY(ai_food_analysis_id, user_id) REFERENCES ai_food_analyses (id, user_id)"
        in compiled_tables["meal_entries"]
    )

    partial_idx_sql = compiled_indexes["uq_workout_sessions_one_active_per_user"]
    assert "CREATE UNIQUE INDEX uq_workout_sessions_one_active_per_user" in partial_idx_sql
    assert "WHERE status = 'in_progress'" in partial_idx_sql


def test_alembic_upgrade_head_and_downgrade_base(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    """Verify Alembic upgrade('head') and downgrade('base') execute cleanly."""
    backend_dir = Path(__file__).resolve().parents[1]
    db_file = tmp_path / "alembic_migration_test.db"
    sync_url = f"sqlite:///{db_file}"

    monkeypatch.setenv("DATABASE_SYNC_URL", sync_url)
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "local")
    monkeypatch.setenv("LOCAL_DATABASE_URL", sync_url)
    from app.core.config import get_settings

    get_settings.cache_clear()

    alembic_cfg = Config(str(backend_dir / "alembic.ini"))
    alembic_cfg.set_main_option("script_location", str(backend_dir / "alembic"))
    alembic_cfg.set_main_option("sqlalchemy.url", sync_url)

    try:
        # 1. Upgrade to head
        expected_head_tables = (
            set(ALL_CALORI_TABLES)
            | set(PHASE_2_6_ACTIVITY_TABLES)
            | set(PHASE_2_2_ENERGY_TABLES)
            | set(PHASE_3_4_VISION_TABLES)
        )
        command.upgrade(alembic_cfg, "head")
        engine = create_engine(sync_url)
        inspector = inspect(engine)
        tables_after_upgrade = set(inspector.get_table_names()) - {"alembic_version"}
        assert tables_after_upgrade == expected_head_tables

        # Verify partial unique index exists on workout_sessions
        ws_indexes = {idx["name"]: idx for idx in inspector.get_indexes("workout_sessions")}
        assert "uq_workout_sessions_one_active_per_user" in ws_indexes
        assert ws_indexes["uq_workout_sessions_one_active_per_user"]["unique"] == 1
        engine.dispose()

        # 2. Downgrade to base
        command.downgrade(alembic_cfg, "base")
        engine = create_engine(sync_url)
        inspector = inspect(engine)
        tables_after_downgrade = set(inspector.get_table_names()) - {"alembic_version"}
        assert tables_after_downgrade == set()
        engine.dispose()

        # 3. Re-upgrade to head to verify repeatability
        command.upgrade(alembic_cfg, "head")
        engine = create_engine(sync_url)
        inspector = inspect(engine)
        tables_after_reupgrade = set(inspector.get_table_names()) - {"alembic_version"}
        assert tables_after_reupgrade == expected_head_tables
        engine.dispose()
    finally:
        get_settings.cache_clear()


def test_foreign_key_and_composite_foreign_key_cross_user_isolation(db_session: Session) -> None:
    """Verify foreign keys and composite FKs reject cross-user parent-child associations."""
    now = datetime.now(timezone.utc)
    user_a = UserProfile(email="user_a@calori.app", display_name="User A")
    user_b = UserProfile(email="user_b@calori.app", display_name="User B")
    db_session.add_all([user_a, user_b])
    db_session.commit()

    # 1. FK violation for non-existent user
    orphan_measurement = BodyMeasurement(
        user_id=uuid.uuid4(),
        measured_at=now,
        height_cm=Decimal("178.00"),
        weight_kg=Decimal("75.50"),
    )
    db_session.add(orphan_measurement)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 2. Create User A's NutritionDay, WorkoutSession, and AIConversation
    day_a = NutritionDay(user_id=user_a.id, log_date=date(2026, 11, 4), water_ml=1500)
    session_a = WorkoutSession(
        user_id=user_a.id,
        title="Push Day",
        status="in_progress",
        started_at=now,
    )
    conv_a = AIConversation(
        user_id=user_a.id,
        context_type="nutrition_coach",
        provider_name="gemini",
    )
    db_session.add_all([day_a, session_a, conv_a])
    db_session.commit()

    # 3. Attempt to attach a MealEntry with user_b.id to user_a's NutritionDay -> must fail!
    cross_user_meal = MealEntry(
        nutrition_day_id=day_a.id,
        user_id=user_b.id,
        meal_type="breakfast",
        source="manual",
        food_name_en_snapshot="Oatmeal",
        food_name_tr_snapshot="Yulaf Ezmesi",
        portion_grams=Decimal("100.00"),
        calories_kcal_snapshot=Decimal("389.00"),
        protein_grams_snapshot=Decimal("16.90"),
        carbs_grams_snapshot=Decimal("66.30"),
        fat_grams_snapshot=Decimal("6.90"),
        logged_at=now,
    )
    db_session.add(cross_user_meal)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 4. Attempt to attach a WorkoutSessionExercise with user_b.id to user_a's WorkoutSession -> must fail!
    cross_user_exercise = WorkoutSessionExercise(
        workout_session_id=session_a.id,
        user_id=user_b.id,
        exercise_name_en_snapshot="Bench Press",
        exercise_name_tr_snapshot="Bench Press",
        primary_muscle_group_snapshot="chest",
        equipment_snapshot="barbell",
        order_index=0,
    )
    db_session.add(cross_user_exercise)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 5. Attempt to attach an AIConversationMessage with user_b.id to user_a's AIConversation -> must fail!
    cross_user_msg = AIConversationMessage(
        conversation_id=conv_a.id,
        user_id=user_b.id,
        role="user",
        author_origin="client_user",
        content="Hello",
    )
    db_session.add(cross_user_msg)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 6. Attempt to attach a MealEntry with user_b.id referencing user_a's AIFoodAnalysis -> must fail!
    analysis_a = AIFoodAnalysis(
        user_id=user_a.id,
        source_type="text_description",
        provider_name="gemini",
        status="confirmed",
        confirmed_at=now,
        recognized_name_en="Egg Omelette",
        recognized_name_tr="Yumurta Omlet",
        estimated_portion_grams=Decimal("150.00"),
        estimated_calories_kcal=Decimal("220.00"),
        estimated_protein_grams=Decimal("14.00"),
        estimated_carbs_grams=Decimal("2.00"),
        estimated_fat_grams=Decimal("17.00"),
    )
    day_b = NutritionDay(user_id=user_b.id, log_date=date(2026, 11, 4), water_ml=1200)
    db_session.add_all([analysis_a, day_b])
    db_session.commit()

    cross_user_ai_meal = MealEntry(
        nutrition_day_id=day_b.id,
        user_id=user_b.id,
        ai_food_analysis_id=analysis_a.id,
        meal_type="breakfast",
        source="ai_assisted",
        food_name_en_snapshot="Egg Omelette",
        food_name_tr_snapshot="Yumurta Omlet",
        portion_grams=Decimal("150.00"),
        calories_kcal_snapshot=Decimal("220.00"),
        protein_grams_snapshot=Decimal("14.00"),
        carbs_grams_snapshot=Decimal("2.00"),
        fat_grams_snapshot=Decimal("17.00"),
        logged_at=now,
    )
    db_session.add(cross_user_ai_meal)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 7. Valid manual meal without AI analysis (ai_food_analysis_id is NULL) -> must succeed
    manual_meal = MealEntry(
        nutrition_day_id=day_b.id,
        user_id=user_b.id,
        ai_food_analysis_id=None,
        meal_type="dinner",
        source="manual",
        food_name_en_snapshot="Salad",
        food_name_tr_snapshot="Salata",
        portion_grams=Decimal("100.00"),
        calories_kcal_snapshot=Decimal("50.00"),
        protein_grams_snapshot=Decimal("1.00"),
        carbs_grams_snapshot=Decimal("5.00"),
        fat_grams_snapshot=Decimal("2.00"),
        logged_at=now,
    )
    db_session.add(manual_meal)
    db_session.commit()
    assert manual_meal.id is not None


def test_unique_and_check_constraints(db_session: Session) -> None:
    """Verify unique constraints and check constraints across domain models."""
    now = datetime.now(timezone.utc)
    user = UserProfile(email="constraints@calori.app", display_name="Constraint Tester")
    db_session.add(user)
    db_session.commit()

    # 1. Duplicate NutritionDay for same (user_id, log_date) -> IntegrityError
    day1 = NutritionDay(user_id=user.id, log_date=date(2026, 11, 4))
    day2 = NutritionDay(user_id=user.id, log_date=date(2026, 11, 4))
    db_session.add_all([day1, day2])
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 2. Invalid height_cm (< 100 cm) -> IntegrityError
    invalid_height = BodyMeasurement(
        user_id=user.id,
        measured_at=now,
        height_cm=Decimal("45.00"),
        weight_kg=Decimal("70.00"),
    )
    db_session.add(invalid_height)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 3. Invalid AIFoodAnalysis status -> IntegrityError
    invalid_ai_status = AIFoodAnalysis(
        user_id=user.id,
        source_type="text_description",
        provider_name="gemini",
        status="auto_logged_without_confirmation",
        recognized_name_en="Apple",
        recognized_name_tr="Elma",
        estimated_portion_grams=Decimal("150.00"),
        estimated_calories_kcal=Decimal("78.00"),
        estimated_protein_grams=Decimal("0.40"),
        estimated_carbs_grams=Decimal("20.70"),
        estimated_fat_grams=Decimal("0.30"),
    )
    db_session.add(invalid_ai_status)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 3b. Confirmed status requires confirmed_at timestamp -> IntegrityError
    unconfirmed_timestamp_ai = AIFoodAnalysis(
        user_id=user.id,
        source_type="text_description",
        provider_name="gemini",
        status="confirmed",
        confirmed_at=None,
        recognized_name_en="Apple",
        recognized_name_tr="Elma",
        estimated_portion_grams=Decimal("150.00"),
        estimated_calories_kcal=Decimal("78.00"),
        estimated_protein_grams=Decimal("0.40"),
        estimated_carbs_grams=Decimal("20.70"),
        estimated_fat_grams=Decimal("0.30"),
    )
    db_session.add(unconfirmed_timestamp_ai)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 4. Client role spoofing on AIConversationMessage (author_origin='client_user' with role='assistant') -> IntegrityError
    conv = AIConversation(
        user_id=user.id,
        context_type="general_coach",
        provider_name="gemini",
    )
    db_session.add(conv)
    db_session.commit()

    spoofed_message = AIConversationMessage(
        conversation_id=conv.id,
        user_id=user.id,
        role="assistant",
        author_origin="client_user",
        content="Spoofed assistant reply",
    )
    db_session.add(spoofed_message)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()


def test_active_workout_session_partial_unique_index(db_session: Session) -> None:
    """Verify at most one in_progress WorkoutSession can exist per user while allowing multiple completed sessions."""
    now = datetime.now(timezone.utc)
    user = UserProfile(email="workout@calori.app", display_name="Lifter")
    db_session.add(user)
    db_session.commit()

    # Multiple completed sessions are allowed
    completed_1 = WorkoutSession(
        user_id=user.id,
        title="Morning Upper Body",
        status="completed",
        started_at=now,
        completed_at=now,
        active_duration_seconds=2700,
    )
    completed_2 = WorkoutSession(
        user_id=user.id,
        title="Evening Mobility",
        status="completed",
        started_at=now,
        completed_at=now,
        active_duration_seconds=1200,
    )
    active_1 = WorkoutSession(
        user_id=user.id,
        title="Active Leg Day",
        status="in_progress",
        started_at=now,
    )
    db_session.add_all([completed_1, completed_2, active_1])
    db_session.commit()

    # Second in_progress session for the same user must fail due to partial unique index
    active_2 = WorkoutSession(
        user_id=user.id,
        title="Duplicate Active Session",
        status="in_progress",
        started_at=now,
    )
    db_session.add(active_2)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()


def test_nullable_optional_fields_never_default_to_zero(db_session: Session) -> None:
    """Verify optional BodyMeasurement and WorkoutSet fields remain None when omitted."""
    now = datetime.now(timezone.utc)
    user = UserProfile(email="nullable@calori.app")
    db_session.add(user)
    db_session.commit()

    bm = BodyMeasurement(
        user_id=user.id,
        measured_at=now,
        height_cm=Decimal("180.00"),
        weight_kg=Decimal("78.40"),
    )
    session = WorkoutSession(
        user_id=user.id,
        title="Core Session",
        status="in_progress",
        started_at=now,
    )
    db_session.add_all([bm, session])
    db_session.commit()

    wse = WorkoutSessionExercise(
        workout_session_id=session.id,
        user_id=user.id,
        exercise_name_en_snapshot="Plank",
        exercise_name_tr_snapshot="Plank",
        primary_muscle_group_snapshot="core",
        equipment_snapshot="bodyweight",
        order_index=0,
    )
    db_session.add(wse)
    db_session.commit()

    wset = WorkoutSet(
        workout_session_exercise_id=wse.id,
        user_id=user.id,
        set_number=1,
        duration_seconds=60,
    )
    db_session.add(wset)
    db_session.commit()

    db_session.refresh(bm)
    db_session.refresh(wset)

    assert bm.body_fat_percentage is None
    assert bm.waist_cm is None
    assert bm.hip_cm is None
    assert bm.chest_cm is None
    assert bm.neck_cm is None
    assert bm.arm_cm is None
    assert bm.thigh_cm is None

    assert wset.weight_kg is None
    assert wset.reps is None
    assert wset.rpe is None
    assert wset.duration_seconds == 60


def test_nutrition_snapshot_immutability_and_recommendation_uniqueness(db_session: Session) -> None:
    """Verify MealEntry snapshots persist unchanged if catalog item changes/deletes, and recommendation signatures are unique."""
    now = datetime.now(timezone.utc)
    user = UserProfile(email="snapshots@calori.app")
    db_session.add(user)
    db_session.commit()

    catalog_item = FoodCatalogItem(
        code="chicken_breast_100g",
        name_en="Grilled Chicken Breast",
        name_tr="Izgara Tavuk Göğsü",
        category="protein",
        default_portion_grams=Decimal("150.00"),
        calories_per_100g=Decimal("165.00"),
        protein_per_100g=Decimal("31.00"),
        carbs_per_100g=Decimal("0.00"),
        fat_per_100g=Decimal("3.60"),
    )
    day = NutritionDay(user_id=user.id, log_date=date(2026, 11, 4))
    db_session.add_all([catalog_item, day])
    db_session.commit()

    meal = MealEntry(
        nutrition_day_id=day.id,
        user_id=user.id,
        meal_type="lunch",
        source="catalog",
        food_catalog_item_id=catalog_item.id,
        food_name_en_snapshot=catalog_item.name_en,
        food_name_tr_snapshot=catalog_item.name_tr,
        portion_grams=Decimal("200.00"),
        calories_kcal_snapshot=Decimal("330.00"),
        protein_grams_snapshot=Decimal("62.00"),
        carbs_grams_snapshot=Decimal("0.00"),
        fat_grams_snapshot=Decimal("7.20"),
        logged_at=now,
    )
    db_session.add(meal)
    db_session.commit()

    # Delete the catalog item; MealEntry must survive with food_catalog_item_id=None and snapshots intact
    db_session.delete(catalog_item)
    db_session.commit()
    db_session.refresh(meal)

    assert meal.food_catalog_item_id is None
    assert meal.food_name_en_snapshot == "Grilled Chicken Breast"
    assert meal.calories_kcal_snapshot == Decimal("330.00")
    assert meal.protein_grams_snapshot == Decimal("62.00")

    # Test CalorieTargetRecommendation signature uniqueness per user
    estimate = EnergyEstimate(
        user_id=user.id,
        estimate_date=date(2026, 11, 4),
        bmr_kcal=1750,
        activity_tdee_kcal=2400,
        workout_expenditure_kcal=250,
        adaptive_tdee_kcal=2520,
        effective_tdee_kcal=2520,
        confidence_level="high",
        logged_nutrition_days_14d=14,
        weight_entries_14d=10,
    )
    db_session.add(estimate)
    db_session.commit()

    rec1 = CalorieTargetRecommendation(
        user_id=user.id,
        energy_estimate_id=estimate.id,
        recommendation_signature="2026-W45:lose_weight:2000->2050",
        generated_for_date=date(2026, 11, 4),
        current_calorie_target_kcal=2000,
        recommended_calorie_target_kcal=2050,
        delta_kcal=50,
        confidence_level="high",
        rationale_code="adaptive_expenditure_higher_than_predicted",
    )
    db_session.add(rec1)
    db_session.commit()

    rec_duplicate = CalorieTargetRecommendation(
        user_id=user.id,
        energy_estimate_id=estimate.id,
        recommendation_signature="2026-W45:lose_weight:2000->2050",
        generated_for_date=date(2026, 11, 4),
        current_calorie_target_kcal=2000,
        recommended_calorie_target_kcal=2050,
        delta_kcal=50,
        confidence_level="high",
        rationale_code="adaptive_expenditure_higher_than_predicted",
    )
    db_session.add(rec_duplicate)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()


def test_user_profile_cascade_delete_removes_all_owned_records(db_session: Session) -> None:
    """Verify deleting a UserProfile cascades across all user-owned domain tables."""
    now = datetime.now(timezone.utc)
    user = UserProfile(email="cascade@calori.app", display_name="Cascade User")
    db_session.add(user)
    db_session.commit()

    bm = BodyMeasurement(
        user_id=user.id,
        measured_at=now,
        height_cm=Decimal("175.00"),
        weight_kg=Decimal("72.00"),
    )
    goal = FitnessGoal(
        user_id=user.id,
        primary_goal="lose_weight",
        activity_level="moderately_active",
        targets_status="not_set",
    )
    day = NutritionDay(user_id=user.id, log_date=date(2026, 11, 4), water_ml=2000)
    analysis = AIFoodAnalysis(
        user_id=user.id,
        source_type="text_description",
        provider_name="gemini",
        status="confirmed",
        confirmed_at=now,
        recognized_name_en="Banana",
        recognized_name_tr="Muz",
        estimated_portion_grams=Decimal("120.00"),
        estimated_calories_kcal=Decimal("107.00"),
        estimated_protein_grams=Decimal("1.30"),
        estimated_carbs_grams=Decimal("27.00"),
        estimated_fat_grams=Decimal("0.40"),
    )
    session = WorkoutSession(
        user_id=user.id,
        title="Full Body",
        status="in_progress",
        started_at=now,
    )
    weight = WeightMeasurement(
        user_id=user.id,
        log_date=date(2026, 11, 4),
        measured_at=now,
        weight_kg=Decimal("72.00"),
    )
    estimate = EnergyEstimate(
        user_id=user.id,
        estimate_date=date(2026, 11, 4),
        bmr_kcal=1700,
        activity_tdee_kcal=2300,
        effective_tdee_kcal=2300,
    )
    conv = AIConversation(
        user_id=user.id,
        context_type="kibo_companion",
        provider_name="gemini",
    )
    settings = UserSettings(user_id=user.id)
    subscription = UserSubscription(user_id=user.id)
    snapshot = EnergyCalculationSnapshot(
        user_id=user.id,
        snapshot_timestamp=now,
        estimate_date=date(2026, 11, 4),
        calculation_version="energy_engine_v2.2",
        activity_model_version="v2.2-unapproved-baseline",
        parameter_versions="mifflin_st_jeor:1990;activity:unapproved",
        calculation_status="complete",
        formula_name="mifflin_st_jeor",
        confidence_level="low",
        input_demographics={"weight_kg": 72.0},
        input_activity={"has_structured_profile": False},
        input_nutrition={"logged_nutrition_days": 1},
        input_weight_evidence={"measurement_count": 1},
        input_wearable_evidence={},
        output_bmr_kcal=1700,
        output_activity_tdee_kcal=2300,
        output_effective_tdee_kcal=2300,
    )

    db_session.add_all(
        [bm, goal, day, analysis, session, weight, estimate, conv, settings, subscription, snapshot]
    )
    db_session.commit()

    meal = MealEntry(
        nutrition_day_id=day.id,
        user_id=user.id,
        meal_type="snacks",
        source="ai_assisted",
        ai_food_analysis_id=analysis.id,
        food_name_en_snapshot="Banana",
        food_name_tr_snapshot="Muz",
        portion_grams=Decimal("120.00"),
        calories_kcal_snapshot=Decimal("107.00"),
        protein_grams_snapshot=Decimal("1.30"),
        carbs_grams_snapshot=Decimal("27.00"),
        fat_grams_snapshot=Decimal("0.40"),
        logged_at=now,
    )
    wse = WorkoutSessionExercise(
        workout_session_id=session.id,
        user_id=user.id,
        exercise_name_en_snapshot="Squat",
        exercise_name_tr_snapshot="Squat",
        primary_muscle_group_snapshot="legs",
        equipment_snapshot="barbell",
        order_index=0,
    )
    rec = CalorieTargetRecommendation(
        user_id=user.id,
        energy_estimate_id=estimate.id,
        recommendation_signature="sig-cascade-test",
        generated_for_date=date(2026, 11, 4),
        current_calorie_target_kcal=2000,
        recommended_calorie_target_kcal=1900,
        delta_kcal=-100,
        confidence_level="medium",
        rationale_code="steady_fat_loss_adjustment",
    )
    msg = AIConversationMessage(
        conversation_id=conv.id,
        user_id=user.id,
        role="user",
        author_origin="client_user",
        content="Keep going!",
    )
    db_session.add_all([meal, wse, rec, msg])
    db_session.commit()

    wset = WorkoutSet(
        workout_session_exercise_id=wse.id,
        user_id=user.id,
        set_number=1,
        weight_kg=Decimal("100.00"),
        reps=8,
        is_completed=True,
        completed_at=now,
    )
    db_session.add(wset)
    db_session.commit()

    # Delete UserProfile at the SQL level to verify DB-level ON DELETE CASCADE
    db_session.execute(text("DELETE FROM user_profiles WHERE id = :uid"), {"uid": user.id.hex})
    db_session.commit()
    db_session.expire_all()

    for model_cls in (
        BodyMeasurement,
        FitnessGoal,
        NutritionDay,
        AIFoodAnalysis,
        MealEntry,
        WorkoutSession,
        WorkoutSessionExercise,
        WorkoutSet,
        WeightMeasurement,
        EnergyEstimate,
        CalorieTargetRecommendation,
        AIConversation,
        AIConversationMessage,
        EnergyCalculationSnapshot,
        UserSettings,
        UserSubscription,
    ):
        remaining = db_session.scalars(select(model_cls)).all()
        assert remaining == [], f"Expected 0 rows in {model_cls.__tablename__} after cascade delete"


def test_supabase_rls_statements_cover_all_18_tables() -> None:
    """Verify Supabase RLS statements enable RLS and define policies for all 18 tables."""
    statements = build_supabase_rls_statements()
    joined = "\n".join(statements)

    for table_name in ALL_CALORI_TABLES:
        assert f"ALTER TABLE {table_name} ENABLE ROW LEVEL SECURITY;" in joined
        assert f"ON {table_name} " in joined

    do_block = build_supabase_conditional_do_block()
    assert "REFERENCES auth.users (id) ON DELETE CASCADE" in do_block
    assert "rls_ai_conversation_messages_insert_client_user" in do_block
    assert "rls_user_subscriptions_select_own" in do_block


def test_ai_food_analysis_ownership_integrity_and_deletion_protection(db_session: Session) -> None:
    """Task 02.1: Verify composite FK (ai_food_analysis_id, user_id) blocks cross-user reference and deletion."""
    now = datetime.now(timezone.utc)
    user_a = UserProfile(email="ai_owner_a@calori.app")
    user_b = UserProfile(email="ai_owner_b@calori.app")
    db_session.add_all([user_a, user_b])
    db_session.commit()

    day_a = NutritionDay(user_id=user_a.id, log_date=date(2026, 11, 4))
    analysis_a = AIFoodAnalysis(
        user_id=user_a.id,
        source_type="text_description",
        provider_name="google_gemini",
        status="confirmed",
        confirmed_at=now,
        recognized_name_en="Greek Yogurt",
        recognized_name_tr="Süzme Yoğurt",
        estimated_portion_grams=Decimal("200.00"),
        estimated_calories_kcal=Decimal("130.00"),
        estimated_protein_grams=Decimal("20.00"),
        estimated_carbs_grams=Decimal("6.00"),
        estimated_fat_grams=Decimal("4.00"),
    )
    db_session.add_all([day_a, analysis_a])
    db_session.commit()

    # User A creates meal referencing analysis A -> succeeds
    meal_a = MealEntry(
        nutrition_day_id=day_a.id,
        user_id=user_a.id,
        ai_food_analysis_id=analysis_a.id,
        meal_type="breakfast",
        source="ai_assisted",
        food_name_en_snapshot="Greek Yogurt",
        food_name_tr_snapshot="Süzme Yoğurt",
        portion_grams=Decimal("200.00"),
        calories_kcal_snapshot=Decimal("130.00"),
        protein_grams_snapshot=Decimal("20.00"),
        carbs_grams_snapshot=Decimal("6.00"),
        fat_grams_snapshot=Decimal("4.00"),
        logged_at=now,
    )
    db_session.add(meal_a)
    db_session.commit()

    # Deleting analysis_a while meal_a references it must fail under NO ACTION (protects historical link)
    db_session.delete(analysis_a)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()


def test_fitness_goal_uninitialized_targets_and_lifecycle(db_session: Session) -> None:
    """Task 02.1: Verify FitnessGoal supports uninitialized (NULL) targets and validates consistency."""
    now = datetime.now(timezone.utc)
    user = UserProfile(email="fitness_targets@calori.app")
    db_session.add(user)
    db_session.commit()

    # 1. New onboarding profile without confirmed targets defaults to targets_status='not_set' with NULLs
    goal_uninitialized = FitnessGoal(
        user_id=user.id,
        primary_goal="lose_weight",
        activity_level="sedentary",
        goal_pace="steady",
        targets_status="not_set",
    )
    db_session.add(goal_uninitialized)
    db_session.commit()

    db_session.refresh(goal_uninitialized)
    assert goal_uninitialized.daily_calorie_target_kcal is None
    assert goal_uninitialized.daily_protein_target_grams is None
    assert goal_uninitialized.targets_status == "not_set"
    assert goal_uninitialized.targets_confirmed_at is None

    # 2. Transitioning to 'user_set' requires non-null targets AND confirmed_at
    goal_uninitialized.targets_status = "user_set"
    goal_uninitialized.daily_calorie_target_kcal = 2100
    # Omitting confirmed_at -> must fail check constraint
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 3. Supplying confirmed_at and target values -> succeeds
    goal_confirmed = db_session.scalar(select(FitnessGoal).where(FitnessGoal.user_id == user.id))
    goal_confirmed.targets_status = "user_set"
    goal_confirmed.daily_calorie_target_kcal = 2100
    goal_confirmed.daily_protein_target_grams = 150
    goal_confirmed.daily_carbs_target_grams = 220
    goal_confirmed.daily_fat_target_grams = 70
    goal_confirmed.daily_water_target_ml = 2800
    goal_confirmed.targets_confirmed_at = now
    db_session.commit()

    db_session.refresh(goal_confirmed)
    assert goal_confirmed.targets_status == "user_set"
    assert goal_confirmed.daily_calorie_target_kcal == 2100
    assert goal_confirmed.targets_confirmed_at is not None


def test_phase_2_6_activity_profile_and_strategy_constraints(db_session: Session) -> None:
    """Task 06.2.1: Verify activity profile, sport child rows, daily logs, and weight_loss_strategy constraints."""
    now = datetime.now(timezone.utc)
    user = UserProfile(email="phase26_constraints@calori.app")
    db_session.add(user)
    db_session.commit()

    # 1. muscle_preservation is rejected when primary_goal != 'lose_weight'
    bad_goal = FitnessGoal(
        user_id=user.id,
        primary_goal="gain_weight",
        weight_loss_strategy="muscle_preservation",
        activity_level="moderately_active",
        targets_status="not_set",
    )
    db_session.add(bad_goal)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 2. Resistance days=0 with non-null minutes fails ck_user_activity_profiles_resistance_pair
    bad_profile = UserActivityProfile(
        user_id=user.id,
        lifestyle_activity_level="mostly_sitting",
        sports_experience_level="beginner",
        resistance_days_per_week=0,
        resistance_minutes_per_session=45,
    )
    db_session.add(bad_profile)
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 3. Valid UserActivityProfile + UserActivityProfileSport + DailyActivityLog
    ap = UserActivityProfile(
        user_id=user.id,
        lifestyle_activity_level="lightly_active",
        sports_experience_level="intermediate",
        resistance_days_per_week=3,
        resistance_minutes_per_session=60,
        cardio_sessions_per_week=2,
        cardio_minutes_per_session=30,
        walking_days_per_week=5,
        walking_minutes_per_walking_day=45,
    )
    db_session.add(ap)
    db_session.commit()

    sport = UserActivityProfileSport(
        activity_profile_id=ap.id,
        user_id=user.id,
        sport_code="swimming",
        sessions_per_week=2,
        minutes_per_session=45,
    )
    log_row = DailyActivityLog(
        user_id=user.id,
        log_date=date(2026, 11, 4),
        activity_category="sport",
        sport_code="swimming",
        activity_label="Swimming",
        duration_minutes=45,
        source="manual",
    )
    db_session.add_all([sport, log_row])
    db_session.commit()
    assert sport.id is not None
    assert log_row.id is not None
    assert log_row.dedup_status == "primary"


def test_nullable_activity_level_and_check_constraint(db_session: Session) -> None:
    """Phase 2.6: Verify that fitness_goals.activity_level is nullable and check constraint enforces valid values."""
    user = UserProfile(email="nullable_act@calori.app")
    db_session.add(user)
    db_session.commit()

    # 1. Null activity_level is allowed
    goal_null_act = FitnessGoal(
        user_id=user.id,
        primary_goal="maintain_weight",
        activity_level=None,
        goal_pace="steady",
        targets_status="not_set",
    )
    db_session.add(goal_null_act)
    db_session.commit()
    assert goal_null_act.activity_level is None

    # 2. Invalid activity_level is rejected by CheckConstraint
    goal_null_act.activity_level = "extreme_olympian"
    with pytest.raises(IntegrityError):
        db_session.commit()
    db_session.rollback()

    # 3. Valid activity_level is accepted
    goal_valid = db_session.scalar(select(FitnessGoal).where(FitnessGoal.user_id == user.id))
    assert goal_valid is not None
    goal_valid.activity_level = "very_active"
    db_session.commit()
    assert goal_valid.activity_level == "very_active"



