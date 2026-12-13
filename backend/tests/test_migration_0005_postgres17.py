import os
import sys
import uuid
import json
import asyncio
from datetime import date, datetime, timezone
from decimal import Decimal
from contextlib import contextmanager

if sys.platform == "win32":
    asyncio.set_event_loop_policy(asyncio.WindowsSelectorEventLoopPolicy())

import pytest
import psycopg
from psycopg import sql
from alembic import command
from alembic.config import Config
from alembic.script import ScriptDirectory

LOCAL_DB_URL = "postgresql+psycopg://postgres@127.0.0.1:54329/postgres"
RAW_PG_URL = "postgresql://postgres@127.0.0.1:54329/postgres"

os.environ["ALEMBIC_TARGET_ENV"] = "local"
os.environ["LOCAL_DATABASE_URL"] = LOCAL_DB_URL


@contextmanager
def get_pg_conn():
    conn = psycopg.connect(RAW_PG_URL, autocommit=True, connect_timeout=3)
    try:
        yield conn
    finally:
        conn.close()


@pytest.fixture(scope="module")
def alembic_config():
    backend_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ini_path = os.path.join(backend_dir, "alembic.ini")
    config = Config(ini_path)
    config.set_main_option("script_location", os.path.join(backend_dir, "alembic"))
    return config


@pytest.fixture(scope="module", autouse=True)
def setup_pg17_environment(alembic_config):
    """Ensure PostgreSQL 17 is running, clean schema, setup Supabase auth emulation and roles."""
    try:
        with get_pg_conn() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT version();")
                version_str = cur.fetchone()[0]
                assert "PostgreSQL 17" in version_str, f"Expected PostgreSQL 17, got {version_str}"

                # Reset public schema
                cur.execute("DROP SCHEMA IF EXISTS public CASCADE; CREATE SCHEMA public;")
                cur.execute("CREATE SCHEMA IF NOT EXISTS auth;")

                # Setup Supabase auth mock
                cur.execute("""
                    CREATE TABLE IF NOT EXISTS auth.users (
                        id UUID PRIMARY KEY,
                        email TEXT
                    );
                """)

                # Setup auth.uid() function simulating Supabase JWT session claims
                cur.execute("""
                    CREATE OR REPLACE FUNCTION auth.uid()
                    RETURNS UUID AS $$
                        SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::UUID;
                    $$ LANGUAGE sql STABLE;
                """)

                # Setup roles authenticated and anon if they don't exist
                cur.execute("""
                    DO $$
                    BEGIN
                        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
                            CREATE ROLE authenticated;
                        END IF;
                        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
                            CREATE ROLE anon;
                        END IF;
                    END $$;
                """)

        # Start upgraded to 0005
        command.upgrade(alembic_config, "0005_energy_snapshots_and_nutrition_completeness")

    except Exception as exc:
        pytest.skip(f"Local PostgreSQL 17 instance not available on 127.0.0.1:54329: {exc}")


def test_01_verify_alembic_head_and_chain(alembic_config):
    """Test 1: Verify database is at 0005 and Alembic migration chain is intact."""
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0005_energy_snapshots_and_nutrition_completeness"

    script = ScriptDirectory.from_config(alembic_config)
    heads = script.get_heads()
    assert len(heads) == 1
    assert heads[0] == "0008_prod_dob_consent_indexes"


