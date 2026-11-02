# CALORI — Phase 1.2: Security Hardening & Stability Report

**Date:** 2026-11-02  
**Workspace:** `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI`

---

## 1. JWT Architecture Changes

Reviewed and hardened:
- `backend/app/core/config.py`
- `backend/app/core/security.py`
- `backend/app/api/deps.py`
- `backend/.env.example`

### Summary of Security Controls Implemented

1. **Asymmetric Signing Keys via JWKS (`{SUPABASE_URL}/auth/v1/.well-known/jwks.json`):**
   - `Settings.jwks_url` derives `{SUPABASE_URL}/auth/v1/.well-known/jwks.json` (with optional `SUPABASE_JWKS_URL` override).
   - `BoundedJWKSCache` retrieves JWKS keys asynchronously using `httpx.AsyncClient(follow_redirects=False)` and parses keys with `jwt.PyJWKSet`, avoiding any blocking I/O on the FastAPI event loop.
2. **Explicit `ES256` & `RS256` Verification + Key-Type Binding:**
   - `SUPABASE_JWT_ALGORITHMS` defaults to `["ES256", "RS256"]` and can be restricted per project (e.g., `["ES256"]` only or `["RS256"]` only).
   - `_validate_jwk_matches_algorithm` verifies that the resolved JWK's `algorithm_name` and `key_type` (`EC` for `ES256`, `RSA` for `RS256`) match the allowlisted token header `alg`.
3. **Legacy `HS256` Restricted to Explicit Opt-In Fallback:**
   - `SUPABASE_JWT_ALLOW_LEGACY_HS256` defaults to `False`.
   - `HS256` is rejected by `resolve_allowed_algorithms` unless `SUPABASE_JWT_ALLOW_LEGACY_HS256=True` **and** `SUPABASE_JWT_SECRET` is non-empty, even if `SUPABASE_JWT_SECRET` is populated in the environment.
4. **Strict Algorithm Allowlist Check Before Verification:**
   - Unverified token headers are inspected via `jwt.get_unverified_header(token)` only to reject `alg: none`, missing `alg`, or any algorithm not present in `resolve_allowed_algorithms(settings)` before `jwt.decode` is called.
5. **Mandatory Claims & Issuer/Audience Validation:**
   - Enforces `require: ["exp", "iat", "sub", "aud", "iss"]` with `verify_signature`, `verify_exp`, `verify_iat`, `verify_aud`, and `verify_iss` all enabled.
   - Validates `iss` against `{SUPABASE_URL}/auth/v1` (`Settings.expected_jwt_issuer`) and `aud` against `SUPABASE_JWT_AUDIENCE`.
   - Post-decode validation verifies non-empty `sub` and numeric `iat <= exp`.
6. **Bounded LRU + TTL JWKS Cache:**
   - `BoundedJWKSCache` uses an `asyncio.Lock` and an `OrderedDict` bounded by `SUPABASE_JWKS_CACHE_MAX_KEYS` (default `16`) and `SUPABASE_JWKS_CACHE_TTL_SECONDS` (default `300`), evicting expired and oldest entries automatically.
