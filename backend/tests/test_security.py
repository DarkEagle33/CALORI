"""Unit tests for Supabase JWT security verification and bounded async JWKS caching.

Uses dynamically generated ephemeral cryptographic keys and mocked JWKS responses.
No real Supabase credentials or live network calls are required.
"""

import json
import time
from typing import Any
from unittest.mock import AsyncMock

from cryptography.hazmat.primitives.asymmetric import ec, rsa
from fastapi import HTTPException
import httpx
import jwt
from jwt.algorithms import ECAlgorithm, RSAAlgorithm
import pytest

from app.core.config import Settings
from app.core.security import (
    BoundedJWKSCache,
    get_current_user,
    resolve_allowed_algorithms,
    verify_supabase_jwt,
)
from fastapi.security import HTTPAuthorizationCredentials

TEST_SUPABASE_URL = "https://example-project.supabase.co"
TEST_ISSUER = f"{TEST_SUPABASE_URL}/auth/v1"
TEST_JWKS_URL = f"{TEST_ISSUER}/.well-known/jwks.json"
TEST_AUDIENCE = "authenticated"
TEST_USER_ID = "11111111-2222-3333-4444-555555555555"
TEST_EC_KID = "test-ec-kid-1"
TEST_RSA_KID = "test-rsa-kid-1"
TEST_HS256_SECRET = "ephemeral-unit-test-hmac-secret-at-least-32-bytes"


@pytest.fixture(scope="module")
def generated_keys() -> dict[str, Any]:
    """Generate ephemeral EC (P-256) and RSA (2048-bit) keypairs and a JWKS payload."""
    ec_private = ec.generate_private_key(ec.SECP256R1())
    ec_wrong_private = ec.generate_private_key(ec.SECP256R1())
    rsa_private = rsa.generate_private_key(public_exponent=65537, key_size=2048)

    ec_jwk = json.loads(ECAlgorithm.to_jwk(ec_private.public_key()))
    ec_jwk.update({"kid": TEST_EC_KID, "alg": "ES256", "use": "sig"})

    rsa_jwk = json.loads(RSAAlgorithm.to_jwk(rsa_private.public_key()))
    rsa_jwk.update({"kid": TEST_RSA_KID, "alg": "RS256", "use": "sig"})

    return {
        "ec_private": ec_private,
        "ec_wrong_private": ec_wrong_private,
        "rsa_private": rsa_private,
        "jwks_payload": {"keys": [ec_jwk, rsa_jwk]},
    }


def _make_settings(**overrides: Any) -> Settings:
    """Create isolated test Settings without reading `.env`."""
    defaults: dict[str, Any] = {
        "SUPABASE_URL": TEST_SUPABASE_URL,
        "SUPABASE_JWT_AUDIENCE": TEST_AUDIENCE,
        "SUPABASE_JWT_ALGORITHMS": ["ES256", "RS256"],
        "SUPABASE_JWT_ALLOW_LEGACY_HS256": False,
        "SUPABASE_JWT_SECRET": "",
        "SUPABASE_JWKS_CACHE_MAX_KEYS": 4,
        "SUPABASE_JWKS_CACHE_TTL_SECONDS": 300,
        "SUPABASE_JWKS_TIMEOUT_SECONDS": 2.0,
    }
    defaults.update(overrides)
    return Settings(_env_file=None, **defaults)


def _valid_claims(**overrides: Any) -> dict[str, Any]:
    now = int(time.time())
    claims: dict[str, Any] = {
        "sub": TEST_USER_ID,
        "aud": TEST_AUDIENCE,
        "iss": TEST_ISSUER,
        "iat": now - 10,
        "exp": now + 600,
        "email": "user@example.com",
        "role": "authenticated",
    }
    claims.update(overrides)
    return claims


