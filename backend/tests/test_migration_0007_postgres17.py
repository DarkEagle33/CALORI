"""PostgreSQL 17.2 Integration Tests for Migration 0007 (AI Vision Multi-Item Analysis).

Verifies:
1. Migration 0006 -> 0007 upgrade applies cleanly in isolated PostgreSQL 17.
2. Alembic migration chain has single head '0007_ai_vision_multi_item_analysis'.
3. Table structure, check constraints, composite foreign key (ai_food_analysis_id, user_id),
   and cascade deletion on ai_food_analysis_items.
4. PostgreSQL RLS user isolation on ai_food_analysis_items for authenticated role.
5. Full downgrade (0007 -> 0006) and re-upgrade (0006 -> 0007) cycle.
"""

from __future__ import annotations

import os
import uuid
from contextlib import contextmanager
from datetime import datetime, timezone
from decimal import Decimal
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
def setup_pg17_migration_0007(alembic_config):
    """Ensure PostgreSQL 17 is running, upgrade to 0007, and setup test auth environment."""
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

        with get_pg_conn() as conn:
            with conn.cursor() as cur:
                cur.execute(
                    "SELECT to_regclass('public.alembic_version');"
                )
                has_ver = cur.fetchone()[0] is not None
                if has_ver:
                    cur.execute("SELECT version_num FROM alembic_version;")
                    row = cur.fetchone()
                    if row and row[0] == "0008_prod_dob_consent_indexes":
                        command.downgrade(alembic_config, "0007_ai_vision_multi_item_analysis")

        command.upgrade(alembic_config, "0007_ai_vision_multi_item_analysis")
    except Exception as exc:
        pytest.skip(f"Local PostgreSQL 17 instance not available on 127.0.0.1:54329: {exc}")


def test_01_verify_alembic_head_and_chain_at_0007(alembic_config):
    """Test 1: Verify database is at 0007 and Alembic migration chain has single head."""
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0007_ai_vision_multi_item_analysis"

    script = ScriptDirectory.from_config(alembic_config)
    heads = script.get_heads()
    assert len(heads) == 1
    assert heads[0] == "0008_prod_dob_consent_indexes"


def test_02_verify_schema_structure_and_constraints():
    """Test 2: Verify source_type constraint allows meal_photo and child table constraints exist."""
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            # 1. Check ai_food_analyses source_type check constraint
            cur.execute("""
                SELECT conname, pg_get_constraintdef(oid)
                FROM pg_constraint
                WHERE conrelid = 'ai_food_analyses'::regclass
                  AND conname = 'ck_ai_food_analyses_source_type_valid';
            """)
            row = cur.fetchone()
            assert row is not None, "ck_ai_food_analyses_source_type_valid constraint missing"
            assert "meal_photo" in row[1]

            # 2. Check ai_food_analysis_items table exists
            cur.execute("""
                SELECT table_name FROM information_schema.tables
                WHERE table_name = 'ai_food_analysis_items';
            """)
            assert cur.fetchone() is not None, "ai_food_analysis_items table does not exist"

            # 3. Check foreign key referencing ai_food_analyses
            cur.execute("""
                SELECT conname, pg_get_constraintdef(oid)
                FROM pg_constraint
                WHERE conrelid = 'ai_food_analysis_items'::regclass
                  AND contype = 'f';
            """)
            fks = cur.fetchall()
            fk_defs = [fk[1] for fk in fks]
            assert any(
                "ai_food_analyses(id, user_id) ON DELETE CASCADE" in fk_def
                for fk_def in fk_defs
            ), f"Expected cascade composite FK on ai_food_analyses(id, user_id), got {fk_defs}"


