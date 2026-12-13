import os
import uuid
from contextlib import contextmanager
import pytest
import psycopg
from alembic import command
from alembic.config import Config
from alembic.script import ScriptDirectory

LOCAL_DB_URL = "postgresql+psycopg://postgres@127.0.0.1:54329/postgres"
RAW_PG_URL = "postgresql://postgres@127.0.0.1:54329/postgres"

# Guarantee strict Alembic environment isolation
os.environ["ALEMBIC_TARGET_ENV"] = "local"
os.environ["LOCAL_DATABASE_URL"] = LOCAL_DB_URL


@contextmanager
def get_pg_conn():
    conn = psycopg.connect(RAW_PG_URL, autocommit=True, connect_timeout=3)
    try:
        yield conn
    finally:
        conn.close()


@pytest.fixture(scope="module", autouse=True)
def ensure_clean_pg17_database():
    """Verify local PostgreSQL 17.2 instance and ensure fresh database state."""
    try:
        with get_pg_conn() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT version();")
                version_str = cur.fetchone()[0]
                assert "PostgreSQL 17" in version_str, f"Expected PostgreSQL 17, got {version_str}"

                # Clean reset for integration test
                cur.execute("DROP SCHEMA IF EXISTS public CASCADE; CREATE SCHEMA public;")
                cur.execute("CREATE SCHEMA IF NOT EXISTS auth;")
                cur.execute("""
                    CREATE TABLE IF NOT EXISTS auth.users (
                        id UUID PRIMARY KEY,
                        email TEXT
                    );
                """)
    except Exception as exc:
        pytest.skip(f"Local PostgreSQL 17.2 instance not available on 127.0.0.1:54329: {exc}")


@pytest.fixture(scope="module")
def alembic_config():
    backend_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ini_path = os.path.join(backend_dir, "alembic.ini")
    config = Config(ini_path)
    config.set_main_option("script_location", os.path.join(backend_dir, "alembic"))
    return config


def test_01_migration_0001_to_0004_upgrade(alembic_config):
    """Test 1: Fresh PostgreSQL 17.2 database upgrade to 0004."""
    command.upgrade(alembic_config, "0004_nullable_fitness_goal_activity_level")

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            rev = cur.fetchone()[0]
            assert rev == "0004_nullable_fitness_goal_activity_level"


def test_02_verify_activity_level_nullable():
    """Test 2: Verify fitness_goals.activity_level column is nullable."""
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("""
                SELECT column_name, is_nullable, data_type
                FROM information_schema.columns
                WHERE table_name = 'fitness_goals' AND column_name = 'activity_level';
            """)
            col = cur.fetchone()
            assert col is not None
            assert col[1] == "YES", f"Expected nullable YES, got {col[1]}"


def test_03_and_04_insert_existing_and_null_activity_level():
    """Tests 3 & 4: Insert non-null record and NULL record."""
    user_a = uuid.uuid4()
    goal_a = uuid.uuid4()
    user_b = uuid.uuid4()
    goal_b = uuid.uuid4()

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_a, "user_a@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_a,))
            cur.execute("""
                INSERT INTO fitness_goals (id, user_id, primary_goal, activity_level)
                VALUES (%s, %s, 'lose_weight', 'moderately_active');
            """, (goal_a, user_a))

            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_b, "user_b@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_b,))
            cur.execute("""
                INSERT INTO fitness_goals (id, user_id, primary_goal, activity_level)
                VALUES (%s, %s, 'build_muscle', NULL);
            """, (goal_b, user_b))

            # Verify values
            cur.execute("SELECT activity_level FROM fitness_goals WHERE id = %s;", (goal_a,))
            assert cur.fetchone()[0] == "moderately_active"

            cur.execute("SELECT activity_level FROM fitness_goals WHERE id = %s;", (goal_b,))
            assert cur.fetchone()[0] is None


def test_05_and_06_downgrade_and_verify_conversion(alembic_config):
    """Tests 5 & 6: Downgrade to 0003 and verify NULL converted to 'sedentary'."""
    command.downgrade(alembic_config, "0003_activity_profile_and_baseline_identity")

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0003_activity_profile_and_baseline_identity"

            cur.execute("""
                SELECT is_nullable
                FROM information_schema.columns
                WHERE table_name = 'fitness_goals' AND column_name = 'activity_level';
            """)
            assert cur.fetchone()[0] == "NO"

            # Verify non-null preserved
            cur.execute("SELECT activity_level FROM fitness_goals WHERE primary_goal = 'lose_weight';")
            assert cur.fetchone()[0] == "moderately_active"

            # Verify NULL was converted to 'sedentary'
            cur.execute("SELECT activity_level FROM fitness_goals WHERE primary_goal = 'build_muscle';")
            assert cur.fetchone()[0] == "sedentary"


def test_07_re_upgrade_to_0004(alembic_config):
    """Test 7: Re-upgrade to 0004 and insert new NULL activity_level record."""
    command.upgrade(alembic_config, "0004_nullable_fitness_goal_activity_level")

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0004_nullable_fitness_goal_activity_level"

            cur.execute("""
                SELECT is_nullable
                FROM information_schema.columns
                WHERE table_name = 'fitness_goals' AND column_name = 'activity_level';
            """)
            assert cur.fetchone()[0] == "YES"

            user_c = uuid.uuid4()
            goal_c = uuid.uuid4()
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_c, "user_c@test.local"))
            cur.execute("INSERT INTO user_profiles (id) VALUES (%s);", (user_c,))
            cur.execute("""
                INSERT INTO fitness_goals (id, user_id, primary_goal, activity_level)
                VALUES (%s, %s, 'maintain_weight', NULL);
            """, (goal_c, user_c))

            cur.execute("SELECT activity_level FROM fitness_goals WHERE id = %s;", (goal_c,))
            assert cur.fetchone()[0] is None


def test_08_single_alembic_head_and_chain(alembic_config):
    """Test 8: Verify single Alembic head and intact migration chain."""
    script = ScriptDirectory.from_config(alembic_config)
    heads = script.get_heads()
    assert len(heads) == 1
    assert heads[0] == "0008_prod_dob_consent_indexes"

    history = list(script.walk_revisions())
    rev_chain = [r.revision for r in history]
    assert rev_chain == [
        "0008_prod_dob_consent_indexes",
        "0007_ai_vision_multi_item_analysis",
        "0006_age_not_eligible_status",
        "0005_energy_snapshots_and_nutrition_completeness",
        "0004_nullable_fitness_goal_activity_level",
        "0003_activity_profile_and_baseline_identity",
        "0002_schema_hardening",
        "0001_initial_calori_schema",
    ]