def test_02_verify_tables_columns_and_constraints():
    """Test 2: Verify energy_calculation_snapshots schema, constraints, and indexes."""
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            # Check energy_calculation_snapshots columns
            cur.execute("""
                SELECT column_name, data_type, is_nullable
                FROM information_schema.columns
                WHERE table_name = 'energy_calculation_snapshots'
                ORDER BY ordinal_position;
            """)
            cols = {row[0]: (row[1], row[2]) for row in cur.fetchall()}
            assert "id" in cols
            assert "user_id" in cols and cols["user_id"][1] == "NO"
            assert "snapshot_timestamp" in cols and cols["snapshot_timestamp"][1] == "NO"
            assert "estimate_date" in cols and cols["estimate_date"][1] == "NO"
            assert "calculation_version" in cols and cols["calculation_version"][1] == "NO"
            assert "calculation_status" in cols and cols["calculation_status"][1] == "NO"
            assert "input_demographics" in cols and cols["input_demographics"][0] == "json"
            assert "output_bmr_kcal" in cols and cols["output_bmr_kcal"][1] == "YES"
            assert "output_activity_tdee_kcal" in cols and cols["output_activity_tdee_kcal"][1] == "YES"
            assert "output_adaptive_tdee_kcal" in cols and cols["output_adaptive_tdee_kcal"][1] == "YES"
            assert "output_effective_tdee_kcal" in cols and cols["output_effective_tdee_kcal"][1] == "YES"

            # Check nutrition_days.logging_status
            cur.execute("""
                SELECT data_type, is_nullable, column_default
                FROM information_schema.columns
                WHERE table_name = 'nutrition_days' AND column_name = 'logging_status';
            """)
            nutr_col = cur.fetchone()
            assert nutr_col is not None
            assert nutr_col[1] == "NO"
            assert "no_records" in str(nutr_col[2])

            # Check check constraints
            cur.execute("""
                SELECT conname FROM pg_constraint WHERE conrelid = 'energy_calculation_snapshots'::regclass;
            """)
            connames = {row[0] for row in cur.fetchall()}
            assert "ck_snapshot_calculation_status" in connames
            assert "ck_snapshot_bmr_range" in connames
            assert "ck_snapshot_activity_tdee_range" in connames
            assert "ck_snapshot_effective_tdee_range" in connames
            assert "ck_snapshot_uncertainty_min_range" in connames
            assert "ck_snapshot_uncertainty_max_range" in connames

            # Check indexes
            cur.execute("""
                SELECT indexname FROM pg_indexes WHERE tablename = 'energy_calculation_snapshots';
            """)
            indexes = {row[0] for row in cur.fetchall()}
            assert "ix_energy_calculation_snapshots_user_time" in indexes
            assert "ix_energy_calculation_snapshots_user_date" in indexes


def test_03_nutrition_logging_status_lifecycle():
    """Test 3: Verify nutrition_days.logging_status lifecycle and constraint enforcement."""
    user_id = uuid.uuid4()
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, "nutr@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_id,))
            
            day_id = uuid.uuid4()
            cur.execute("""
                INSERT INTO nutrition_days (id, user_id, log_date, water_ml)
                VALUES (%s, %s, %s, 1000);
            """, (day_id, user_id, date.today()))

            cur.execute("SELECT logging_status FROM nutrition_days WHERE id = %s;", (day_id,))
            assert cur.fetchone()[0] == "no_records"

            # Valid transitions
            for valid_status in ("partial", "completed", "confirmed_zero", "no_records"):
                cur.execute("UPDATE nutrition_days SET logging_status = %s WHERE id = %s;", (valid_status, day_id))
                cur.execute("SELECT logging_status FROM nutrition_days WHERE id = %s;", (day_id,))
                assert cur.fetchone()[0] == valid_status

            # Invalid status rejected by check constraint
            with pytest.raises(psycopg.errors.CheckViolation):
                cur.execute("UPDATE nutrition_days SET logging_status = 'bogus' WHERE id = %s;", (day_id,))


def test_04_nullable_snapshot_outputs():
    """Test 4: Verify snapshot allows null outputs (insufficient data scenario)."""
    user_id = uuid.uuid4()
    snap_id = uuid.uuid4()
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, "nullsnap@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_id,))

            cur.execute("""
                INSERT INTO energy_calculation_snapshots (
                    id, user_id, snapshot_timestamp, estimate_date, calculation_version,
                    activity_model_version, parameter_versions, calculation_status, formula_name,
                    confidence_level, input_demographics, input_activity, input_nutrition,
                    input_weight_evidence, input_wearable_evidence,
                    output_bmr_kcal, output_activity_tdee_kcal, output_adaptive_tdee_kcal, output_effective_tdee_kcal
                ) VALUES (
                    %s, %s, NOW(), %s, 'energy_engine_v2.2',
                    'v2.2-unapproved', 'mifflin:1990', 'insufficient_evidence', 'mifflin_st_jeor',
                    'insufficient_data', '{}'::json, '{}'::json, '{}'::json,
                    '{}'::json, '{}'::json,
                    NULL, NULL, NULL, NULL
                );
            """, (snap_id, user_id, date.today()))

            cur.execute("""
                SELECT output_bmr_kcal, output_activity_tdee_kcal, output_adaptive_tdee_kcal, output_effective_tdee_kcal
                FROM energy_calculation_snapshots WHERE id = %s;
            """, (snap_id,))
            row = cur.fetchone()
            assert row == (None, None, None, None)