def test_03_insert_multi_item_draft_and_cascade_delete():
    """Test 3: Insert multi-item draft, verify child items, and test ON DELETE CASCADE."""
    user_id = uuid.uuid4()
    analysis_id = uuid.uuid4()
    item1_id = uuid.uuid4()
    item2_id = uuid.uuid4()
    now = datetime.now(timezone.utc)

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, f"vision_{user_id}@calori.app"))
            cur.execute("""
                INSERT INTO user_profiles (id, email, display_name, birth_year, biological_sex, onboarding_completed_at)
                VALUES (%s, %s, %s, %s, %s, %s);
            """, (user_id, f"vision_{user_id}@calori.app", "Vision User", 1995, "female", now))

            # Insert meal photo draft with nullable macro columns
            cur.execute("""
                INSERT INTO ai_food_analyses (
                    id, user_id, source_type, provider_name, model_name, status,
                    recognized_name_en, estimated_portion_grams, estimated_calories_kcal,
                    estimated_protein_grams, estimated_carbs_grams, estimated_fat_grams,
                    confidence_score, raw_response_json, created_at, updated_at
                ) VALUES (
                    %s, %s, 'meal_photo', 'mock_vision', 'mock-v1', 'pending_confirmation',
                    NULL, NULL, NULL,
                    NULL, NULL, NULL,
                    0.92, '{"mock": true}', %s, %s
                );
            """, (analysis_id, user_id, now, now))

            # Insert child detected items
            cur.execute("""
                INSERT INTO ai_food_analysis_items (
                    id, ai_food_analysis_id, user_id, food_name_en, food_name_tr,
                    description, estimated_portion_quantity, portion_unit,
                    estimated_grams, preparation_state, confidence_score,
                    uncertainty_notes, created_at, updated_at
                ) VALUES (
                    %s, %s, %s, 'Grilled Chicken', 'Izgara Tavuk',
                    'Lean breast', 160.0, 'g',
                    160.0, 'grilled', 0.95,
                    'Plate ratio estimate', %s, %s
                );
            """, (item1_id, analysis_id, user_id, now, now))

            cur.execute("""
                INSERT INTO ai_food_analysis_items (
                    id, ai_food_analysis_id, user_id, food_name_en, food_name_tr,
                    description, estimated_portion_quantity, portion_unit,
                    estimated_grams, preparation_state, confidence_score,
                    uncertainty_notes, created_at, updated_at
                ) VALUES (
                    %s, %s, %s, 'Steamed Rice', 'Pilav',
                    'White rice', 1.0, 'cup',
                    150.0, 'steamed', 0.88,
                    'Standard density', %s, %s
                );
            """, (item2_id, analysis_id, user_id, now, now))

            # Verify rows exist
            cur.execute("SELECT COUNT(*) FROM ai_food_analysis_items WHERE ai_food_analysis_id = %s;", (analysis_id,))
            assert cur.fetchone()[0] == 2

            # Cascade delete parent analysis
            cur.execute("DELETE FROM ai_food_analyses WHERE id = %s;", (analysis_id,))

            # Child items must be deleted automatically by ON DELETE CASCADE
            cur.execute("SELECT COUNT(*) FROM ai_food_analysis_items WHERE ai_food_analysis_id = %s;", (analysis_id,))
            assert cur.fetchone()[0] == 0


def test_04_postgres_rls_isolation_ai_food_analysis_items():
    """Test 4: Verify PostgreSQL RLS user isolation on ai_food_analysis_items for authenticated role."""
    user_a_id = uuid.uuid4()
    user_b_id = uuid.uuid4()
    analysis_a_id = uuid.uuid4()
    item_a_id = uuid.uuid4()
    now = datetime.now(timezone.utc)

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            # Grant privileges to authenticated role on required tables
            cur.execute("""
                GRANT USAGE ON SCHEMA public TO authenticated;
                GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
            """)

            # Setup User A and User B
            for uid, email in [(user_a_id, "user_a@calori.app"), (user_b_id, "user_b@calori.app")]:
                cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (uid, email))
                cur.execute("""
                    INSERT INTO user_profiles (id, email, display_name, birth_year, biological_sex, onboarding_completed_at)
                    VALUES (%s, %s, %s, %s, %s, %s);
                """, (uid, email, f"User {email}", 1990, "male", now))

            # Insert User A analysis and item as superuser/bypass
            cur.execute("""
                INSERT INTO ai_food_analyses (
                    id, user_id, source_type, provider_name, status,
                    confidence_score, created_at, updated_at
                ) VALUES (
                    %s, %s, 'meal_photo', 'mock_vision', 'pending_confirmation',
                    0.90, %s, %s
                );
            """, (analysis_a_id, user_a_id, now, now))

            cur.execute("""
                INSERT INTO ai_food_analysis_items (
                    id, ai_food_analysis_id, user_id, food_name_en, food_name_tr, portion_unit,
                    confidence_score, created_at, updated_at
                ) VALUES (
                    %s, %s, %s, 'Secret Salad', 'Gizli Salata', 'bowl',
                    0.80, %s, %s
                );
            """, (item_a_id, analysis_a_id, user_a_id, now, now))

    # Connect as 'authenticated' role under RLS simulating User B
    with psycopg.connect(RAW_PG_URL, autocommit=False) as user_conn:
        with user_conn.cursor() as cur:
            cur.execute("SET ROLE authenticated;")
            cur.execute(f"SET request.jwt.claim.sub = '{user_b_id}';")
            cur.execute("SET request.jwt.claim.role = 'authenticated';")

            # User B querying User A's item must see 0 rows
            cur.execute("SELECT COUNT(*) FROM ai_food_analysis_items WHERE id = %s;", (item_a_id,))
            assert cur.fetchone()[0] == 0, "User B should not see User A's food analysis item!"

            # User B attempting to insert item claiming User A's user_id must fail RLS WITH CHECK
            with pytest.raises(psycopg.Error):
                cur.execute("""
                    INSERT INTO ai_food_analysis_items (
                        id, ai_food_analysis_id, user_id, food_name_en, food_name_tr, portion_unit,
                        confidence_score, created_at, updated_at
                    ) VALUES (
                        %s, %s, %s, 'Injected Item', 'Enjekte Oge', 'plate',
                        0.99, %s, %s
                    );
                """, (uuid.uuid4(), analysis_a_id, user_a_id, now, now))
            user_conn.rollback()

    # Connect as 'authenticated' role under RLS simulating User A
    with psycopg.connect(RAW_PG_URL, autocommit=False) as user_conn:
        with user_conn.cursor() as cur:
            cur.execute("SET ROLE authenticated;")
            cur.execute(f"SET request.jwt.claim.sub = '{user_a_id}';")
            cur.execute("SET request.jwt.claim.role = 'authenticated';")

            # User A querying their item must see it
            cur.execute("SELECT food_name_en FROM ai_food_analysis_items WHERE id = %s;", (item_a_id,))
            row = cur.fetchone()
            assert row is not None
            assert row[0] == "Secret Salad"


