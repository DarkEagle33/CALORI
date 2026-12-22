"""Supabase Auth JWT validation architecture with async JWKS and algorithm allowlisting."""

import asyncio
from collections import OrderedDict
from collections.abc import Awaitable, Callable
from dataclasses import dataclass
import time
from typing import Any

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
import httpx
import jwt
from jwt import (
    DecodeError,
    ExpiredSignatureError,
    ImmatureSignatureError,
    InvalidAlgorithmError,
    InvalidAudienceError,
    InvalidIssuerError,
    InvalidKeyError,
    InvalidSignatureError,
    InvalidTokenError,
    MissingRequiredClaimError,
    PyJWK,
    PyJWKSet,
    PyJWKSetError,
)

from app.core.config import Settings, get_settings
from app.schemas.auth import AuthenticatedUser

SUPPORTED_ASYMMETRIC_ALGORITHMS: frozenset[str] = frozenset({"ES256", "RS256"})
LEGACY_SYMMETRIC_ALGORITHM: str = "HS256"
REQUIRED_JWT_CLAIMS: tuple[str, ...] = ("exp", "iat", "sub", "aud", "iss")
_WWW_AUTHENTICATE_HEADERS: dict[str, str] = {"WWW-Authenticate": "Bearer"}

bearer_scheme = HTTPBearer(auto_error=False)

JWKSFetcher = Callable[[str, float], Awaitable[dict[str, Any]]]


@dataclass(frozen=True, slots=True)
class _CachedJWKEntry:
    """Single JWKS key cached with a monotonic expiration timestamp."""

    jwk: PyJWK
    expires_at: float


_shared_jwks_client: httpx.AsyncClient | None = None


def _get_jwks_http_client() -> httpx.AsyncClient:
    """Return a lazily initialized shared HTTP client for JWKS fetches."""
    global _shared_jwks_client
    if _shared_jwks_client is None or _shared_jwks_client.is_closed:
        _shared_jwks_client = httpx.AsyncClient(follow_redirects=False)
    return _shared_jwks_client


async def close_jwks_http_client() -> None:
    """Close the shared JWKS HTTP client cleanly on application shutdown."""
    global _shared_jwks_client
    if _shared_jwks_client is not None and not _shared_jwks_client.is_closed:
        await _shared_jwks_client.aclose()
    _shared_jwks_client = None


async def _default_jwks_fetcher(jwks_url: str, timeout: float) -> dict[str, Any]:
    """Fetch a JWKS document asynchronously reusing pooled TLS connections."""
    client = _get_jwks_http_client()
    response = await client.get(
        jwks_url,
        headers={"Accept": "application/json"},
        timeout=timeout,
    )
    response.raise_for_status()
    data = response.json()
    if not isinstance(data, dict) or not isinstance(data.get("keys"), list):
        raise ValueError("Invalid JWKS document structure.")
    return data


