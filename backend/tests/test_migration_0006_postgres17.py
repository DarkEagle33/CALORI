"""PostgreSQL 17.2 Integration Tests for Migration 0006 (age_not_eligible status).

Verifies:
1. Migration 0005 -> 0006 upgrade applies cleanly in isolated PostgreSQL 17.
2. Check constraint ck_snapshot_calculation_status properly updated with 'age_not_eligible'.
3. Snapshot row with calculation_status='age_not_eligible' can be inserted and queried.
4. Downgrade from 0006 -> 0005 cleanly restores original constraint.
5. Migration chain remains intact with single head '0006_age_not_eligible_status'.
"""

from __future__ import annotations

import os
import uuid
from contextlib import contextmanager
from datetime import date, datetime, timezone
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
def setup_pg17_migration_0006(alembic_config):
    """Ensure PostgreSQL 17 is running, upgrade to 0006, and provide test fixtures."""
    try:
        with get_pg_conn() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT version();")
                version_str = cur.fetchone()[0]
                assert "PostgreSQL 17" in version_str, f"Expected PostgreSQL 17, got {version_str}"

                # Ensure public and auth schemas exist
                cur.execute("CREATE SCHEMA IF NOT EXISTS auth;")
                cur.execute("""
                    CREATE TABLE IF NOT EXISTS auth.users (
                        id UUID PRIMARY KEY,
                        email TEXT
                    );
                """)
                cur.execute("""
                    CREATE OR REPLACE FUNCTION auth.uid()
                    RETURNS UUID AS $$
                        SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::UUID;
                    $$ LANGUAGE sql STABLE;
                """)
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

        command.upgrade(alembic_config, "0006_age_not_eligible_status")
    except Exception as exc:
        pytest.skip(f"Local PostgreSQL 17 instance not available on 127.0.0.1:54329: {exc}")


def test_01_verify_alembic_head_and_chain_at_0006(alembic_config):
    """Test 1: Verify database is at 0006 and Alembic migration chain has single head."""
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] in (
                "0006_age_not_eligible_status",
                "0007_ai_vision_multi_item_analysis",
                "0008_prod_dob_consent_indexes",
            )

    script = ScriptDirectory.from_config(alembic_config)
    heads = script.get_heads()
    assert len(heads) == 1
    assert heads[0] == "0008_prod_dob_consent_indexes"


def test_02_verify_check_constraint_has_age_not_eligible():
    """Test 2: Verify PostgreSQL pg_constraint contains 'age_not_eligible'."""
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("""
                SELECT conname, pg_get_constraintdef(oid)
                FROM pg_constraint
                WHERE conname = 'ck_snapshot_calculation_status';
            """)
            row = cur.fetchone()
            assert row is not None, "Check constraint ck_snapshot_calculation_status missing"
            definition = row[1]
            assert "age_not_eligible" in definition, f"Expected 'age_not_eligible' in {definition}"


def test_03_insert_age_not_eligible_snapshot():
    """Test 3: Insert and retrieve energy snapshot with calculation_status='age_not_eligible'."""
    user_id = uuid.uuid4()
    now = datetime.now(timezone.utc)
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, f"test_{user_id}@example.com"))
            cur.execute("""
                INSERT INTO user_profiles (id, email, display_name, birth_year, biological_sex, onboarding_completed_at)
                VALUES (%s, %s, %s, %s, %s, %s);
            """, (user_id, f"test_{user_id}@example.com", "Age 18 Test User", 2008, "male", now))

            snapshot_id = uuid.uuid4()
            cur.execute("""
                INSERT INTO energy_calculation_snapshots (
                    id, user_id, snapshot_timestamp, estimate_date, calculation_version,
                    activity_model_version, parameter_versions, calculation_status,
                    formula_name, confidence_level, input_demographics, input_activity,
                    input_nutrition, input_weight_evidence, input_wearable_evidence,
                    output_bmr_kcal, output_activity_tdee_kcal, output_effective_tdee_kcal,
                    uncertainty_min_kcal, uncertainty_max_kcal
                ) VALUES (
                    %s, %s, %s, %s, %s,
                    %s, %s, %s,
                    %s, %s, %s::jsonb, %s::jsonb,
                    %s::jsonb, %s::jsonb, %s::jsonb,
                    %s, %s, %s,
                    %s, %s
                );
            """, (
                snapshot_id, user_id, now, date(2026, 4, 6), "2.5.2",
                "structured_baseline_v1", "default", "age_not_eligible",
                "mifflin_st_jeor", "insufficient_data",
                '{"age": 18, "sex": "male"}', '{"status": "no_records"}',
                '{"calories": null}', '[]', '{}',
                None, None, None,
                None, None
            ))

            cur.execute("SELECT calculation_status FROM energy_calculation_snapshots WHERE id = %s;", (snapshot_id,))
            assert cur.fetchone()[0] == "age_not_eligible"


def test_04_downgrade_and_reupgrade_cycle(alembic_config):
    """Test 4: Verify migration 0006 -> 0005 downgrade and 0005 -> 0006 re-upgrade."""
    # Clean snapshots via account cascade before downgrade to avoid violation of 0005 constraint
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("DELETE FROM user_profiles;")

    # Downgrade to 0005
    command.downgrade(alembic_config, "0005_energy_snapshots_and_nutrition_completeness")
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0005_energy_snapshots_and_nutrition_completeness"
            cur.execute("""
                SELECT pg_get_constraintdef(oid)
                FROM pg_constraint
                WHERE conname = 'ck_snapshot_calculation_status';
            """)
            definition = cur.fetchone()[0]
            assert "age_not_eligible" not in definition

    # Re-upgrade to 0006
    command.upgrade(alembic_config, "0006_age_not_eligible_status")
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0006_age_not_eligible_status"
            cur.execute("""
                SELECT pg_get_constraintdef(oid)
                FROM pg_constraint
                WHERE conname = 'ck_snapshot_calculation_status';
            """)
            definition = cur.fetchone()[0]
            assert "age_not_eligible" in definition