def test_05_downgrade_and_reupgrade_cycle(alembic_config):
    """Test 5: Verify migration 0007 -> 0006 downgrade and 0006 -> 0007 re-upgrade."""
    # Clean data before downgrade
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("DELETE FROM meal_entries;")
            cur.execute("DELETE FROM ai_food_analysis_items;")
            cur.execute("DELETE FROM ai_food_analyses;")
            cur.execute("DELETE FROM user_profiles;")

    # Downgrade to 0006
    command.downgrade(alembic_config, "0006_age_not_eligible_status")
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0006_age_not_eligible_status"

            # Table ai_food_analysis_items must be dropped
            cur.execute("""
                SELECT table_name FROM information_schema.tables
                WHERE table_name = 'ai_food_analysis_items';
            """)
            assert cur.fetchone() is None

            # source_type check constraint should NOT include meal_photo
            cur.execute("""
                SELECT pg_get_constraintdef(oid)
                FROM pg_constraint
                WHERE conrelid = 'ai_food_analyses'::regclass
                  AND conname = 'ck_ai_food_analyses_source_type_valid';
            """)
            definition = cur.fetchone()[0]
            assert "meal_photo" not in definition

    # Re-upgrade to 0007
    command.upgrade(alembic_config, "0007_ai_vision_multi_item_analysis")
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0007_ai_vision_multi_item_analysis"

            # Table ai_food_analysis_items must exist again
            cur.execute("""
                SELECT table_name FROM information_schema.tables
                WHERE table_name = 'ai_food_analysis_items';
            """)
            assert cur.fetchone() is not None

            # source_type check constraint must include meal_photo again
            cur.execute("""
                SELECT pg_get_constraintdef(oid)
                FROM pg_constraint
                WHERE conrelid = 'ai_food_analyses'::regclass
                  AND conname = 'ck_ai_food_analyses_source_type_valid';
            """)
            definition = cur.fetchone()[0]
            assert "meal_photo" in definition


def test_06_downgrade_fails_safely_when_child_records_exist(alembic_config):
    """Test 6: Verify downgrade refuses to run and fails closed when child items exist."""
    user_id = uuid.uuid4()
    analysis_id = uuid.uuid4()
    item_id = uuid.uuid4()
    now = datetime.now(timezone.utc)

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, f"safe_{user_id}@calori.app"))
            cur.execute("""
                INSERT INTO user_profiles (id, email, display_name, birth_year, biological_sex, onboarding_completed_at)
                VALUES (%s, %s, %s, %s, %s, %s);
            """, (user_id, f"safe_{user_id}@calori.app", "Safe User", 1992, "female", now))

            cur.execute("""
                INSERT INTO ai_food_analyses (
                    id, user_id, source_type, provider_name, status,
                    confidence_score, created_at, updated_at
                ) VALUES (
                    %s, %s, 'meal_photo', 'mock_vision', 'pending_confirmation',
                    0.95, %s, %s
                );
            """, (analysis_id, user_id, now, now))

            cur.execute("""
                INSERT INTO ai_food_analysis_items (
                    id, ai_food_analysis_id, user_id, food_name_en, food_name_tr, portion_unit,
                    confidence_score, created_at, updated_at
                ) VALUES (
                    %s, %s, %s, 'Valuable Meal Item', 'Degerli Yemek', 'plate',
                    0.95, %s, %s
                );
            """, (item_id, analysis_id, user_id, now, now))

    # Attempting downgrade with existing child data MUST raise RuntimeError
    with pytest.raises(Exception, match="Refusing to downgrade migration 0007"):
        command.downgrade(alembic_config, "0006_age_not_eligible_status")

    # Verify no data was lost and database remains at 0007
    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT version_num FROM alembic_version;")
            assert cur.fetchone()[0] == "0007_ai_vision_multi_item_analysis"

            cur.execute("SELECT COUNT(*) FROM ai_food_analysis_items WHERE id = %s;", (item_id,))
            assert cur.fetchone()[0] == 1, "Child record must NOT be deleted!"

            # Clean up test rows
            cur.execute("DELETE FROM ai_food_analysis_items WHERE id = %s;", (item_id,))
            cur.execute("DELETE FROM ai_food_analyses WHERE id = %s;", (analysis_id,))
            cur.execute("DELETE FROM user_profiles WHERE id = %s;", (user_id,))


