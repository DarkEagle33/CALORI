"""Backend-only Supabase Auth Admin abstraction for account identity deletion.

SECURITY INVARIANTS:
- Uses SUPABASE_SERVICE_ROLE_KEY strictly on the backend server.
- Never exposes service-role credentials to Flutter or logs.
- Never silently claims auth deletion succeeded if credentials are absent or the API fails.
"""

from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass
from typing import Literal

import httpx

from app.core.config import Settings, get_settings

logger = logging.getLogger("calori.supabase_admin")

AuthDeletionStatus = Literal["deleted", "skipped_not_configured", "failed"]


@dataclass(frozen=True)
class AuthIdentityDeletionResult:
    """Explicit outcome of attempting to delete a Supabase Auth user identity."""

    deleted: bool
    status: AuthDeletionStatus
    detail: str


class SupabaseAdminAuthClient:
    """Server-side client for Supabase Auth Admin API (`/auth/v1/admin/users/{id}`)."""

    def __init__(
        self,
        *,
        supabase_url: str = "",
        service_role_key: str = "",
        timeout_seconds: float = 10.0,
        http_client: httpx.AsyncClient | None = None,
    ) -> None:
        self._supabase_url = supabase_url.strip().rstrip("/")
        self._service_role_key = service_role_key.strip()
        self._timeout_seconds = timeout_seconds
        self._injected_client = http_client

    @property
    def is_configured(self) -> bool:
        return bool(self._supabase_url and self._service_role_key)

    def __repr__(self) -> str:
        return (
            f"SupabaseAdminAuthClient(url={self._supabase_url!r}, "
            f"configured={self.is_configured})"
        )

    async def delete_auth_user(self, user_id: uuid.UUID) -> AuthIdentityDeletionResult:
        """Delete a user from Supabase Auth (`auth.users`) and revoke active refresh tokens."""
        if not self.is_configured:
            return AuthIdentityDeletionResult(
                deleted=False,
                status="skipped_not_configured",
                detail=(
                    "Supabase Admin credentials (SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY) "
                    "are not configured on this backend instance. Application database records "
                    "were deleted; Auth identity deletion requires production service-role configuration."
                ),
            )

        endpoint = f"{self._supabase_url}/auth/v1/admin/users/{user_id}"
        headers = {
            "Authorization": f"Bearer {self._service_role_key}",
            "apikey": self._service_role_key,
        }

        try:
            if self._injected_client is not None:
                resp = await self._injected_client.delete(endpoint, headers=headers)
            else:
                async with httpx.AsyncClient(timeout=self._timeout_seconds) as client:
                    resp = await client.delete(endpoint, headers=headers)

            if resp.status_code in (200, 204):
                return AuthIdentityDeletionResult(
                    deleted=True,
                    status="deleted",
                    detail="Supabase Auth identity deleted and active sessions invalidated.",
                )
            if resp.status_code == 404:
                return AuthIdentityDeletionResult(
                    deleted=True,
                    status="deleted",
                    detail="Supabase Auth identity already absent (HTTP 404).",
                )

            logger.warning(
                "supabase_admin_delete_failed user_id=%s status=%s",
                user_id,
                resp.status_code,
            )
            return AuthIdentityDeletionResult(
                deleted=False,
                status="failed",
                detail=f"Supabase Auth Admin API returned HTTP {resp.status_code}.",
            )
        except httpx.HTTPError as exc:
            logger.warning(
                "supabase_admin_delete_error user_id=%s error_type=%s",
                user_id,
                type(exc).__name__,
            )
            return AuthIdentityDeletionResult(
                deleted=False,
                status="failed",
                detail="Network error while contacting Supabase Auth Admin API.",
            )


def get_supabase_admin_client(settings: Settings | None = None) -> SupabaseAdminAuthClient:
    """Factory returning a backend-only SupabaseAdminAuthClient from Settings."""
    cfg = settings or get_settings()
    return SupabaseAdminAuthClient(
        supabase_url=cfg.SUPABASE_URL,
        service_role_key=cfg.SUPABASE_SERVICE_ROLE_KEY,
    )