7. **Zero Secret / Token Leakage:**
   - `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, and `SUPABASE_JWT_SECRET` are configured with `Field(default="", repr=False)` in `Settings`.
   - No JWT tokens or secrets are logged or echoed in HTTP exception details.
8. **RLS Dependency Hardening (`backend/app/api/deps.py`):**
   - `get_rls_db_session` validates that `current_user.user_id` is non-empty before applying transaction-local `request.jwt.claim.sub` and `request.jwt.claim.role` settings.

---

## 2. Security Test Results

Added `backend/tests/test_security.py` using dynamically generated ephemeral EC (`SECP256R1` / `ES256`) and RSA (`2048-bit` / `RS256`) keypairs and mocked JWKS responses.

- **Command:** `backend\.venv\Scripts\pytest.exe backend/tests -v`
- **Result:** **18 passed in 2.43s** (`0` failures)

| Test Case | Result |
| :--- | :--- |
| `test_health_endpoint_returns_ok` | **PASSED** |
| `test_valid_asymmetric_es256_and_rs256_tokens` | **PASSED** |
| `test_valid_legacy_hs256_token_when_explicitly_enabled` | **PASSED** |
| `test_expired_token_rejected` | **PASSED** |
| `test_wrong_issuer_rejected` | **PASSED** |
| `test_wrong_audience_rejected` | **PASSED** |
| `test_missing_required_claims_rejected[exp]` | **PASSED** |
| `test_missing_required_claims_rejected[iat]` | **PASSED** |
| `test_missing_required_claims_rejected[sub]` | **PASSED** |
| `test_missing_required_claims_rejected[aud]` | **PASSED** |
| `test_missing_required_claims_rejected[iss]` | **PASSED** |
| `test_invalid_signature_rejected` | **PASSED** |
| `test_unsupported_algorithm_rejected` | **PASSED** |
| `test_unknown_key_id_rejected` | **PASSED** |
| `test_jwks_retrieval_failure_handled_safely` | **PASSED** |
| `test_bounded_jwks_cache_evicts_oldest_entries` | **PASSED** |
| `test_get_current_user_dependency_rejects_missing_credentials` | **PASSED** |
| `test_malformed_token_rejected_safely` | **PASSED** |

---

## 3. Dependency Policy & Proposed Changes (Reported Before Applying)

### A. Flutter Dependencies (`mobile/pubspec.yaml` & `mobile/pubspec.lock`)
No Flutter packages were upgraded or migrated across major versions:
- `flutter_riverpod`: kept at `2.6.1` (`^2.6.1` in `pubspec.yaml`, `2.6.1` locked in `pubspec.lock`).
- `fl_chart`: kept at `0.70.2` (`^0.70.2` in `pubspec.yaml`, `0.70.2` locked in `pubspec.lock`).
- `cupertino_icons`: kept at `1.0.9` (`^1.0.8` in `pubspec.yaml`, resolved and locked to `1.0.9` in `pubspec.lock`).

### B. Verification of the Phase 1.1 Report `pydantic` Version Typo
- **Finding:** Line 87 of `PHASE_1_1_TECHNICAL_VERIFICATION_REPORT.md` contained a markdown table typo (`==0.10.4 (2.10.4)`).
- **Actual `backend/requirements.txt` Entry (Line 4):** `pydantic==2.10.4` (and `2.10.4` is installed in `backend/.venv`). `backend/requirements.txt` never contained `0.10.4`.

### C. Proposed Python Dependency Strategy (`backend/requirements.txt`) — Awaiting Approval Before Applying
In accordance with the requirement to *"Report the proposed dependency changes before applying them"* and *"Do not upgrade packages unless compatibility has been tested"*, **`backend/requirements.txt` and `backend/.venv` have not been modified yet.**

Currently, lines 11–23 of `backend/requirements.txt` use unbounded `>=` constraints (`sqlalchemy[asyncio]>=2.0.36`, `PyJWT[crypto]>=2.10.1`, etc.). To eliminate unbounded `>=` constraints while matching the exact tested versions currently installed in `backend/.venv`, we propose replacing unbounded `>=` constraints with tested compatible major/minor upper bounds (`~=`, or `>=current,<next_major`) alongside a generated `requirements.lock` (`pip freeze`) file:

| Package | Current `requirements.txt` | Installed & Tested in `.venv` | Proposed Bounded Constraint | Reason |
| :--- | :--- | :--- | :--- | :--- |
| `fastapi` | `==0.115.6` | `0.115.6` | `>=0.115.6,<0.116.0` | Tested minor range; avoids untested Starlette 1.x breaking changes |
| `uvicorn[standard]` | `==0.34.0` | `0.34.0` | `>=0.34.0,<0.35.0` | Tested minor range |
| `pydantic` | `==2.10.4` | `2.10.4` | `>=2.10.4,<2.11.0` | Tested minor range matching `pydantic_core 2.27.2` |
| `pydantic-settings` | `==2.7.1` | `2.7.1` | `>=2.7.1,<2.8.0` | Tested minor range |
| `python-dotenv` | `==1.0.1` | `1.0.1` | `>=1.0.1,<2.0.0` | Bounded within 1.x |
| `python-multipart` | `==0.0.18` | `0.0.18` | `>=0.0.18,<0.1.0` | Bounded within 0.0.x |
| `httpx` | `==0.28.1` | `0.28.1` | `>=0.28.1,<0.29.0` | Tested with `supabase 2.16.0` and async JWKS fetcher |
| `sqlalchemy[asyncio]` | `>=2.0.36` (unbounded) | `2.1.6` | `>=2.0.36,<2.2.0` | Removes unbounded `>=`; locks to tested SQLAlchemy 2.0/2.1 series |
| `greenlet` | `>=3.1.1` (unbounded) | `3.5.6` | `>=3.1.1,<4.0.0` | Removes unbounded `>=`; bounds to 3.x |
| `alembic` | `>=1.14.0` (unbounded) | `1.20.1` | `>=1.14.0,<2.0.0` | Removes unbounded `>=`; bounds to 1.x |
| `asyncpg` | `>=0.30.0` (unbounded) | `0.32.0` | `>=0.30.0,<0.33.0` | Removes unbounded `>=`; bounds to tested 0.30–0.32 |
| `psycopg[binary]` | `>=3.2.3` (unbounded) | `3.3.6` | `>=3.2.3,<3.4.0` | Removes unbounded `>=`; bounds to tested 3.2–3.3 |
| `supabase` | `>=2.10.0` (unbounded) | `2.16.0` | `>=2.10.0,<2.17.0` | Removes unbounded `>=`; matches tested `httpx 0.28.1` resolution |
| `PyJWT[crypto]` | `>=2.10.1` (unbounded) | `2.15.1` | `>=2.10.1,<3.0.0` | Removes unbounded `>=`; bounds to PyJWT 2.x |
| `pytest` | `>=8.3.4` (unbounded) | `9.2.0` | `>=8.3.4,<10.0.0` | Removes unbounded `>=`; covers tested pytest 9.2.0 |
| `pytest-asyncio` | `>=0.24.0` (unbounded) | `1.4.1.post1` | `>=0.24.0,<2.0.0` | Removes unbounded `>=`; covers tested 1.4.1.post1 |

---

## 4. Android Runtime Verification

- **Emulator Booted:** `Medium_Phone_API_37.0` (`emulator-5554`, `sdk_gphone64_x86_64`, API 37.0) via Android SDK Emulator (`C:\Users\vahat\AppData\Local\Android\Sdk\emulator\emulator.exe`).
- **Boot Verification:** `adb shell getprop sys.boot_completed` returned `1`.
- **APK Installation:** `adb install -r mobile\build\app\outputs\flutter-apk\app-debug.apk` -> `Performing Streamed Install / Success`.
- **Application Launch:** `adb shell am start -n com.calori.calori_mobile/.MainActivity` -> launched process PID `3369`.
- **Window & Activity State (`dumpsys activity activities` & `dumpsys window`):**
  - `ResumedActivity: ActivityRecord{63584596 u0 com.calori.calori_mobile/.MainActivity t117}`
  - `mCurrentFocus=Window{80ea702 u0 com.calori.calori_mobile/com.calori.calori_mobile.MainActivity}`
- **Runtime Logs (`adb logcat`):**
  - `I flutter : [IMPORTANT:flutter/shell/platform/android/android_context_gl_impeller.cc(104)] Using the Impeller rendering backend (OpenGLES).`
  - `I flutter : The Dart VM service is listening on http://127.0.0.1:46249/G-JOwCWWoSg=/`
  - **Runtime Errors:** `0` (`adb logcat -d *:E | Select-String "calori"` returned no errors or crashes).