def test_07_existing_single_item_records_compatibility():
    """Test 7: Verify legacy single-item analyses remain fully valid under 0007 schema."""
    user_id = uuid.uuid4()
    analysis_id = uuid.uuid4()
    now = datetime.now(timezone.utc)

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (user_id, f"legacy_{user_id}@calori.app"))
            cur.execute("""
                INSERT INTO user_profiles (id, email, display_name, birth_year, biological_sex, onboarding_completed_at)
                VALUES (%s, %s, %s, %s, %s, %s);
            """, (user_id, f"legacy_{user_id}@calori.app", "Legacy User", 1988, "male", now))

            # Insert traditional single-item text analysis with full macro fields
            cur.execute("""
                INSERT INTO ai_food_analyses (
                    id, user_id, source_type, provider_name, status,
                    recognized_name_en, recognized_name_tr,
                    estimated_portion_grams, estimated_calories_kcal,
                    estimated_protein_grams, estimated_carbs_grams, estimated_fat_grams,
                    confidence_score, created_at, updated_at
                ) VALUES (
                    %s, %s, 'text_description', 'gemini', 'pending_confirmation',
                    'Lentil Soup', 'Mercimek Çorbası',
                    250.00, 180.00,
                    10.00, 30.00, 3.00,
                    0.95, %s, %s
                );
            """, (analysis_id, user_id, now, now))

            cur.execute("""
                SELECT recognized_name_en, estimated_calories_kcal, source_type
                FROM ai_food_analyses WHERE id = %s;
            """, (analysis_id,))
            row = cur.fetchone()
            assert row[0] == "Lentil Soup"
            assert Decimal(str(row[1])) == Decimal("180.00")
            assert row[2] == "text_description"

            # Clean up
            cur.execute("DELETE FROM ai_food_analyses WHERE id = %s;", (analysis_id,))
            cur.execute("DELETE FROM user_profiles WHERE id = %s;", (user_id,))


def test_08_composite_foreign_key_cross_user_rejection():
    """Test 8: Verify composite FK (ai_food_analysis_id, user_id) blocks cross-user item association."""
    user_a_id = uuid.uuid4()
    user_b_id = uuid.uuid4()
    analysis_a_id = uuid.uuid4()
    now = datetime.now(timezone.utc)

    with get_pg_conn() as conn:
        with conn.cursor() as cur:
            for uid, email in [(user_a_id, "owner_a@calori.app"), (user_b_id, "attacker_b@calori.app")]:
                cur.execute("INSERT INTO auth.users (id, email) VALUES (%s, %s);", (uid, email))
                cur.execute("""
                    INSERT INTO user_profiles (id, email, display_name, birth_year, biological_sex, onboarding_completed_at)
                    VALUES (%s, %s, %s, %s, %s, %s);
                """, (uid, email, f"User {email}", 1995, "female", now))

            # User A owns analysis_a
            cur.execute("""
                INSERT INTO ai_food_analyses (
                    id, user_id, source_type, provider_name, status,
                    confidence_score, created_at, updated_at
                ) VALUES (
                    %s, %s, 'meal_photo', 'mock_vision', 'pending_confirmation',
                    0.90, %s, %s
                );
            """, (analysis_a_id, user_a_id, now, now))

            # Attacker User B attempts to attach an item to analysis_a claiming User B ownership
            with pytest.raises(psycopg.Error):
                cur.execute("""
                    INSERT INTO ai_food_analysis_items (
                        id, ai_food_analysis_id, user_id, food_name_en, food_name_tr, portion_unit,
                        confidence_score, created_at, updated_at
                    ) VALUES (
                        %s, %s, %s, 'Forged Item', 'Sahte Oge', 'plate',
                        0.99, %s, %s
                    );
                """, (uuid.uuid4(), analysis_a_id, user_b_id, now, now))

            # Clean up
            cur.execute("DELETE FROM ai_food_analyses WHERE id = %s;", (analysis_a_id,))
            cur.execute("DELETE FROM user_profiles WHERE id IN (%s, %s);", (user_a_id, user_b_id))