class BoundedJWKSCache:
    """Asynchronous, LRU-bounded JWKS key cache with TTL expiration."""

    def __init__(
        self,
        max_keys: int = 16,
        ttl_seconds: int = 300,
        fetcher: JWKSFetcher | None = None,
    ) -> None:
        if max_keys < 1:
            raise ValueError("max_keys must be at least 1.")
        if ttl_seconds < 1:
            raise ValueError("ttl_seconds must be at least 1.")
        self._max_keys = max_keys
        self._ttl_seconds = ttl_seconds
        self._fetcher: JWKSFetcher = fetcher or _default_jwks_fetcher
        self._entries: OrderedDict[tuple[str, str], _CachedJWKEntry] = OrderedDict()
        self._lock = asyncio.Lock()

    @property
    def size(self) -> int:
        """Return the current number of cached keys."""
        return len(self._entries)

    def clear(self) -> None:
        """Clear all cached JWKS entries."""
        self._entries.clear()

    def _evict_expired(self, now: float) -> None:
        expired_keys = [
            cache_key
            for cache_key, entry in self._entries.items()
            if entry.expires_at <= now
        ]
        for cache_key in expired_keys:
            self._entries.pop(cache_key, None)

    def _enforce_bound(self, max_keys: int) -> None:
        while len(self._entries) > max_keys:
            self._entries.popitem(last=False)

    def _lookup_unlocked(self, jwks_url: str, kid: str, now: float) -> PyJWK | None:
        cache_key = (jwks_url, kid)
        entry = self._entries.get(cache_key)
        if entry is None:
            return None
        if entry.expires_at <= now:
            self._entries.pop(cache_key, None)
            return None
        self._entries.move_to_end(cache_key)
        return entry.jwk

    async def get_signing_key(
        self,
        jwks_url: str,
        kid: str,
        *,
        timeout: float = 5.0,
        max_keys: int | None = None,
        ttl_seconds: int | None = None,
    ) -> PyJWK:
        """Return a cached `PyJWK` for `(jwks_url, kid)` or refresh asynchronously on miss."""
        effective_max_keys = max(1, max_keys if max_keys is not None else self._max_keys)
        effective_ttl = max(
            1, ttl_seconds if ttl_seconds is not None else self._ttl_seconds
        )

        now = time.monotonic()
        cached = self._lookup_unlocked(jwks_url, kid, now)
        if cached is not None:
            return cached

        async with self._lock:
            now = time.monotonic()
            cached = self._lookup_unlocked(jwks_url, kid, now)
            if cached is not None:
                return cached

            try:
                jwks_payload = await self._fetcher(jwks_url, timeout)
                if not isinstance(jwks_payload, dict) or not isinstance(
                    jwks_payload.get("keys"), list
                ):
                    raise ValueError("JWKS payload is missing a valid 'keys' list.")
                jwk_set = PyJWKSet.from_dict(jwks_payload)
            except (
                httpx.HTTPError,
                OSError,
                ValueError,
                PyJWKSetError,
                InvalidTokenError,
                InvalidKeyError,
            ) as exc:
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail="Unable to retrieve JWKS signing keys for token verification.",
                ) from exc

            now = time.monotonic()
            self._evict_expired(now)
            expires_at = now + effective_ttl

            for jwk_key in jwk_set.keys[:effective_max_keys]:
                key_id = jwk_key.key_id
                if isinstance(key_id, str) and key_id.strip():
                    cache_key = (jwks_url, key_id.strip())
                    self._entries[cache_key] = _CachedJWKEntry(
                        jwk=jwk_key,
                        expires_at=expires_at,
                    )
                    self._entries.move_to_end(cache_key)

            self._enforce_bound(effective_max_keys)

            resolved = self._lookup_unlocked(jwks_url, kid, now)
            if resolved is None:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Signing key for token key ID (kid) was not found.",
                    headers=_WWW_AUTHENTICATE_HEADERS,
                )
            return resolved


default_jwks_cache = BoundedJWKSCache()


def resolve_allowed_algorithms(settings: Settings) -> list[str]:
    """Build the explicit JWT signing algorithm allowlist from settings.

    - Only `ES256` and `RS256` are accepted as asymmetric algorithms.
    - `HS256` is included ONLY when `SUPABASE_JWT_ALLOW_LEGACY_HS256=True`
      and `SUPABASE_JWT_SECRET` is explicitly configured.
    - `none` or any unrecognised algorithm is never permitted.
    """
    allowed: list[str] = []
    for raw_alg in settings.SUPABASE_JWT_ALGORITHMS:
        alg = raw_alg.strip().upper()
        if alg in SUPPORTED_ASYMMETRIC_ALGORITHMS and alg not in allowed:
            allowed.append(alg)

    if (
        settings.SUPABASE_JWT_ALLOW_LEGACY_HS256
        and bool(settings.SUPABASE_JWT_SECRET.strip())
        and LEGACY_SYMMETRIC_ALGORITHM not in allowed
    ):
        allowed.append(LEGACY_SYMMETRIC_ALGORITHM)

    return allowed


def _validate_jwk_matches_algorithm(jwk_key: PyJWK, token_alg: str) -> None:
    """Verify the JWK key type and declared algorithm match the allowlisted token algorithm."""
    if jwk_key.algorithm_name and jwk_key.algorithm_name.upper() != token_alg:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token algorithm does not match signing key algorithm.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )

    expected_kty = "EC" if token_alg == "ES256" else "RSA"
    if jwk_key.key_type != expected_kty:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token algorithm is incompatible with signing key type.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )


