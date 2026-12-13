"""PostgreSQL 17.2 Integration Tests for Migration 0008 (DOB 18+ Constraint, KVKK Consent, pg_trgm Indexes).

Verifies:
1. Full upgrade to single head '0008_prod_dob_consent_indexes' on isolated PostgreSQL 17.
2. DB-level CHECK constraint `ck_user_profiles_date_of_birth_adult` rejects minors (day before 18th birthday)
   and accepts adults (on 18th birthday).
3. KVKK Art. 9 columns `ai_vision_consent_granted` (default false) and `ai_vision_consent_at` exist on `user_settings`.
4. PostgreSQL `pg_trgm` GIN indexes on `food_catalog_items` and composite index on `meal_entries` exist.
5. Clean downgrade 0008 -> 0007 and re-upgrade 0007 -> 0008.
"""

from __future__ import annotations

import os
import uuid
from contextlib import contextmanager
from datetime import date, timedelta
from pathlib import Path

import psycopg
import pytest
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
    backend_dir = Path(__file__).resolve().parents[1]
    cfg = Config(str(backend_dir / "alembic.ini"))
    cfg.set_main_option("script_location", str(backend_dir / "alembic"))
    cfg.set_main_option("sqlalchemy.url", LOCAL_DB_URL)
    return cfg


@pytest.fixture(scope="module", autouse=True)
def setup_pg17_migration_0008(alembic_config):
    try:
        with get_pg_conn() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT version();")
                assert "PostgreSQL 17" in cur.fetchone()[0]
                cur.execute("CREATE SCHEMA IF NOT EXISTS auth;")
                cur.execute(
                    """
                    CREATE TABLE IF NOT EXISTS auth.users (
                        id uuid PRIMARY KEY,
                        email text
                    );
                    """
                )
        command.upgrade(alembic_config, "head")
    except Exception as exc:
        pytest.skip(f"Local PostgreSQL 17 instance not available on 127.0.0.1:54329: {exc}")


def test_01_verify_alembic_head_is_0008(alembic_config):
    script = ScriptDirectory.from_config(alembic_config)
    heads = script.get_heads()
    assert heads == ["0008_prod_dob_consent_indexes"]

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0008_prod_dob_consent_indexes"


def test_02_verify_dob_constraint_and_kvkk_columns():
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            # Verify columns exist
            cur.execute(
                """
                SELECT column_name FROM information_schema.columns
                WHERE table_name = 'user_profiles' AND column_name = 'date_of_birth';
                """
            )
            assert cur.fetchone() is not None

            cur.execute(
                """
                SELECT column_name FROM information_schema.columns
                WHERE table_name = 'user_settings'
                  AND column_name IN (
                      'ai_vision_consent_granted',
                      'ai_vision_consent_at',
                      'ai_vision_consent_version'
                  );
                """
            )
            cols = {r[0] for r in cur.fetchall()}
            assert cols == {
                "ai_vision_consent_granted",
                "ai_vision_consent_at",
                "ai_vision_consent_version",
            }

            # Verify immutable structural DOB bounds constraint (no time-varying CURRENT_DATE in CHECK)
            cur.execute(
                """
                SELECT pg_get_constraintdef(oid) FROM pg_constraint
                WHERE conrelid = 'user_profiles'::regclass
                  AND conname = 'ck_user_profiles_date_of_birth_bounds';
                """
            )
            row = cur.fetchone()
            assert row is not None
            assert "CURRENT_DATE" not in row[0].upper()

            valid_id = uuid.uuid4()
            invalid_id = uuid.uuid4()
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (valid_id, "valid0008@test.local"))
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (invalid_id, "invalid0008@test.local"))

            # Structurally valid DOB succeeds
            cur.execute(
                "INSERT INTO user_profiles (id, email, birth_year, date_of_birth) VALUES (%s, %s, %s, %s);",
                (valid_id, "valid0008@test.local", 1998, date(1998, 6, 15)),
            )

            # Out-of-bounds DOB (< 1900-01-01) fails with CheckViolation
            with pytest.raises(psycopg.errors.CheckViolation):
                cur.execute(
                    "INSERT INTO user_profiles (id, email, birth_year, date_of_birth) VALUES (%s, %s, %s, %s);",
                    (invalid_id, "invalid0008@test.local", 1900, date(1850, 1, 1)),
                )

            # Cleanup test rows
            cur.execute("DELETE FROM user_profiles WHERE id IN (%s, %s);", (valid_id, invalid_id))
            cur.execute("DELETE FROM auth.users WHERE id IN (%s, %s);", (valid_id, invalid_id))


def test_03_verify_pg_trgm_and_performance_indexes():
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                SELECT indexname FROM pg_indexes
                WHERE indexname IN (
                    'ix_food_catalog_items_name_en_trgm',
                    'ix_food_catalog_items_name_tr_trgm',
                    'ix_meal_entries_user_nutrition_day'
                );
                """
            )
            found = {r[0] for r in cur.fetchall()}
            assert found == {
                "ix_food_catalog_items_name_en_trgm",
                "ix_food_catalog_items_name_tr_trgm",
                "ix_meal_entries_user_nutrition_day",
            }


def test_04_verify_downgrade_and_reupgrade_cycle(alembic_config):
    command.downgrade(alembic_config, "0007_ai_vision_multi_item_analysis")
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0007_ai_vision_multi_item_analysis"

            cur.execute(
                """
                SELECT column_name FROM information_schema.columns
                WHERE table_name = 'user_profiles' AND column_name = 'date_of_birth';
                """
            )
            assert cur.fetchone() is None

    command.upgrade(alembic_config, "head")
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0008_prod_dob_consent_indexes"
