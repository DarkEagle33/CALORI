"""Comprehensive security tests for CALORI Alembic Environment Isolation & Safety Gate."""

from __future__ import annotations

from pathlib import Path
import pytest
from alembic.config import Config

from app.core.alembic_isolation import (
    EXPECTED_PRODUCTION_PROJECT_REF,
    resolve_migration_target,
)


@pytest.fixture()
def alembic_config() -> Config:
    backend_dir = Path(__file__).resolve().parents[1]
    cfg = Config(str(backend_dir / "alembic.ini"))
    cfg.set_main_option("script_location", str(backend_dir / "alembic"))
    return cfg


def test_gate_aborts_when_target_env_is_unset(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 1: If ALEMBIC_TARGET_ENV is not specified, Alembic must fail closed."""
    monkeypatch.delenv("ALEMBIC_TARGET_ENV", raising=False)

    with pytest.raises(RuntimeError, match="CRITICAL SECURITY GATE ABORT: ALEMBIC_TARGET_ENV IS NOT SET"):
        resolve_migration_target(alembic_config)


def test_gate_aborts_when_target_env_is_unknown(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 2: Unrecognized environment must fail closed."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "staging")

    with pytest.raises(RuntimeError, match="Unknown ALEMBIC_TARGET_ENV='staging'"):
        resolve_migration_target(alembic_config)


def test_gate_aborts_when_local_mode_targets_supabase_or_remote_host(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 3: Local mode must strictly abort if URL points to remote Supabase pooler."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "local")
    monkeypatch.setenv(
        "LOCAL_DATABASE_URL",
        "postgresql+psycopg://postgres.doegvbywipueeyjromer:secret@aws-1-eu-west-3.pooler.supabase.com:5432/postgres",
    )

    with pytest.raises(RuntimeError, match="NON-LOCAL HOST IN LOCAL MODE|REMOTE SUPABASE URL IN LOCAL MODE"):
        resolve_migration_target(alembic_config)


def test_gate_aborts_when_local_mode_targets_arbitrary_remote_ip(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 4: Local mode must strictly abort for any non-loopback host."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "local")
    monkeypatch.setenv(
        "LOCAL_DATABASE_URL",
        "postgresql+psycopg://user:pass@192.168.1.100:5432/calori_remote",
    )

    with pytest.raises(RuntimeError, match="NON-LOCAL HOST IN LOCAL MODE"):
        resolve_migration_target(alembic_config)


def test_gate_allows_valid_local_hosts_and_sqlite(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 5: Local mode permits localhost, 127.0.0.1, ::1, and SQLite."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "local")

    # 1. SQLite
    monkeypatch.setenv("LOCAL_DATABASE_URL", "sqlite:///test.db")
    url_sqlite, env_sqlite = resolve_migration_target(alembic_config)
    assert url_sqlite == "sqlite:///test.db"
    assert env_sqlite == "local"

    # 2. 127.0.0.1
    monkeypatch.setenv("LOCAL_DATABASE_URL", "postgresql+psycopg://postgres:postgres@127.0.0.1:54322/postgres")
    url_ip, env_ip = resolve_migration_target(alembic_config)
    assert "127.0.0.1" in url_ip
    assert env_ip == "local"

    # 3. localhost
    monkeypatch.setenv("LOCAL_DATABASE_URL", "postgresql+psycopg://postgres:placeholder@localhost:5432/calori_dev")
    url_lh, env_lh = resolve_migration_target(alembic_config)
    assert "localhost" in url_lh
    assert env_lh == "local"


def test_gate_production_requires_explicit_project_ref(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 6: Production mode requires explicit SUPABASE_PROJECT_REF."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "production")
    monkeypatch.delenv("SUPABASE_PROJECT_REF", raising=False)

    with pytest.raises(RuntimeError, match="SUPABASE_PROJECT_REF REQUIRED"):
        resolve_migration_target(alembic_config)


def test_gate_production_aborts_on_mismatched_project_ref(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 7: Production mode aborts if project ref is incorrect."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "production")
    monkeypatch.setenv("SUPABASE_PROJECT_REF", "wrong_project_ref_123")

    with pytest.raises(RuntimeError, match="MISMATCHED SUPABASE_PROJECT_REF"):
        resolve_migration_target(alembic_config)


def test_gate_production_resolves_when_ref_matches(alembic_config: Config, monkeypatch: pytest.MonkeyPatch) -> None:
    """Security Gate 8: Production resolves cleanly when project ref exactly matches."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "production")
    monkeypatch.setenv("SUPABASE_PROJECT_REF", EXPECTED_PRODUCTION_PROJECT_REF)
    monkeypatch.setenv(
        "PRODUCTION_DATABASE_URL",
        f"postgresql+psycopg://postgres.{EXPECTED_PRODUCTION_PROJECT_REF}:secret@aws-1-eu-west-3.pooler.supabase.com:5432/postgres",
    )

    url_prod, env_prod = resolve_migration_target(alembic_config)
    assert EXPECTED_PRODUCTION_PROJECT_REF in url_prod
    assert env_prod == "production"


def test_gate_banner_emits_target_information(alembic_config: Config, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture) -> None:
    """Security Gate 9: Migration banner displays target environment, host, port, dialect."""
    monkeypatch.setenv("ALEMBIC_TARGET_ENV", "local")
    monkeypatch.setenv("LOCAL_DATABASE_URL", "postgresql+psycopg://postgres:secret@127.0.0.1:54322/postgres")

    resolve_migration_target(alembic_config)
    captured = capsys.readouterr()
    assert "[CALORI ALEMBIC SECURITY GATE]" in captured.err
    assert "LOCAL" in captured.err
    assert "127.0.0.1" in captured.err
    assert "54322" in captured.err
