"""Stage S5: Local Supabase PostgreSQL 17 Migration, Composite FK, Concurrency, and RLS Integration Tests.

Runs exclusively against the local PostgreSQL 17 instance at 127.0.0.1:54322.
Hard-aborts if any connection host is not 127.0.0.1.
"""

from __future__ import annotations

import asyncio
import json
import socket
import uuid
from collections.abc import AsyncGenerator
from datetime import date, datetime, timezone
from decimal import Decimal

import pytest
import pytest_asyncio
from alembic import command
from alembic.autogenerate import compare_metadata
from alembic.config import Config
from alembic.runtime.migration import MigrationContext
from httpx import ASGITransport, AsyncClient
from sqlalchemy import create_engine, select, text
from sqlalchemy.exc import DBAPIError, IntegrityError, OperationalError, ProgrammingError
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import Session

from app.api.deps import get_current_user, get_db_session, get_rls_db_session
from app.main import create_application
from app.models import (
    ALL_CALORI_TABLES,
    PHASE_2_6_ACTIVITY_TABLES,
    Base,
    BodyMeasurement,
    DailyActivityLog,
    FitnessGoal,
    UserActivityProfile,
    UserActivityProfileSport,
    UserProfile,
)
from app.schemas.auth import AuthenticatedUser

LOCAL_PG_HOST = "127.0.0.1"
LOCAL_PG_PORT = 54322
LOCAL_SYNC_URL = f"postgresql+psycopg://postgres:postgres@{LOCAL_PG_HOST}:{LOCAL_PG_PORT}/postgres"
LOCAL_ASYNC_URL = f"postgresql+asyncpg://postgres:postgres@{LOCAL_PG_HOST}:{LOCAL_PG_PORT}/postgres"


def _is_local_pg17_reachable() -> bool:
    try:
        with socket.create_connection((LOCAL_PG_HOST, LOCAL_PG_PORT), timeout=1.5):
            return True
    except OSError:
        return False


pytestmark = pytest.mark.skipif(
    not _is_local_pg17_reachable(),
    reason="Local PostgreSQL 17 instance on 127.0.0.1:54322 is not running.",
)


def _assert_strictly_local_url(url_obj) -> None:
    assert url_obj.host == LOCAL_PG_HOST, f"ABORT: Refusing to run against non-local host {url_obj.host!r}"
    assert url_obj.port == LOCAL_PG_PORT, f"ABORT: Unexpected port {url_obj.port!r}"


def _make_alembic_config() -> Config:
    from pathlib import Path

    os.environ["ALEMBIC_TARGET_ENV"] = "local"
    os.environ["LOCAL_DATABASE_URL"] = LOCAL_SYNC_URL
    backend_dir = Path(__file__).resolve().parents[1]
    cfg = Config(str(backend_dir / "alembic.ini"))
    cfg.set_main_option("script_location", str(backend_dir / "alembic"))
    cfg.set_main_option("sqlalchemy.url", LOCAL_SYNC_URL)
    return cfg


@pytest.fixture(scope="module")
def pg_sync_engine():
    engine = create_engine(LOCAL_SYNC_URL, isolation_level="AUTOCOMMIT")
    _assert_strictly_local_url(engine.url)
    # Grant authenticated role table privileges on existing & future tables so SET LOCAL ROLE authenticated works
    with engine.connect() as conn:
        ver = conn.execute(text("SHOW server_version;")).scalar_one()
        assert ver.startswith("17."), f"Expected PostgreSQL 17.x, got {ver}"
        conn.execute(text("GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;"))
        conn.execute(text("GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated, service_role;"))
        conn.execute(text("GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated, service_role;"))
    try:
        yield engine
    finally:
        engine.dispose()


def _create_auth_user(conn, user_id: uuid.UUID, email: str) -> None:
    conn.execute(
        text(
            "INSERT INTO auth.users (id, email) "
            "VALUES (:uid, :email) "
            "ON CONFLICT (id) DO NOTHING"
        ),
        {"uid": user_id, "email": email},
    )


def _cleanup_auth_users(conn, *user_ids: uuid.UUID) -> None:
    for uid in user_ids:
        conn.execute(text("DELETE FROM auth.users WHERE id = :uid"), {"uid": uid})
        conn.execute(text("DELETE FROM public.user_profiles WHERE id = :uid"), {"uid": uid})