- **Flutter Static Analysis & Widget Tests:**
  - `flutter analyze`: `No issues found!`
  - `flutter test`: `00:01 +1: All tests passed!`

---

## 5. Remaining Issues

1. **Pending Approval to Apply Bounded Constraints to `backend/requirements.txt`:**
   - Per Section C instructions (*"Report the proposed dependency changes before applying them"*), `backend/requirements.txt` remains untouched until you approve the bounded ranges in Section 3.C above.
2. **Minor Deprecation Warning in `starlette 0.41.3` Under `anyio 4.16.0`:**
   - During `pytest`, `starlette/testclient.py:40` logs a non-fatal `DeprecationWarning` (`anyio.abc.BlockingPortal` alias). This is cosmetic and does not affect runtime or test execution.

---

## 6. Git Status

- **Commits Created:** `0` (`No commits yet` on branch `master`).
- **`git diff --check`:** Clean (`0` whitespace or formatting issues).
- **Secrets Check:** Verified `0` real secrets or `.env` files exist in the repository; all `.env.example` values are placeholders and `Settings` secret fields use `repr=False`.
- **Preserved Reports:**
  - `ENVIRONMENT_AUDIT_REPORT.md`
  - `PHASE_1_MONOREPO_REPORT.md`
  - `PHASE_1_1_TECHNICAL_VERIFICATION_REPORT.md`
  - `PHASE_1_2_SECURITY_AND_STABILITY_REPORT.md`