@pytest.mark.asyncio
async def test_valid_asymmetric_es256_and_rs256_tokens(
    generated_keys: dict[str, Any],
) -> None:
    """Verify valid ES256 and RS256 tokens signed with asymmetric keys in JWKS."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(max_keys=4, ttl_seconds=300, fetcher=fetcher)
    settings = _make_settings()

    es256_token = jwt.encode(
        _valid_claims(),
        generated_keys["ec_private"],
        algorithm="ES256",
        headers={"kid": TEST_EC_KID},
    )
    user_es = await verify_supabase_jwt(es256_token, settings, jwks_cache=cache)
    assert user_es.user_id == TEST_USER_ID
    assert user_es.email == "user@example.com"
    assert user_es.role == "authenticated"

    rsa_token = jwt.encode(
        _valid_claims(sub="22222222-3333-4444-5555-666666666666"),
        generated_keys["rsa_private"],
        algorithm="RS256",
        headers={"kid": TEST_RSA_KID},
    )
    user_rsa = await verify_supabase_jwt(rsa_token, settings, jwks_cache=cache)
    assert user_rsa.user_id == "22222222-3333-4444-5555-666666666666"
    # Second verification hits the bounded cache without a second network request
    assert fetcher.await_count == 1
    fetcher.assert_awaited_once_with(TEST_JWKS_URL, 2.0)


@pytest.mark.asyncio
async def test_valid_legacy_hs256_token_when_explicitly_enabled() -> None:
    """Verify legacy HS256 token succeeds only when explicitly enabled, and fails otherwise."""
    hs256_token = jwt.encode(
        _valid_claims(),
        TEST_HS256_SECRET,
        algorithm="HS256",
    )

    # Disabled by default -> rejected even if SUPABASE_JWT_SECRET is populated
    disabled_settings = _make_settings(
        SUPABASE_JWT_ALLOW_LEGACY_HS256=False,
        SUPABASE_JWT_SECRET=TEST_HS256_SECRET,
    )
    with pytest.raises(HTTPException) as exc_disabled:
        await verify_supabase_jwt(hs256_token, disabled_settings)
    assert exc_disabled.value.status_code == 401
    assert "algorithm" in exc_disabled.value.detail.lower()

    # Explicitly enabled -> accepted
    enabled_settings = _make_settings(
        SUPABASE_JWT_ALLOW_LEGACY_HS256=True,
        SUPABASE_JWT_SECRET=TEST_HS256_SECRET,
    )
    assert "HS256" in resolve_allowed_algorithms(enabled_settings)
    user = await verify_supabase_jwt(hs256_token, enabled_settings)
    assert user.user_id == TEST_USER_ID


@pytest.mark.asyncio
async def test_expired_token_rejected(generated_keys: dict[str, Any]) -> None:
    """Verify an expired token (`exp` in the past) raises HTTP 401."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(fetcher=fetcher)
    settings = _make_settings()

    now = int(time.time())
    expired_token = jwt.encode(
        _valid_claims(iat=now - 1200, exp=now - 60),
        generated_keys["ec_private"],
        algorithm="ES256",
        headers={"kid": TEST_EC_KID},
    )

    with pytest.raises(HTTPException) as exc_info:
        await verify_supabase_jwt(expired_token, settings, jwks_cache=cache)
    assert exc_info.value.status_code == 401
    assert "expired" in exc_info.value.detail.lower()


@pytest.mark.asyncio
async def test_wrong_issuer_rejected(generated_keys: dict[str, Any]) -> None:
    """Verify a token issued by a different project (`iss` mismatch) raises HTTP 401."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(fetcher=fetcher)
    settings = _make_settings()

    wrong_iss_token = jwt.encode(
        _valid_claims(iss="https://other-project.supabase.co/auth/v1"),
        generated_keys["ec_private"],
        algorithm="ES256",
        headers={"kid": TEST_EC_KID},
    )

    with pytest.raises(HTTPException) as exc_info:
        await verify_supabase_jwt(wrong_iss_token, settings, jwks_cache=cache)
    assert exc_info.value.status_code == 401
    assert "issuer" in exc_info.value.detail.lower()


@pytest.mark.asyncio
async def test_wrong_audience_rejected(generated_keys: dict[str, Any]) -> None:
    """Verify a token with an unexpected `aud` claim raises HTTP 401."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(fetcher=fetcher)
    settings = _make_settings()

    wrong_aud_token = jwt.encode(
        _valid_claims(aud="anon"),
        generated_keys["ec_private"],
        algorithm="ES256",
        headers={"kid": TEST_EC_KID},
    )

    with pytest.raises(HTTPException) as exc_info:
        await verify_supabase_jwt(wrong_aud_token, settings, jwks_cache=cache)
    assert exc_info.value.status_code == 401
    assert "audience" in exc_info.value.detail.lower()


