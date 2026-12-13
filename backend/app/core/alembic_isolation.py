"""CALORI Alembic Security Gate & Environment Isolation.

Guarantees strict separation between local development/testing and production Supabase migrations:
- Enforces explicit ALEMBIC_TARGET_ENV ('local', 'test', or 'production').
- In 'local' / 'test' mode: strictly limits target databases to loopback hosts or SQLite.
- In 'production' mode: requires explicit SUPABASE_PROJECT_REF matching 'doegvbywipueeyjromer'.
- Fails closed on any ambiguity, missing target, or remote connection attempt in local mode.
"""

from __future__ import annotations

import os
import sys
from typing import TYPE_CHECKING

from sqlalchemy.engine.url import make_url

if TYPE_CHECKING:
    from alembic.config import Config

EXPECTED_PRODUCTION_PROJECT_REF = "doegvbywipueeyjromer"
VALID_LOCAL_HOSTS = frozenset({"localhost", "127.0.0.1", "::1"})


def resolve_migration_target(cfg: Config) -> tuple[str, str]:
    """Resolve and strictly validate database connection URL based on ALEMBIC_TARGET_ENV.

    Returns:
        (validated_url, target_env)

    Raises:
        RuntimeError: If target environment is missing, unrecognized, points to a remote
                      host in local mode, or fails production project-ref verification.
    """
    raw_target_env = os.environ.get("ALEMBIC_TARGET_ENV")
    if raw_target_env is None or not raw_target_env.strip():
        raise RuntimeError(
            "\n"
            "======================================================================\n"
            "CRITICAL SECURITY GATE ABORT: ALEMBIC_TARGET_ENV IS NOT SET!\n"
            "======================================================================\n"
            "Alembic commands must explicitly specify the target environment to\n"
            "prevent unintended schema modifications against production databases:\n\n"
            "  For local PostgreSQL / SQLite:\n"
            "    $env:ALEMBIC_TARGET_ENV=\"local\"; alembic upgrade head\n\n"
            "  For production Supabase:\n"
            "    $env:ALEMBIC_TARGET_ENV=\"production\";\n"
            "    $env:SUPABASE_PROJECT_REF=\"doegvbywipueeyjromer\"; alembic upgrade head\n\n"
            "Automatic fallback to .env DATABASE_SYNC_URL is disabled. (fail-closed)\n"
            "======================================================================"
        )

    target_env = raw_target_env.strip().lower()

    if target_env in ("local", "test"):
        candidate_url = (
            os.environ.get("LOCAL_DATABASE_URL")
            or cfg.get_main_option("sqlalchemy.url")
        )

        if not candidate_url or not candidate_url.strip():
            raise RuntimeError(
                "CRITICAL SECURITY GATE ABORT: ALEMBIC_TARGET_ENV=local but no local database "
                "URL configured. Set LOCAL_DATABASE_URL or specify sqlalchemy.url in alembic.ini."
            )

        url_obj = make_url(candidate_url)

        # SQLite file or in-memory is inherently local
        if url_obj.drivername.startswith("sqlite"):
            log_security_gate(target_env, url_obj)
            return candidate_url, target_env

        # Host validation for networked databases (PostgreSQL, etc.)
        host = (url_obj.host or "").strip().lower()
        if host not in VALID_LOCAL_HOSTS:
            raise RuntimeError(
                f"\n"
                f"======================================================================\n"
                f"CRITICAL SECURITY GATE ABORT: NON-LOCAL HOST IN LOCAL MODE!\n"
                f"======================================================================\n"
                f"ALEMBIC_TARGET_ENV={target_env} but target database host is {url_obj.host!r}.\n"
                f"Local mode strictly requires host to be one of: {sorted(VALID_LOCAL_HOSTS)}.\n"
                f"Refusing to execute migration against remote target.\n"
                f"======================================================================"
            )

        # Remote / Cloud provider heuristic guard
        raw_lower = candidate_url.lower()
        if "supabase" in raw_lower or "aws" in raw_lower or "pooler" in raw_lower:
            raise RuntimeError(
                "\n"
                "======================================================================\n"
                "CRITICAL SECURITY GATE ABORT: REMOTE SUPABASE URL IN LOCAL MODE!\n"
                "======================================================================\n"
                "The target database connection string appears to reference Supabase / AWS.\n"
                "Local mode cannot target remote managed cloud databases.\n"
                "======================================================================"
            )

        log_security_gate(target_env, url_obj)
        return candidate_url, target_env

    elif target_env == "production":
        provided_ref = os.environ.get("SUPABASE_PROJECT_REF", "").strip()
        if not provided_ref:
            raise RuntimeError(
                "\n"
                "======================================================================\n"
                "CRITICAL SECURITY GATE ABORT: SUPABASE_PROJECT_REF REQUIRED!\n"
                "======================================================================\n"
                "ALEMBIC_TARGET_ENV=production requires SUPABASE_PROJECT_REF to be explicitly\n"
                f"set to {EXPECTED_PRODUCTION_PROJECT_REF!r} as a safety interlock.\n"
                "======================================================================"
            )

        if provided_ref != EXPECTED_PRODUCTION_PROJECT_REF:
            raise RuntimeError(
                "\n"
                "======================================================================\n"
                "CRITICAL SECURITY GATE ABORT: MISMATCHED SUPABASE_PROJECT_REF!\n"
                "======================================================================\n"
                f"Provided project ref: {provided_ref!r}\n"
                f"Expected project ref: {EXPECTED_PRODUCTION_PROJECT_REF!r}\n"
                "Refusing to execute migration against mismatched target.\n"
                "======================================================================"
            )

        from app.core.config import get_settings

        settings = get_settings()
        prod_url = os.environ.get("PRODUCTION_DATABASE_URL") or settings.DATABASE_SYNC_URL
        if not prod_url or not prod_url.strip():
            raise RuntimeError(
                "CRITICAL SECURITY GATE ABORT: No production database URL configured in settings or PRODUCTION_DATABASE_URL."
            )

        url_obj = make_url(prod_url)
        log_security_gate(target_env, url_obj)
        return prod_url, target_env

    else:
        raise RuntimeError(
            f"CRITICAL SECURITY GATE ABORT: Unknown ALEMBIC_TARGET_ENV={raw_target_env!r}. "
            "Must be 'local' or 'production'."
        )


def log_security_gate(target_env: str, url_obj) -> None:
    """Print an unmistakable security banner before migration execution."""
    host_display = url_obj.host or "local/sqlite"
    port_display = str(url_obj.port) if url_obj.port else "default"
    db_display = url_obj.database or "none"
    print(
        f"\n======================================================================\n"
        f"[CALORI ALEMBIC SECURITY GATE]\n"
        f"  Target Environment : {target_env.upper()}\n"
        f"  Database Host      : {host_display}\n"
        f"  Database Port      : {port_display}\n"
        f"  Database Name      : {db_display}\n"
        f"  Driver / Dialect   : {url_obj.drivername}\n"
        f"======================================================================\n",
        file=sys.stderr,
    )