def test_05_rls_security_isolation_and_cross_user_rejection():
    """Test 5: RLS enforcement between authenticated users."""
    user_a = uuid.uuid4()
    user_b = uuid.uuid4()
    snap_a = uuid.uuid4()
    snap_b = uuid.uuid4()

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_a, "user_a@rls.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_a,))
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_b, "user_b@rls.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_b,))

            cur.execute("GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;")
            cur.execute("GRANT USAGE ON SCHEMA public TO authenticated;")

            # 1. As User A: can insert and select own snapshot
            cur.execute(f"SET ROLE authenticated; SET request.jwt.claim.sub = '{user_a}';")
            cur.execute("""
                INSERT INTO energy_calculation_snapshots (
                    id, user_id, snapshot_timestamp, estimate_date, calculation_version,
                    activity_model_version, parameter_versions, calculation_status, formula_name,
                    confidence_level, input_demographics, input_activity, input_nutrition,
                    input_weight_evidence, input_wearable_evidence,
                    output_bmr_kcal, output_effective_tdee_kcal
                ) VALUES (
                    %s, %s, NOW(), %s, 'energy_engine_v2.2',
                    'v2.2', 'mifflin:1990', 'complete', 'mifflin_st_jeor',
                    'high', '{\"sex\": \"male\"}'::json, '{}'::json, '{}'::json,
                    '{}'::json, '{}'::json, 1750, 2400
                );
            """, (snap_a, user_a, date.today()))

            cur.execute("SELECT id, output_effective_tdee_kcal FROM energy_calculation_snapshots WHERE id = %s;", (snap_a,))
            res_a = cur.fetchone()
            assert res_a is not None and res_a[0] == snap_a

            # 2. As User A: attempt to insert for User B -> MUST FAIL with RLS Check Violation
            with pytest.raises(psycopg.errors.InsufficientPrivilege):
                cur.execute("""
                    INSERT INTO energy_calculation_snapshots (
                        id, user_id, snapshot_timestamp, estimate_date, calculation_version,
                        activity_model_version, parameter_versions, calculation_status, formula_name,
                        confidence_level, input_demographics, input_activity, input_nutrition,
                        input_weight_evidence, input_wearable_evidence
                    ) VALUES (
                        %s, %s, NOW(), %s, 'energy_engine_v2.2',
                        'v2.2', 'mifflin:1990', 'complete', 'mifflin_st_jeor',
                        'high', '{}'::json, '{}'::json, '{}'::json,
                        '{}'::json, '{}'::json
                    );
                """, (snap_b, user_b, date.today()))

            # Reset role to superuser to insert User B snapshot
            cur.execute("RESET ROLE;")
            cur.execute("""
                INSERT INTO energy_calculation_snapshots (
                    id, user_id, snapshot_timestamp, estimate_date, calculation_version,
                    activity_model_version, parameter_versions, calculation_status, formula_name,
                    confidence_level, input_demographics, input_activity, input_nutrition,
                    input_weight_evidence, input_wearable_evidence,
                    output_bmr_kcal, output_effective_tdee_kcal
                ) VALUES (
                    %s, %s, NOW(), %s, 'energy_engine_v2.2',
                    'v2.2', 'mifflin:1990', 'complete', 'mifflin_st_jeor',
                    'high', '{}'::json, '{}'::json, '{}'::json,
                    '{}'::json, '{}'::json, 1600, 2100
                );
            """, (snap_b, user_b, date.today()))

            # 3. As User A: cannot see User B snapshot
            cur.execute(f"SET ROLE authenticated; SET request.jwt.claim.sub = '{user_a}';")
            cur.execute("SELECT id FROM energy_calculation_snapshots WHERE id = %s;", (snap_b,))
            assert cur.fetchone() is None

            cur.execute("RESET ROLE;")


