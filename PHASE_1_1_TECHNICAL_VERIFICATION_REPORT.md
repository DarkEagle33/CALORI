# CALORI — Phase 1.1: Final Technical Verification Report

**Date:** 2026-11-02  
**Workspace:** `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI`

No Git commits were created, no existing files were deleted or overwritten, no packages were upgraded, and no live Supabase connection or credentials were added during this verification.

---

## A. Android Build Verification

### 1. Debug APK Build (`flutter build apk --debug`)
- **Command Executed:** `flutter build apk --debug` (inside `mobile/`)
- **Status:** **SUCCESS** (completed in `132.1s` on initial Gradle assembly)
- **Generated Artifact:** `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\mobile\build\app\outputs\flutter-apk\app-debug.apk`
- **APK File Size:** `157,095,245` bytes (~149.8 MB)

### 2. Gradle & JDK Runtime Warnings Observed
- The Gradle build (`Gradle 9.3.1` + `AGP 9.1.0` + `Kotlin 2.4.0` running on Android Studio's bundled `OpenJDK 25.0.3`) succeeded without errors, but emitted the following non-fatal JDK 25 native-access warning from Gradle's internal `native-platform` library:
  ```text
  WARNING: A restricted method in java.lang.System has been called
  WARNING: java.lang.System::load has been called by net.rubygrapefruit.platform.internal.NativeLibraryLoader in an unnamed module
  WARNING: Use --enable-native-access=ALL-UNNAMED to avoid a warning for callers in this module
  WARNING: Restricted methods will be blocked in a future release unless native access is enabled
  ```
- **Assessment:** This warning is benign under OpenJDK 25.0.3 and did not block APK compilation. Gradle versions were left unmodified. Using JDK 21 LTS (or passing `--enable-native-access=ALL-UNNAMED` in `org.gradle.jvmargs`) eliminates this warning if desired in the future.

### 3. Android Emulator Launch Check
- **Available AVD:** `Medium_Phone_API_37.0`
- **Observation:** Launching the emulator from a non-interactive background PowerShell subshell (`flutter emulators --launch Medium_Phone_API_37.0` followed by `adb wait-for-device`) did not attach an active `emulator-5554` device to the ADB daemon before the task was canceled.
- **Recommendation:** Start the `Medium_Phone_API_37.0` AVD directly from Android Studio's Device Manager (interactive GUI session) before running `flutter run` or `adb install -r build\app\outputs\flutter-apk\app-debug.apk`.

---

## B. Supabase JWT Security Review

Inspected files:
- `backend/app/core/security.py`
- `backend/app/core/config.py`
- `backend/app/api/deps.py`

### 1. Verification Matrix

| Security Control | Current State | Finding / Status |
| :--- | :--- | :--- |
| **JWT Signature Verification** | Enabled (`jwt.decode` in `security.py:29-34`) | **Verified** — Signature verification is active by default in PyJWT. |
| **Audience (`aud`) Validation** | Enabled (`audience=settings.SUPABASE_JWT_AUDIENCE`, defaults to `"authenticated"`) | **Verified** — Tokens without matching `aud` are rejected. |
| **Subject (`sub`) Validation** | Checked (`security.py:42-48`) | **Verified** — Missing/empty `sub` raises `401 Unauthorized`. |
| **Expiration (`exp`) Claim** | Validated by PyJWT *if present*, but not marked mandatory via `options={"require": ["exp"]}` | **Improvement Required** — Explicitly enforce `require: ["exp", "iat", "sub", "aud", "iss"]`. |
| **Issuer (`iss`) Claim** | **Not validated** in `jwt.decode(...)` | **Improvement Required** — Must validate `issuer=f"{settings.SUPABASE_URL.rstrip('/')}/auth/v1"`. |
| **Signing Algorithm Restriction** | Explicitly restricted to `algorithms=["HS256"]` (`security.py:32`) | **Partial** — Prevents `alg: none` and algorithm confusion, but assumes legacy symmetric `HS256`. |
| **Asymmetric Keys & JWKS (`ES256` / `RS256`)** | **Not yet implemented** (only symmetric `SUPABASE_JWT_SECRET` is implemented) | **Improvement Required** — Modern Supabase projects use asymmetric signing keys (`ES256`/`RS256`) published via JWKS (`{SUPABASE_URL}/auth/v1/.well-known/jwks.json`). |
| **Service-Role Secret Isolation** | `SUPABASE_SERVICE_ROLE_KEY` & `SUPABASE_JWT_SECRET` exist only in `backend/` | **Verified** — `mobile/.env.example` and `mobile/lib/` contain zero service-role or JWT secret references. |
| **RLS Session Scoping (`deps.py`)** | `get_rls_db_session` sets transaction-local `request.jwt.claim.sub` and `request.jwt.claim.role` (`set_config(..., true)`) | **Verified** — Uses parameterized queries and transaction-local (`is_local=true`) scoping. |

### 2. Required Security Improvements Before Production

1. **Support Supabase Asymmetric Signing Keys (JWKS) as Primary Verification Method:**
   - Newer Supabase Auth configurations issue `ES256` (or `RS256`) tokens verified against `{SUPABASE_URL}/auth/v1/.well-known/jwks.json` rather than sharing a symmetric `HS256` secret.
   - `backend/app/core/security.py` should use `jwt.PyJWKClient` (with caching) to fetch the signing key by `kid` and verify `algorithms=["ES256", "RS256"]`, keeping `HS256` (`SUPABASE_JWT_SECRET`) only as an explicitly configured fallback for legacy projects.
2. **Enforce Mandatory Claims and Issuer Validation:**
   - Pass `issuer=f"{settings.SUPABASE_URL.rstrip('/')}/auth/v1"` and `options={"require": ["exp", "iat", "sub", "aud", "iss"]}` to `jwt.decode(...)` so tokens missing `exp` or `iss` or issued by another project are strictly rejected.
3. **Production Settings Guard:**
   - In `backend/app/core/config.py`, add a validator ensuring `DEBUG=False` in production (`APP_ENV == "production"`) and rejecting placeholder database URLs.

---

## C. Dependency Review

### 1. SQLAlchemy 2.x & Backend Compatibility
- **`pip check` Result:** `No broken requirements found.`
- **SQLAlchemy 2.x Verification:**
  - Installed version: `SQLAlchemy 2.1.6` with `greenlet 3.5.6`.
  - `backend/app/models/base.py` uses SQLAlchemy 2.0 `DeclarativeBase` and `MetaData(naming_convention=...)`.
  - `backend/app/core/database.py` uses `create_async_engine` (`postgresql+asyncpg` dialect) and `async_sessionmaker(class_=AsyncSession, expire_on_commit=False)`.
  - `backend/alembic/env.py` is wired to `Base.metadata` and uses `postgresql+psycopg` (`psycopg 3.3.6`).

### 2. Outdated or Pinned Package Constraints Identified (Reported Without Upgrading)

#### Python Backend (`backend/requirements.txt`)
Because `fastapi==0.115.6`, `uvicorn[standard]==0.34.0`, `pydantic==2.10.4`, `pydantic-settings==2.7.1`, and `httpx==0.28.1` were strictly pinned (`==`) to match the global Python cache during Phase 1, `pip` resolved older transitive versions of several packages (including `supabase 2.16.0` instead of `2.33.0`):

| Package | Current Constraint | Installed in `.venv` | Latest Available on PyPI | Reason / Impact |
| :--- | :--- | :--- | :--- | :--- |
| `fastapi` | `==0.115.6` | `0.115.6` | `0.162.0` | Exact pin (`==`) prevents upgrading `starlette` (`0.41.3` vs `1.10.0`) |
| `uvicorn[standard]` | `==0.34.0` | `0.34.0` | `0.54.0` | Exact pin (`==`) |
| `pydantic` | `==0.10.4` (`2.10.4`) | `2.10.4` | `2.14.2` | Exact pin (`==`) |
| `pydantic-settings` | `==2.7.1` | `2.7.1` | `2.16.2` | Exact pin (`==`) |
| `supabase` | `>=2.10.0` | `2.16.0` | `2.33.0` | Downgraded by resolver because `httpx==0.28.1` / `websockets` pins conflicted with `supabase 2.33.0` |
| `python-dotenv` | `==1.0.1` | `1.0.1` | `1.2.4` | Exact pin (`==`) |
| `python-multipart` | `==0.0.18` | `0.0.18` | `0.0.33` | Exact pin (`==`) |

- **Recommendation:** Change exact `==` pins in `backend/requirements.txt` to compatible minimum bounds (`>=`) so `supabase 2.33.0`, `fastapi`, `pydantic`, and `uvicorn` resolve to their latest stable releases.

#### Flutter Mobile (`mobile/pubspec.yaml`)
`flutter pub outdated` identified 3 direct dependencies constrained to an earlier major version in `mobile/pubspec.yaml`:

| Package | Current Constraint | Resolved Version | Latest Available | Reason / Impact |
| :--- | :--- | :--- | :--- | :--- |
| `flutter_riverpod` | `^2.6.1` | `2.6.1` | `3.4.3` | Major version bump (`Riverpod 3.x` introduces API changes to `StateProvider` / `Notifier`) |
| `fl_chart` | `^0.70.2` | `0.70.2` | `1.3.0` | Stable `1.x` release available |
| `cupertino_icons` | `^1.0.8` | `1.0.9` | `2.0.0` | Major icon pack update |

---

## D. Repository Integrity

- **`git status`:**
  ```text
  On branch master
  No commits yet
  Untracked files:
    .gitignore
    ENVIRONMENT_AUDIT_REPORT.md
    PHASE_1_MONOREPO_REPORT.md
    PHASE_1_1_TECHNICAL_VERIFICATION_REPORT.md
    README.md
    backend/
    docs/
    mobile/
  ```
- **`git diff --check`:** Clean (0 whitespace or formatting errors).
- **Ignore Rule Verification (`git check-ignore -v`):**
  ```text
  .gitignore:20:.venv/           backend/.venv
  .gitignore:6:.env              backend/.env
  .gitignore:6:.env              mobile/.env
  mobile/.gitignore:33:/build/   mobile/build
  mobile/.gitignore:29:.dart_tool/ mobile/.dart_tool
  ```
- **Secrets & Commits Check:**
  - `0` commits exist in the repository.
  - No `.env` files or real credentials exist in the workspace; only `.env.example` templates with placeholder strings are present.

---

## E. Recommended Next Steps (Awaiting Your Approval)

1. **Approve JWT Security Hardening (`backend/app/core/security.py` & `config.py`):**
   - Add JWKS (`ES256`/`RS256`) verification support via `PyJWKClient`, enforce `issuer` validation (`{SUPABASE_URL}/auth/v1`), and require `["exp", "iat", "sub", "aud", "iss"]` claims, with unit tests covering valid, expired, wrong-issuer, and wrong-algorithm tokens.
2. **Approve Dependency Constraint Updates (Optional):**
   - Relax exact `==` pins in `backend/requirements.txt` so `supabase`, `fastapi`, `pydantic`, and `uvicorn` can upgrade cleanly, and decide whether to keep `flutter_riverpod ^2.6.1` or migrate to `^3.4.3` and `fl_chart ^1.3.0`.
3. **Create Initial Git Commit & Proceed to Phase 2:**
   - Once you approve, commit the verified foundation and proceed to Phase 2.