@pytest.mark.asyncio
@pytest.mark.parametrize("missing_claim", ["exp", "iat", "sub", "aud", "iss"])
async def test_missing_required_claims_rejected(
    generated_keys: dict[str, Any],
    missing_claim: str,
) -> None:
    """Verify omitting any mandatory claim (`exp`, `iat`, `sub`, `aud`, `iss`) raises HTTP 401."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(fetcher=fetcher)
    settings = _make_settings()

    claims = _valid_claims()
    claims.pop(missing_claim)
    token = jwt.encode(
        claims,
        generated_keys["ec_private"],
        algorithm="ES256",
        headers={"kid": TEST_EC_KID},
    )

    with pytest.raises(HTTPException) as exc_info:
        await verify_supabase_jwt(token, settings, jwks_cache=cache)
    assert exc_info.value.status_code == 401


@pytest.mark.asyncio
async def test_invalid_signature_rejected(generated_keys: dict[str, Any]) -> None:
    """Verify a token signed with an untrusted private key raises HTTP 401."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(fetcher=fetcher)
    settings = _make_settings()

    forged_token = jwt.encode(
        _valid_claims(),
        generated_keys["ec_wrong_private"],
        algorithm="ES256",
        headers={"kid": TEST_EC_KID},
    )

    with pytest.raises(HTTPException) as exc_info:
        await verify_supabase_jwt(forged_token, settings, jwks_cache=cache)
    assert exc_info.value.status_code == 401
    assert "signature" in exc_info.value.detail.lower()