def test_06_immutability_trigger_blocks_update_and_direct_delete():
    """Test 6: Triggers block direct UPDATE and direct DELETE even for table owner/superuser."""
    user_id = uuid.uuid4()
    snap_id = uuid.uuid4()

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, "immut@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_id,))

            cur.execute("""
                INSERT INTO energy_calculation_snapshots (
                    id, user_id, snapshot_timestamp, estimate_date, calculation_version,
                    activity_model_version, parameter_versions, calculation_status, formula_name,
                    confidence_level, input_demographics, input_activity, input_nutrition,
                    input_weight_evidence, input_wearable_evidence,
                    output_bmr_kcal, output_effective_tdee_kcal
                ) VALUES (
                    %s, %s, NOW(), %s, 'energy_engine_v2.2',
                    'v2.2', 'mifflin:1990', 'complete', 'mifflin_st_jeor',
                    'high', '{}'::json, '{}'::json, '{}'::json,
                    '{}'::json, '{}'::json, 1750, 2400
                );
            """, (snap_id, user_id, date.today()))

            # 1. Direct UPDATE is blocked by trigger
            with pytest.raises(psycopg.errors.RaiseException, match="immutable and cannot be updated"):
                cur.execute("UPDATE energy_calculation_snapshots SET output_bmr_kcal = 1800 WHERE id = %s;", (snap_id,))

            # 2. Direct DELETE is blocked by trigger while parent user_profiles row exists
            with pytest.raises(psycopg.errors.RaiseException, match="Direct deletion of energy_calculation_snapshots is forbidden"):
                cur.execute("DELETE FROM energy_calculation_snapshots WHERE id = %s;", (snap_id,))


def test_07_account_deletion_cascade_succeeds():
    """Test 7: Deleting user_profiles cascades and cleanly deletes snapshots."""
    user_id = uuid.uuid4()
    snap_id = uuid.uuid4()

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, "cascade@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_id,))

            cur.execute("""
                INSERT INTO energy_calculation_snapshots (
                    id, user_id, snapshot_timestamp, estimate_date, calculation_version,
                    activity_model_version, parameter_versions, calculation_status, formula_name,
                    confidence_level, input_demographics, input_activity, input_nutrition,
                    input_weight_evidence, input_wearable_evidence,
                    output_bmr_kcal, output_effective_tdee_kcal
                ) VALUES (
                    %s, %s, NOW(), %s, 'energy_engine_v2.2',
                    'v2.2', 'mifflin:1990', 'complete', 'mifflin_st_jeor',
                    'high', '{}'::json, '{}'::json, '{}'::json,
                    '{}'::json, '{}'::json, 1750, 2400
                );
            """, (snap_id, user_id, date.today()))

            # Verify snapshot exists
            cur.execute("SELECT id FROM energy_calculation_snapshots WHERE id = %s;", (snap_id,))
            assert cur.fetchone() is not None

            # Delete parent user profile -> cascade MUST succeed without trigger exception
            cur.execute("DELETE FROM user_profiles WHERE id = %s;", (user_id,))

            # Verify snapshot was removed by cascade
            cur.execute("SELECT id FROM energy_calculation_snapshots WHERE id = %s;", (snap_id,))
            assert cur.fetchone() is None


def test_08_migration_0005_backfill_and_downgrade_cycle(alembic_config):
    """Test 8: Test migration backfill on existing data and clean downgrade/re-upgrade."""
    # 1. Downgrade to 0004
    command.downgrade(alembic_config, "0004_nullable_fitness_goal_activity_level")

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0004_nullable_fitness_goal_activity_level"

            user_test = uuid.uuid4()
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_test, "backfill@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_test,))

            # Day 1: Has a meal entry
            day_with_meals = uuid.uuid4()
            cur.execute("""
                INSERT INTO nutrition_days (id, user_id, log_date, water_ml)
                VALUES (%s, %s, '2026-10-01', 500);
            """, (day_with_meals, user_test))

            cur.execute("""
                INSERT INTO meal_entries (
                    id, nutrition_day_id, user_id, meal_type, source, portion_grams,
                    food_name_en_snapshot, food_name_tr_snapshot,
                    calories_kcal_snapshot, protein_grams_snapshot, carbs_grams_snapshot, fat_grams_snapshot,
                    logged_at
                ) VALUES (
                    %s, %s, %s, 'breakfast', 'manual', 100,
                    'Oats', 'Yulaf',
                    300, 10, 50, 5,
                    NOW()
                );
            """, (uuid.uuid4(), day_with_meals, user_test))

            # Day 2: Has no meal entries
            day_no_meals = uuid.uuid4()
            cur.execute("""
                INSERT INTO nutrition_days (id, user_id, log_date, water_ml)
                VALUES (%s, %s, '2026-10-02', 0);
            """, (day_no_meals, user_test))

    # 2. Upgrade to 0005: triggers backfill
    command.upgrade(alembic_config, "0005_energy_snapshots_and_nutrition_completeness")

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0005_energy_snapshots_and_nutrition_completeness"

            # Verify Day 1 backfilled to 'partial'
            cur.execute("SELECT logging_status FROM nutrition_days WHERE id = %s;", (day_with_meals,))
            assert cur.fetchone()[0] == "partial"

            # Verify Day 2 backfilled to 'no_records'
            cur.execute("SELECT logging_status FROM nutrition_days WHERE id = %s;", (day_no_meals,))
            assert cur.fetchone()[0] == "no_records"