def test_m01_m02_m03_m04_alembic_lifecycle_and_pre0003_data_preservation(
    pg_sync_engine,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """M-01, M-02, M-03, M-04: Upgrade 0002->0003, preserve pre-0003 data, downgrade 0003->0002, re-upgrade 0002->0003, and verify zero autogenerate diff."""
    monkeypatch.setenv("DATABASE_SYNC_URL", LOCAL_SYNC_URL)
    from app.core.config import get_settings

    get_settings.cache_clear()
    cfg = _make_alembic_config()

    seed_uid = uuid.UUID("a0040000-0000-0000-0000-000000000004")
    seed_bm_id = uuid.UUID("a0040000-0000-0000-0000-000000000044")
    seed_fg_id = uuid.UUID("a0040000-0000-0000-0000-000000000444")

    try:
        # Ensure we start at 0002_schema_hardening
        command.downgrade(cfg, "0002_schema_hardening")

        # M-04: Seed pre-0003 user_profiles, body_measurements, fitness_goals at revision 0002
        with pg_sync_engine.connect() as conn:
            _cleanup_auth_users(conn, seed_uid)
            _create_auth_user(conn, seed_uid, "pre0003@calori.app")
            conn.execute(
                text(
                    "INSERT INTO user_profiles (id, email, display_name, birth_year, biological_sex, "
                    "preferred_language, preferred_theme_palette, preferred_theme_mode, onboarding_completed_at) "
                    "VALUES (:id, 'pre0003@calori.app', 'Pre 0003 User', 1991, 'male', 'tr', 'amber_warm', 'light', now())"
                ),
                {"id": seed_uid},
            )
            conn.execute(
                text(
                    "INSERT INTO body_measurements (id, user_id, measured_at, height_cm, weight_kg) "
                    "VALUES (:bm_id, :uid, now(), 180.00, 81.50)"
                ),
                {"bm_id": seed_bm_id, "uid": seed_uid},
            )
            conn.execute(
                text(
                    "INSERT INTO fitness_goals (id, user_id, primary_goal, activity_level, goal_pace, targets_status) "
                    "VALUES (:fg_id, :uid, 'lose_weight', 'moderately_active', 'steady', 'not_set')"
                ),
                {"fg_id": seed_fg_id, "uid": seed_uid},
            )

        # M-01: Upgrade 0002 -> 0003
        command.upgrade(cfg, "0003_activity_profile_and_baseline_identity")

        with pg_sync_engine.connect() as conn:
            conn.execute(text("GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated, service_role;"))
            rev = conn.execute(text("SELECT version_num FROM alembic_version")).scalar_one()
            assert rev == "0003_activity_profile_and_baseline_identity"

            # Verify 21 tables and 80 policies
            tables = set(
                conn.execute(
                    text("SELECT tablename FROM pg_tables WHERE schemaname = 'public' AND tablename != 'alembic_version'")
                ).scalars().all()
            )
            assert tables == (set(ALL_CALORI_TABLES) | set(PHASE_2_6_ACTIVITY_TABLES))

            policy_count = conn.execute(
                text("SELECT count(*) FROM pg_policies WHERE schemaname = 'public'")
            ).scalar_one()
            assert policy_count == 80

            # Verify M-04 pre-0003 row preservation and backfilled defaults
            prof_row = conn.execute(
                text("SELECT initial_measurement_id, display_name FROM user_profiles WHERE id = :uid"),
                {"uid": seed_uid},
            ).one()
            assert prof_row[0] is None
            assert prof_row[1] == "Pre 0003 User"

            bm_origin = conn.execute(
                text("SELECT origin FROM body_measurements WHERE id = :bm_id"),
                {"bm_id": seed_bm_id},
            ).scalar_one()
            assert bm_origin == "manual"

            fg_strategy = conn.execute(
                text("SELECT weight_loss_strategy FROM fitness_goals WHERE id = :fg_id"),
                {"fg_id": seed_fg_id},
            ).scalar_one()
            assert fg_strategy == "standard"

            # Stage S2 check: Verify SQLAlchemy Base.metadata vs PG17 schema has zero unintended table/column diffs
            mc = MigrationContext.configure(conn)
            diffs = compare_metadata(mc, Base.metadata)
            table_or_col_diffs = [
                d for d in diffs
                if d[0] in ("add_table", "remove_table", "add_column", "remove_column", "modify_type", "modify_nullable")
            ]
            assert table_or_col_diffs == [], f"Unexpected metadata diffs against PG17: {table_or_col_diffs}"

        # M-02: Downgrade 0003 -> 0002
        command.downgrade(cfg, "0002_schema_hardening")
        with pg_sync_engine.connect() as conn:
            rev2 = conn.execute(text("SELECT version_num FROM alembic_version")).scalar_one()
            assert rev2 == "0002_schema_hardening"
            tables_after_down = set(
                conn.execute(
                    text("SELECT tablename FROM pg_tables WHERE schemaname = 'public' AND tablename != 'alembic_version'")
                ).scalars().all()
            )
            assert tables_after_down == set(ALL_CALORI_TABLES)
            policy_count_down = conn.execute(
                text("SELECT count(*) FROM pg_policies WHERE schemaname = 'public'")
            ).scalar_one()
            assert policy_count_down == 68

        # M-03: Re-upgrade 0002 -> 0003
        command.upgrade(cfg, "0003_activity_profile_and_baseline_identity")
        with pg_sync_engine.connect() as conn:
            conn.execute(text("GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated, service_role;"))
            rev3 = conn.execute(text("SELECT version_num FROM alembic_version")).scalar_one()
            assert rev3 == "0003_activity_profile_and_baseline_identity"
            _cleanup_auth_users(conn, seed_uid)
    finally:
        get_settings.cache_clear()


def test_m05_migration_lock_timeout_aborts_cleanly_under_contention(
    pg_sync_engine,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """M-05: Verify lock_timeout in 0003 aborts cleanly if user_profiles is locked by another transaction."""
    monkeypatch.setenv("DATABASE_SYNC_URL", LOCAL_SYNC_URL)
    from app.core.config import get_settings

    get_settings.cache_clear()
    cfg = _make_alembic_config()

    # Downgrade to 0002 so we can test upgrading 0002 -> 0003 while holding a lock
    command.downgrade(cfg, "0002_schema_hardening")

    locker_engine = create_engine(LOCAL_SYNC_URL)
    _assert_strictly_local_url(locker_engine.url)
    try:
        with locker_engine.connect() as lock_conn:
            lock_conn.execute(text("BEGIN"))
            lock_conn.execute(text("LOCK TABLE user_profiles IN ACCESS EXCLUSIVE MODE"))

            # Upgrade must fail due to lock_timeout = '5s'
            with pytest.raises(OperationalError):
                command.upgrade(cfg, "0003_activity_profile_and_baseline_identity")

            lock_conn.execute(text("ROLLBACK"))

        # Verify DB is still cleanly at 0002_schema_hardening (transactional DDL rolled back)
        with pg_sync_engine.connect() as conn:
            rev = conn.execute(text("SELECT version_num FROM alembic_version")).scalar_one()
            assert rev == "0002_schema_hardening"

        # Now re-apply 0003 cleanly for subsequent tests
        command.upgrade(cfg, "0003_activity_profile_and_baseline_identity")
        with pg_sync_engine.connect() as conn:
            conn.execute(text("GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated, service_role;"))
    finally:
        locker_engine.dispose()
        get_settings.cache_clear()


def test_f01_f02_f03_f04_f05_composite_foreign_keys_and_account_cascade(pg_sync_engine) -> None:
    """F-01..F-05: Verify composite FKs reject cross-tenant links, ON DELETE NO ACTION blocks baseline deletion, and auth.users deletion cascades cleanly."""
    uid_a = uuid.UUID("f0100000-0000-0000-0000-000000000001")
    uid_b = uuid.UUID("f0100000-0000-0000-0000-000000000002")

    tx_engine = create_engine(LOCAL_SYNC_URL)
    _assert_strictly_local_url(tx_engine.url)

    try:
        with pg_sync_engine.connect() as conn:
            _cleanup_auth_users(conn, uid_a, uid_b)
            _create_auth_user(conn, uid_a, "f_user_a@calori.app")
            _create_auth_user(conn, uid_b, "f_user_b@calori.app")

        with Session(tx_engine) as session:
            now = datetime.now(timezone.utc)
            pa = UserProfile(id=uid_a, email="f_user_a@calori.app", display_name="User A")
            pb = UserProfile(id=uid_b, email="f_user_b@calori.app", display_name="User B")
            session.add_all([pa, pb])
            session.commit()

            bm_a = BodyMeasurement(
                user_id=uid_a,
                measured_at=now,
                origin="onboarding",
                height_cm=Decimal("180.00"),
                weight_kg=Decimal("80.00"),
            )
            bm_b = BodyMeasurement(
                user_id=uid_b,
                measured_at=now,
                origin="onboarding",
                height_cm=Decimal("170.00"),
                weight_kg=Decimal("65.00"),
            )
            session.add_all([bm_a, bm_b])
            session.commit()

            # F-01: Cross-tenant initial_measurement_id (User A pointing to User B's measurement) -> IntegrityError
            pa.initial_measurement_id = bm_b.id
            with pytest.raises(IntegrityError):
                session.commit()
            session.rollback()

            # Valid link: User A points to own baseline bm_a
            pa = session.get(UserProfile, uid_a)
            pa.initial_measurement_id = bm_a.id
            session.commit()

            # F-02: Direct SQL DELETE of referenced baseline bm_a -> blocked by ON DELETE NO ACTION (A1)
            with pytest.raises(IntegrityError):
                session.execute(text("DELETE FROM body_measurements WHERE id = :id"), {"id": bm_a.id})
                session.commit()
            session.rollback()

            # Create activity profile, sport, and daily logs for User A and User B
            ap_a = UserActivityProfile(
                user_id=uid_a,
                lifestyle_activity_level="lightly_active",
                sports_experience_level="intermediate",
                resistance_days_per_week=3,
                resistance_minutes_per_session=60,
            )
            log_a = DailyActivityLog(
                user_id=uid_a,
                log_date=date(2026, 11, 5),
                activity_category="walking",
                activity_label="Morning walk",
                duration_minutes=30,
                source="manual",
            )
            session.add_all([ap_a, log_a])
            session.commit()

            # F-04: Cross-tenant user_activity_profile_sports (ap_a with user_b) -> IntegrityError
            bad_sport = UserActivityProfileSport(
                activity_profile_id=ap_a.id,
                user_id=uid_b,
                sport_code="swimming",
                sessions_per_week=2,
                minutes_per_session=45,
            )
            session.add(bad_sport)
            with pytest.raises(IntegrityError):
                session.commit()
            session.rollback()

            # F-05: Cross-tenant daily_activity_logs.duplicate_of_id -> IntegrityError
            bad_dup_log = DailyActivityLog(
                user_id=uid_b,
                log_date=date(2026, 11, 5),
                activity_category="walking",
                activity_label="Morning walk",
                duration_minutes=30,
                source="apple_health",
                external_sync_id="hk-dup-01",
                dedup_status="duplicate",
                duplicate_of_id=log_a.id,
                dedup_rule="overlap_auto",
                dedup_decided_at=now,
            )
            session.add(bad_dup_log)
            with pytest.raises(IntegrityError):
                session.commit()
            session.rollback()

            # Add valid sport and valid duplicate log for User A before testing F-03 cascade
            good_sport = UserActivityProfileSport(
                activity_profile_id=ap_a.id,
                user_id=uid_a,
                sport_code="swimming",
                sessions_per_week=2,
                minutes_per_session=45,
            )
            dup_log_a = DailyActivityLog(
                user_id=uid_a,
                log_date=date(2026, 11, 5),
                activity_category="walking",
                activity_label="Morning walk (Watch)",
                duration_minutes=30,
                source="apple_health",
                external_sync_id="hk-dup-valid-a",
                dedup_status="duplicate",
                duplicate_of_id=log_a.id,
                dedup_rule="overlap_auto",
                dedup_decided_at=now,
            )
            session.add_all([good_sport, dup_log_a])
            session.commit()

        # F-03: Delete User A from auth.users while initial_measurement_id AND duplicate_of_id are set -> cascades cleanly!
        with pg_sync_engine.connect() as conn:
            conn.execute(text("DELETE FROM auth.users WHERE id = :uid"), {"uid": uid_a})
            assert conn.execute(text("SELECT count(*) FROM user_profiles WHERE id = :uid"), {"uid": uid_a}).scalar_one() == 0
            assert conn.execute(text("SELECT count(*) FROM body_measurements WHERE user_id = :uid"), {"uid": uid_a}).scalar_one() == 0
            assert conn.execute(text("SELECT count(*) FROM user_activity_profiles WHERE user_id = :uid"), {"uid": uid_a}).scalar_one() == 0
            assert conn.execute(text("SELECT count(*) FROM user_activity_profile_sports WHERE user_id = :uid"), {"uid": uid_a}).scalar_one() == 0
            assert conn.execute(text("SELECT count(*) FROM daily_activity_logs WHERE user_id = :uid"), {"uid": uid_a}).scalar_one() == 0
            _cleanup_auth_users(conn, uid_b)
    finally:
        tx_engine.dispose()


def test_f06_daily_activity_logs_self_fk_blocks_primary_deletion_when_referenced(pg_sync_engine) -> None:
    """F-06: Verify fk_daily_activity_logs_duplicate_of_user (ON DELETE NO ACTION) rejects deleting a primary log referenced by a duplicate log, keeping both records valid and unchanged."""
    uid = uuid.UUID("f0600000-0000-0000-0000-000000000006")
    tx_engine = create_engine(LOCAL_SYNC_URL)
    _assert_strictly_local_url(tx_engine.url)

    try:
        with pg_sync_engine.connect() as conn:
            _cleanup_auth_users(conn, uid)
            _create_auth_user(conn, uid, "f06@calori.app")

        with Session(tx_engine) as session:
            now = datetime.now(timezone.utc)
            profile = UserProfile(id=uid, email="f06@calori.app", display_name="F06 User")
            session.add(profile)
            session.commit()

            # 1. Insert a primary activity log
            primary_log = DailyActivityLog(
                user_id=uid,
                log_date=date(2026, 11, 6),
                activity_category="cardio",
                sport_code="running",
                activity_label="Morning Run",
                duration_minutes=45,
                source="manual",
                dedup_status="primary",
            )
            session.add(primary_log)
            session.commit()
            primary_id = primary_log.id

            # 2. Insert a duplicate activity log referencing it
            duplicate_log = DailyActivityLog(
                user_id=uid,
                log_date=date(2026, 11, 6),
                activity_category="cardio",
                sport_code="running",
                activity_label="Apple Watch Run",
                duration_minutes=46,
                source="apple_health",
                external_sync_id="hk-run-f06",
                dedup_status="duplicate",
                duplicate_of_id=primary_id,
                dedup_rule="overlap_auto",
                dedup_decided_at=now,
            )
            session.add(duplicate_log)
            session.commit()
            duplicate_id = duplicate_log.id

            # 3. Attempt to delete the primary -> 4. Verify the deletion is rejected by ON DELETE NO ACTION
            with pytest.raises(IntegrityError):
                session.execute(
                    text("DELETE FROM daily_activity_logs WHERE id = :id"),
                    {"id": primary_id},
                )
                session.commit()
            session.rollback()

            # 5. Verify both records remain valid and unchanged
            p_check = session.get(DailyActivityLog, primary_id)
            d_check = session.get(DailyActivityLog, duplicate_id)
            assert p_check is not None
            assert p_check.dedup_status == "primary"
            assert p_check.duplicate_of_id is None
            assert p_check.duration_minutes == 45
            assert p_check.activity_label == "Morning Run"

            assert d_check is not None
            assert d_check.dedup_status == "duplicate"
            assert d_check.duplicate_of_id == primary_id
            assert d_check.dedup_rule == "overlap_auto"
            assert d_check.duration_minutes == 46
            assert d_check.external_sync_id == "hk-run-f06"
    finally:
        tx_engine.dispose()
        with pg_sync_engine.connect() as conn:
            _cleanup_auth_users(conn, uid)


@pytest.mark.asyncio
async def test_c01_c02_pg17_concurrency_for_update_serialization(pg_sync_engine) -> None:
    """C-01 & C-02: 5 concurrent PUT /api/v1/onboarding calls and concurrent onboarding + manual measurement on PG17."""
    uid_c1 = uuid.UUID("c0100000-0000-0000-0000-000000000001")
    uid_c2 = uuid.UUID("c0200000-0000-0000-0000-000000000002")

    with pg_sync_engine.connect() as conn:
        _cleanup_auth_users(conn, uid_c1, uid_c2)
        _create_auth_user(conn, uid_c1, "c01@calori.app")
        _create_auth_user(conn, uid_c2, "c02@calori.app")

    async_engine = create_async_engine(LOCAL_ASYNC_URL, pool_size=10, max_overflow=10)
    _assert_strictly_local_url(async_engine.url)
    sf = async_sessionmaker(bind=async_engine, class_=AsyncSession, expire_on_commit=False, autoflush=False)

    def _build_pg_app(uid: uuid.UUID, email: str):
        app = create_application()

        async def _override_session() -> AsyncGenerator[AsyncSession, None]:
            async with sf() as session:
                yield session

        app.dependency_overrides[get_db_session] = _override_session
        app.dependency_overrides[get_rls_db_session] = _override_session
        app.dependency_overrides[get_current_user] = lambda: AuthenticatedUser(user_id=str(uid), email=email)
        return app

    base_payload = {
        "display_name": "Concurrent Tester",
        "birth_year": 1993,
        "height_cm": 179.0,
        "biological_sex": "male",
        "energy_estimation_method": "weight_based",
        "current_weight_kg": 78.0,
        "primary_goal": "lose_weight",
        "weight_loss_strategy": "muscle_preservation",
        "preferred_pace": "steady",
        "target_weight_kg": 73.0,
        "activity_level": "moderately_active",
        "activity_profile": {
            "lifestyle_activity_level": "lightly_active",
            "sports_experience_level": "intermediate",
            "resistance_days_per_week": 4,
            "resistance_minutes_per_session": 60,
            "cardio_sessions_per_week": 2,
            "cardio_minutes_per_session": 30,
            "walking_days_per_week": 5,
            "walking_minutes_per_walking_day": 35,
            "other_sports": [
                {"sport_code": "swimming", "sessions_per_week": 2, "minutes_per_session": 45},
            ],
        },
        "confirmed_personalization_notice": True,
        "preferred_language": "tr",
        "preferred_theme_palette": "amber_warm",
        "preferred_theme_mode": "light",
    }

    try:
        # Pre-initialize UserProfile row for C-01 and C-02 so SELECT ... FOR UPDATE locks the existing row
        async with sf() as s_init:
            s_init.add_all(
                [
                    UserProfile(id=uid_c1, email="c01@calori.app"),
                    UserProfile(id=uid_c2, email="c02@calori.app"),
                ]
            )
            await s_init.commit()

        # C-01: Fire 5 concurrent PUT /api/v1/onboarding requests
        app_c1 = _build_pg_app(uid_c1, "c01@calori.app")
        async with AsyncClient(transport=ASGITransport(app=app_c1), base_url="http://test") as client:
            responses = await asyncio.gather(
                *[
                    client.put(
                        "/api/v1/onboarding",
                        json={**base_payload, "current_weight_kg": 78.0 + idx * 0.2},
                    )
                    for idx in range(5)
                ]
            )
        assert all(r.status_code == 200 for r in responses), [r.text for r in responses]

        with pg_sync_engine.connect() as conn:
            assert conn.execute(text("SELECT count(*) FROM body_measurements WHERE user_id = :u"), {"u": uid_c1}).scalar_one() == 1
            assert conn.execute(text("SELECT count(*) FROM user_activity_profiles WHERE user_id = :u"), {"u": uid_c1}).scalar_one() == 1
            assert conn.execute(text("SELECT count(*) FROM user_activity_profile_sports WHERE user_id = :u"), {"u": uid_c1}).scalar_one() == 1
            assert conn.execute(text("SELECT count(*) FROM fitness_goals WHERE user_id = :u"), {"u": uid_c1}).scalar_one() == 1

        # C-02: Concurrent PUT /api/v1/onboarding + POST /api/v1/profile/measurements
        app_c2 = _build_pg_app(uid_c2, "c02@calori.app")
        async with AsyncClient(transport=ASGITransport(app=app_c2), base_url="http://test") as client:
            res_onb, res_meas = await asyncio.gather(
                client.put("/api/v1/onboarding", json=base_payload),
                client.post(
                    "/api/v1/profile/measurements",
                    json={"height_cm": 179.0, "weight_kg": 76.4, "waist_cm": 81.5},
                ),
            )
        assert res_onb.status_code == 200
        assert res_meas.status_code == 201

        with pg_sync_engine.connect() as conn:
            rows = conn.execute(
                text("SELECT origin, weight_kg, waist_cm FROM body_measurements WHERE user_id = :u ORDER BY origin"),
                {"u": uid_c2},
            ).all()
            assert len(rows) == 2
            origins = {r[0]: (float(r[1]), float(r[2]) if r[2] is not None else None) for r in rows}
            assert origins["manual"] == (76.4, 81.5)
            assert origins["onboarding"][0] == 78.0
    finally:
        await async_engine.dispose()
        with pg_sync_engine.connect() as conn:
            _cleanup_auth_users(conn, uid_c1, uid_c2)


def test_r01_to_r15_supabase_rls_and_anon_revocation_matrix(pg_sync_engine) -> None:
    """R-01 through R-15: Verify RLS enabled on 21 tables, 80 policies, anon revocation, cross-user isolation, and A3/A4 daily_activity_logs guards."""
    uid_a = uuid.UUID("d0100000-0000-0000-0000-000000000001")
    uid_b = uuid.UUID("d0100000-0000-0000-0000-000000000002")

    tx_engine = create_engine(LOCAL_SYNC_URL)
    _assert_strictly_local_url(tx_engine.url)

    def _set_jwt_context(conn, uid: uuid.UUID) -> None:
        claims = json.dumps({"sub": str(uid), "role": "authenticated"})
        conn.execute(text("SET LOCAL ROLE authenticated"))
        conn.execute(text("SELECT set_config('request.jwt.claims', :claims, true)"), {"claims": claims})
        conn.execute(text("SELECT set_config('request.jwt.claim.sub', :sub, true)"), {"sub": str(uid)})
        conn.execute(text("SELECT set_config('request.jwt.claim.role', 'authenticated', true)"))

    try:
        with pg_sync_engine.connect() as conn:
            # R-01: relrowsecurity = true on all 21 domain tables
            rls_tables = set(
                conn.execute(
                    text(
                        "SELECT relname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace "
                        "WHERE n.nspname = 'public' AND c.relkind = 'r' AND c.relrowsecurity = true"
                    )
                ).scalars().all()
            )
            assert rls_tables == (set(ALL_CALORI_TABLES) | set(PHASE_2_6_ACTIVITY_TABLES))

            # R-02 & R-15: 80 total policies (68 on original 18 tables + 12 on 3 new tables)
            total_policies = conn.execute(
                text("SELECT count(*) FROM pg_policies WHERE schemaname = 'public'")
            ).scalar_one()
            assert total_policies == 80

            new_policies = conn.execute(
                text(
                    "SELECT tablename, policyname, roles FROM pg_policies "
                    "WHERE schemaname = 'public' AND tablename IN "
                    "('user_activity_profiles', 'user_activity_profile_sports', 'daily_activity_logs')"
                )
            ).all()
            assert len(new_policies) == 12

            # R-03: All 12 new policies target {authenticated} only
            for tbl, pol, roles in new_policies:
                assert list(roles) == ["authenticated"], f"Policy {pol} on {tbl} has unexpected roles {roles}"

            # R-04: has_table_privilege('anon', t, p) is False for all 3 new tables
            for tbl in PHASE_2_6_ACTIVITY_TABLES:
                for priv in ("SELECT", "INSERT", "UPDATE", "DELETE"):
                    has_priv = conn.execute(
                        text("SELECT has_table_privilege('anon', :t, :p)"),
                        {"t": tbl, "p": priv},
                    ).scalar_one()
                    assert has_priv is False, f"anon still has {priv} on {tbl}"

            # Seed User A and User B profiles and data as superuser
            _cleanup_auth_users(conn, uid_a, uid_b)
            _create_auth_user(conn, uid_a, "rls_a@calori.app")
            _create_auth_user(conn, uid_b, "rls_b@calori.app")

            conn.execute(
                text("INSERT INTO user_profiles (id, email, display_name) VALUES (:a, 'rls_a@calori.app', 'A'), (:b, 'rls_b@calori.app', 'B')"),
                {"a": uid_a, "b": uid_b},
            )

        # R-05: SET LOCAL ROLE anon SELECT on new tables -> permission denied
        for tbl in PHASE_2_6_ACTIVITY_TABLES:
            with tx_engine.connect() as conn:
                conn.execute(text("BEGIN"))
                conn.execute(text("SET LOCAL ROLE anon"))
                with pytest.raises(ProgrammingError):
                    conn.execute(text(f"SELECT * FROM {tbl}")).all()
                conn.execute(text("ROLLBACK"))

        # Seed User B rows and User A wearable/workout rows as superuser
        ap_b_id = uuid.uuid4()
        sport_b_id = uuid.uuid4()
        log_b_id = uuid.uuid4()
        log_a_wearable_id = uuid.uuid4()
        log_a_workout_id = uuid.uuid4()
        log_a_manual_id = uuid.uuid4()

        with pg_sync_engine.connect() as conn:
            conn.execute(
                text(
                    "INSERT INTO user_activity_profiles (id, user_id, lifestyle_activity_level, sports_experience_level) "
                    "VALUES (:id, :u, 'mostly_sitting', 'beginner')"
                ),
                {"id": ap_b_id, "u": uid_b},
            )
            conn.execute(
                text(
                    "INSERT INTO user_activity_profile_sports (id, activity_profile_id, user_id, sport_code, sessions_per_week, minutes_per_session) "
                    "VALUES (:id, :ap, :u, 'tennis', 2, 60)"
                ),
                {"id": sport_b_id, "ap": ap_b_id, "u": uid_b},
            )
            conn.execute(
                text(
                    "INSERT INTO daily_activity_logs (id, user_id, log_date, activity_category, activity_label, duration_minutes, source) "
                    "VALUES (:id, :u, '2026-11-05', 'walking', 'Walk B', 30, 'manual')"
                ),
                {"id": log_b_id, "u": uid_b},
            )
            # Seed User A wearable, workout, and manual logs
            ws_a_id = uuid.uuid4()
            conn.execute(
                text(
                    "INSERT INTO workout_sessions (id, user_id, title, status, started_at, completed_at, active_duration_seconds) "
                    "VALUES (:id, :u, 'Push Day', 'completed', now(), now(), 3300)"
                ),
                {"id": ws_a_id, "u": uid_a},
            )
            conn.execute(
                text(
                    "INSERT INTO daily_activity_logs (id, user_id, log_date, activity_category, activity_label, duration_minutes, source, external_sync_id) "
                    "VALUES (:id, :u, '2026-11-05', 'cardio', 'Apple Watch Run', 40, 'apple_health', 'hk-001')"
                ),
                {"id": log_a_wearable_id, "u": uid_a},
            )
            conn.execute(
                text(
                    "INSERT INTO daily_activity_logs (id, user_id, log_date, activity_category, activity_label, duration_minutes, source, workout_session_id) "
                    "VALUES (:id, :u, '2026-11-05', 'resistance', 'Push Day', 55, 'calori_workout', :ws_id)"
                ),
                {"id": log_a_workout_id, "u": uid_a, "ws_id": ws_a_id},
            )
            conn.execute(
                text(
                    "INSERT INTO daily_activity_logs (id, user_id, log_date, activity_category, activity_label, duration_minutes, source) "
                    "VALUES (:id, :u, '2026-11-05', 'walking', 'Evening Walk', 25, 'manual')"
                ),
                {"id": log_a_manual_id, "u": uid_a},
            )

        # R-06, R-08, R-09: User A cannot SELECT, UPDATE, or DELETE User B rows
        with tx_engine.connect() as conn:
            conn.execute(text("BEGIN"))
            _set_jwt_context(conn, uid_a)

            assert conn.execute(text("SELECT count(*) FROM user_activity_profiles WHERE user_id = :b"), {"b": uid_b}).scalar_one() == 0
            assert conn.execute(text("SELECT count(*) FROM user_activity_profile_sports WHERE user_id = :b"), {"b": uid_b}).scalar_one() == 0
            assert conn.execute(text("SELECT count(*) FROM daily_activity_logs WHERE user_id = :b"), {"b": uid_b}).scalar_one() == 0

            # R-08: UPDATE User B rows -> 0 rows affected
            assert conn.execute(text("UPDATE user_activity_profiles SET sports_experience_level = 'advanced' WHERE id = :id"), {"id": ap_b_id}).rowcount == 0
            assert conn.execute(text("UPDATE daily_activity_logs SET duration_minutes = 99 WHERE id = :id"), {"id": log_b_id}).rowcount == 0

            # R-09: DELETE User B rows -> 0 rows affected
            assert conn.execute(text("DELETE FROM user_activity_profiles WHERE id = :id"), {"id": ap_b_id}).rowcount == 0
            assert conn.execute(text("DELETE FROM daily_activity_logs WHERE id = :id"), {"id": log_b_id}).rowcount == 0
            conn.execute(text("ROLLBACK"))

        # R-07: User A INSERT with user_id = user_b -> rejected by RLS WITH CHECK
        with tx_engine.connect() as conn:
            conn.execute(text("BEGIN"))
            _set_jwt_context(conn, uid_a)
            with pytest.raises(DBAPIError):
                conn.execute(
                    text(
                        "INSERT INTO daily_activity_logs (id, user_id, log_date, activity_category, activity_label, duration_minutes, source) "
                        "VALUES (:id, :u, '2026-11-05', 'walking', 'Walk', 20, 'manual')"
                    ),
                    {"id": uuid.uuid4(), "u": uid_b},
                )
            conn.execute(text("ROLLBACK"))

        # R-10 (A3): User A INSERT into daily_activity_logs with source='apple_health' -> rejected by RLS WITH CHECK
        with tx_engine.connect() as conn:
            conn.execute(text("BEGIN"))
            _set_jwt_context(conn, uid_a)
            with pytest.raises(DBAPIError):
                conn.execute(
                    text(
                        "INSERT INTO daily_activity_logs (id, user_id, log_date, activity_category, activity_label, duration_minutes, source, external_sync_id) "
                        "VALUES (:id, :u, '2026-11-05', 'walking', 'Walk', 20, 'apple_health', 'hk-spoof')"
                    ),
                    {"id": uuid.uuid4(), "u": uid_a},
                )
            conn.execute(text("ROLLBACK"))

        # R-11 & R-12 (A3): User A cannot UPDATE or DELETE own wearable ('apple_health') or 'calori_workout' logs
        with tx_engine.connect() as conn:
            conn.execute(text("BEGIN"))
            _set_jwt_context(conn, uid_a)
            assert conn.execute(
                text("UPDATE daily_activity_logs SET duration_minutes = 90 WHERE id = :id"),
                {"id": log_a_wearable_id},
            ).rowcount == 0
            assert conn.execute(
                text("DELETE FROM daily_activity_logs WHERE id = :id"),
                {"id": log_a_wearable_id},
            ).rowcount == 0
            assert conn.execute(
                text("DELETE FROM daily_activity_logs WHERE id = :id"),
                {"id": log_a_workout_id},
            ).rowcount == 0

            # R-13 (A3): User A CAN delete own source='manual' row -> 1 row deleted
            assert conn.execute(
                text("DELETE FROM daily_activity_logs WHERE id = :id"),
                {"id": log_a_manual_id},
            ).rowcount == 1
            conn.execute(text("COMMIT"))

        # R-14 (A4): User A cannot manipulate dedup_status, duplicate_of_id, or dedup_rule on INSERT
        with tx_engine.connect() as conn:
            conn.execute(text("BEGIN"))
            _set_jwt_context(conn, uid_a)
            with pytest.raises(DBAPIError):
                conn.execute(
                    text(
                        "INSERT INTO daily_activity_logs (id, user_id, log_date, activity_category, activity_label, duration_minutes, source, dedup_status, dedup_rule) "
                        "VALUES (:id, :u, '2026-11-05', 'walking', 'Walk', 20, 'manual', 'needs_review', 'overlap_auto')"
                    ),
                    {"id": uuid.uuid4(), "u": uid_a},
                )
            conn.execute(text("ROLLBACK"))
    finally:
        tx_engine.dispose()
        with pg_sync_engine.connect() as conn:
            _cleanup_auth_users(conn, uid_a, uid_b)