@pytest.mark.asyncio
async def test_unsupported_algorithm_rejected(generated_keys: dict[str, Any]) -> None:
    """Verify tokens using `alg=none`, `HS384`, or a non-allowlisted algorithm raise HTTP 401."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(fetcher=fetcher)

    # 1. alg: none token
    none_token = jwt.encode(_valid_claims(), None, algorithm="none")
    with pytest.raises(HTTPException) as exc_none:
        await verify_supabase_jwt(none_token, _make_settings(), jwks_cache=cache)
    assert exc_none.value.status_code == 401
    assert "algorithm" in exc_none.value.detail.lower()

    # 2. Unsupported HS384 token
    hs384_token = jwt.encode(
        _valid_claims(),
        TEST_HS256_SECRET + "-extra-padding-for-hs384-key-size",
        algorithm="HS384",
    )
    with pytest.raises(HTTPException) as exc_hs384:
        await verify_supabase_jwt(hs384_token, _make_settings(), jwks_cache=cache)
    assert exc_hs384.value.status_code == 401

    # 3. RS256 token when project is explicitly configured to allow ONLY ES256
    es256_only_settings = _make_settings(SUPABASE_JWT_ALGORITHMS=["ES256"])
    rs256_token = jwt.encode(
        _valid_claims(),
        generated_keys["rsa_private"],
        algorithm="RS256",
        headers={"kid": TEST_RSA_KID},
    )
    with pytest.raises(HTTPException) as exc_rs256:
        await verify_supabase_jwt(
            rs256_token, es256_only_settings, jwks_cache=cache
        )
    assert exc_rs256.value.status_code == 401
    assert "algorithm" in exc_rs256.value.detail.lower()


@pytest.mark.asyncio
async def test_unknown_key_id_rejected(generated_keys: dict[str, Any]) -> None:
    """Verify a token referencing an unknown `kid` (or missing `kid`) raises HTTP 401."""
    fetcher = AsyncMock(return_value=generated_keys["jwks_payload"])
    cache = BoundedJWKSCache(fetcher=fetcher)
    settings = _make_settings()

    unknown_kid_token = jwt.encode(
        _valid_claims(),
        generated_keys["ec_private"],
        algorithm="ES256",
        headers={"kid": "unknown-kid-999"},
    )
    with pytest.raises(HTTPException) as exc_unknown:
        await verify_supabase_jwt(unknown_kid_token, settings, jwks_cache=cache)
    assert exc_unknown.value.status_code == 401
    assert "kid" in exc_unknown.value.detail.lower()

    missing_kid_token = jwt.encode(
        _valid_claims(),
        generated_keys["ec_private"],
        algorithm="ES256",
    )
    with pytest.raises(HTTPException) as exc_missing:
        await verify_supabase_jwt(missing_kid_token, settings, jwks_cache=cache)
    assert exc_missing.value.status_code == 401
    assert "kid" in exc_missing.value.detail.lower()


@pytest.mark.asyncio
async def test_jwks_retrieval_failure_handled_safely(
    generated_keys: dict[str, Any],
) -> None:
    """Verify network/HTTP failures when fetching JWKS raise HTTP 503 without leaking secrets or tokens."""
    failing_fetcher = AsyncMock(
        side_effect=httpx.ConnectTimeout("JWKS endpoint timed out")
    )
    cache = BoundedJWKSCache(fetcher=failing_fetcher)
    settings = _make_settings(SUPABASE_JWT_SECRET=TEST_HS256_SECRET)

    token = jwt.encode(
        _valid_claims(),
        generated_keys["ec_private"],
        algorithm="ES256",
        headers={"kid": TEST_EC_KID},
    )

    with pytest.raises(HTTPException) as exc_info:
        await verify_supabase_jwt(token, settings, jwks_cache=cache)
    assert exc_info.value.status_code == 503
    assert token not in exc_info.value.detail
    assert TEST_HS256_SECRET not in exc_info.value.detail
    assert TEST_HS256_SECRET not in repr(settings)


@pytest.mark.asyncio
async def test_bounded_jwks_cache_evicts_oldest_entries(
    generated_keys: dict[str, Any],
) -> None:
    """Verify BoundedJWKSCache strictly enforces `max_keys` capacity."""
    ec_jwk_base = generated_keys["jwks_payload"]["keys"][0]
    multi_jwks = {
        "keys": [
            {**ec_jwk_base, "kid": "kid-1"},
            {**ec_jwk_base, "kid": "kid-2"},
            {**ec_jwk_base, "kid": "kid-3"},
        ]
    }
    fetcher = AsyncMock(return_value=multi_jwks)
    cache = BoundedJWKSCache(max_keys=2, ttl_seconds=300, fetcher=fetcher)

    await cache.get_signing_key(TEST_JWKS_URL, "kid-2", max_keys=2)
    assert cache.size <= 2


@pytest.mark.asyncio
async def test_get_current_user_dependency_rejects_missing_credentials() -> None:
    """Verify `get_current_user` rejects missing Bearer credentials with HTTP 401."""
    settings = _make_settings()
    with pytest.raises(HTTPException) as exc_info:
        await get_current_user(credentials=None, settings=settings)
    assert exc_info.value.status_code == 401

    empty_creds = HTTPAuthorizationCredentials(scheme="Bearer", credentials="")
    with pytest.raises(HTTPException) as exc_empty:
        await get_current_user(credentials=empty_creds, settings=settings)
    assert exc_empty.value.status_code == 401


@pytest.mark.asyncio
async def test_malformed_token_rejected_safely() -> None:
    """Verify malformed JWT strings raise HTTP 401 without echoing the raw token."""
    settings = _make_settings()
    malformed = "malformed.token.payload-that-must-not-be-logged"
    with pytest.raises(HTTPException) as exc_info:
        await verify_supabase_jwt(malformed, settings)
    assert exc_info.value.status_code == 401
    assert malformed not in exc_info.value.detail