@pytest.mark.asyncio
async def test_09_snapshot_idempotency_service_evaluation(alembic_config):
    """Test 9: Snapshot idempotency policy: retries deduplicate, changed inputs append new audit row."""
    # Ensure DB schema matches current ORM head before executing SQLAlchemy ORM service tests
    command.upgrade(alembic_config, "head")
    from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker, AsyncSession
    from app.services.analytics_service import evaluate_or_get_energy_estimate
    from app.models.analytics import EnergyCalculationSnapshot, WeightMeasurement
    from app.models.user_profile import UserProfile, FitnessGoal, BodyMeasurement
    from sqlalchemy import select, func, text

    engine = create_async_engine(LOCAL_DB_URL)
    async_session = async_sessionmaker(engine, expire_on_commit=False, class_=AsyncSession)

    user_id = uuid.uuid4()
    meas_id = uuid.uuid4()
    today = date.today()
    now = datetime.now(timezone.utc)

    async with async_session() as session:
        # Create auth user row first
        await session.execute(text("INSERT INTO auth.users (id, email) VALUES (:uid, 'idem@test.local')"), {"uid": user_id})

        profile = UserProfile(
            id=user_id,
            birth_year=1995,
            biological_sex="male",
        )
        session.add(profile)
        await session.flush()

        meas = BodyMeasurement(
            id=meas_id,
            user_id=user_id,
            height_cm=Decimal("180.0"),
            weight_kg=Decimal("78.0"),
            origin="onboarding",
            measured_at=now,
        )
        session.add(meas)
        await session.flush()

        profile.initial_measurement_id = meas_id

        goal = FitnessGoal(
            user_id=user_id,
            primary_goal="maintain_weight",
            activity_level="moderately_active",
        )
        session.add(goal)
        await session.commit()

        # 1. First evaluation: snapshot created
        res1 = await evaluate_or_get_energy_estimate(session, user_id)
        await session.commit()
        assert res1.bmr_kcal is not None

        stmt_count = select(func.count()).select_from(EnergyCalculationSnapshot).where(EnergyCalculationSnapshot.user_id == user_id)
        snap_count_1 = await session.scalar(stmt_count)
        assert snap_count_1 == 1

        # 2. Second evaluation (identical retry / timeout recovery): MUST DEDUPLICATE (idempotent)
        res2 = await evaluate_or_get_energy_estimate(session, user_id)
        await session.commit()
        snap_count_2 = await session.scalar(stmt_count)
        assert snap_count_2 == 1, "Idempotency failed: duplicate snapshot created for identical inputs"

        # 3. Third evaluation after input change (new weight measurement logged): MUST APPEND new snapshot
        new_weight = WeightMeasurement(
            id=uuid.uuid4(),
            user_id=user_id,
            log_date=today,
            measured_at=now,
            weight_kg=Decimal("82.5"),
            source="manual",
        )
        session.add(new_weight)
        await session.commit()

        res3 = await evaluate_or_get_energy_estimate(session, user_id)
        await session.commit()
        snap_count_3 = await session.scalar(stmt_count)
        assert snap_count_3 == 2, "Audit preservation failed: distinct calculation inputs must record new snapshot"

    await engine.dispose()