async def verify_supabase_jwt(
    token: str,
    settings: Settings,
    jwks_cache: BoundedJWKSCache | None = None,
) -> AuthenticatedUser:
    """Validate and decode a Supabase Auth access token asynchronously.

    Security controls enforced:
    1. Rejects unconfigured issuer/audience or empty algorithm allowlists.
    2. Verifies the token header `alg` against the configured allowlist (`ES256`, `RS256`,
       and optional legacy `HS256` only when explicitly enabled).
    3. Fetches asymmetric public keys via a bounded non-blocking JWKS cache from
       `{SUPABASE_URL}/auth/v1/.well-known/jwks.json`.
    4. Enforces presence and validity of `exp`, `iat`, `sub`, `aud`, and `iss`
       (`{SUPABASE_URL}/auth/v1`).
    5. Never logs JWT tokens or secrets.
    """
    if not isinstance(token, str) or not token.strip():
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication credentials were not provided.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )

    expected_issuer = settings.expected_jwt_issuer
    expected_audience = settings.SUPABASE_JWT_AUDIENCE.strip()
    allowed_algorithms = resolve_allowed_algorithms(settings)

    if not expected_issuer or not expected_audience or not allowed_algorithms:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Supabase JWT verification is not configured on this server.",
        )

    try:
        unverified_header = jwt.get_unverified_header(token)
    except InvalidTokenError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Malformed authentication token.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc

    raw_alg = unverified_header.get("alg")
    if not isinstance(raw_alg, str) or not raw_alg.strip() or raw_alg.strip().lower() == "none":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Unsupported or disallowed JWT signing algorithm.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )

    token_alg = raw_alg.strip()
    if token_alg not in allowed_algorithms:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Unsupported or disallowed JWT signing algorithm.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )

    signing_key: Any
    if token_alg in SUPPORTED_ASYMMETRIC_ALGORITHMS:
        jwks_url = settings.jwks_url
        if not jwks_url:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Supabase JWKS endpoint is not configured on this server.",
            )

        kid = unverified_header.get("kid")
        if not isinstance(kid, str) or not kid.strip():
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Token header is missing key ID (kid).",
                headers=_WWW_AUTHENTICATE_HEADERS,
            )

        active_cache = jwks_cache if jwks_cache is not None else default_jwks_cache
        jwk_key = await active_cache.get_signing_key(
            jwks_url=jwks_url,
            kid=kid.strip(),
            timeout=settings.SUPABASE_JWKS_TIMEOUT_SECONDS,
            max_keys=settings.SUPABASE_JWKS_CACHE_MAX_KEYS,
            ttl_seconds=settings.SUPABASE_JWKS_CACHE_TTL_SECONDS,
        )
        _validate_jwk_matches_algorithm(jwk_key, token_alg)
        signing_key = jwk_key.key
    elif token_alg == LEGACY_SYMMETRIC_ALGORITHM:
        if not settings.SUPABASE_JWT_ALLOW_LEGACY_HS256 or not settings.SUPABASE_JWT_SECRET.strip():
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Unsupported or disallowed JWT signing algorithm.",
                headers=_WWW_AUTHENTICATE_HEADERS,
            )
        signing_key = settings.SUPABASE_JWT_SECRET
    else:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Unsupported or disallowed JWT signing algorithm.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )

    try:
        payload = jwt.decode(
            token,
            signing_key,
            algorithms=[token_alg],
            audience=expected_audience,
            issuer=expected_issuer,
            options={
                "require": list(REQUIRED_JWT_CLAIMS),
                "verify_signature": True,
                "verify_exp": True,
                "verify_iat": True,
                "verify_aud": True,
                "verify_iss": True,
            },
        )
    except ExpiredSignatureError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token has expired.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc
    except ImmatureSignatureError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token is not yet valid.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc
    except InvalidIssuerError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token issuer is invalid.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc
    except InvalidAudienceError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token audience is invalid.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc
    except MissingRequiredClaimError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token is missing required claims.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc
    except InvalidSignatureError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication token signature is invalid.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc
    except (InvalidAlgorithmError, InvalidKeyError, DecodeError, InvalidTokenError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication token.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        ) from exc

    subject = payload.get("sub")
    if not isinstance(subject, str) or not subject.strip():
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token payload is missing a valid subject (sub) claim.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )

    exp_claim = payload.get("exp")
    iat_claim = payload.get("iat")
    if (
        isinstance(exp_claim, bool)
        or isinstance(iat_claim, bool)
        or not isinstance(exp_claim, (int, float))
        or not isinstance(iat_claim, (int, float))
        or iat_claim > exp_claim
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token payload contains invalid timestamp claims.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )

    raw_role = payload.get("role", "authenticated")
    role = str(raw_role).strip() if isinstance(raw_role, str) and raw_role.strip() else "authenticated"
    raw_email = payload.get("email")
    email = raw_email.strip() if isinstance(raw_email, str) and raw_email.strip() else None

    return AuthenticatedUser(
        user_id=subject.strip(),
        email=email,
        role=role,
    )


async def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    settings: Settings = Depends(get_settings),
) -> AuthenticatedUser:
    """FastAPI dependency that extracts and verifies the Bearer JWT from Supabase Auth."""
    if credentials is None or not credentials.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication credentials were not provided.",
            headers=_WWW_AUTHENTICATE_HEADERS,
        )
    return await verify_supabase_jwt(credentials.credentials, settings)
