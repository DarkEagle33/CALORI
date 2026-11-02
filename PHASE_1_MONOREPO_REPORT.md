# CALORI — Phase 1: Monorepo Initialization Report

**Date:** 2026-11-02  
**Workspace:** `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI`

Phase 1 initialization and validation are complete. No commits were created, no existing files were deleted or overwritten, and no real credentials or secrets were generated.

---

## 1. Created Directory Tree

```text
CALORI/
├── mobile/
│   ├── android/                            # Android platform configuration (AGP 9.1.0, Gradle 9.3.1, Kotlin 2.4.0)
│   ├── ios/                                # iOS platform configuration
│   ├── assets/
│   │   └── .gitkeep
│   ├── lib/
│   │   ├── app/
│   │   │   └── calori_app.dart             # Root ConsumerWidget (Light Mode + TR/EN localization + Riverpod)
│   │   ├── core/
│   │   │   ├── constants/
│   │   │   │   └── app_constants.dart
│   │   │   ├── localization/
│   │   │   │   ├── app_en.arb              # English localization template
│   │   │   │   ├── app_tr.arb              # Turkish localization bundle
│   │   │   │   ├── app_localizations.dart  # Generated localization delegate
│   │   │   │   ├── app_localizations_en.dart
│   │   │   │   └── app_localizations_tr.dart
│   │   │   ├── routing/
│   │   │   │   └── app_router.dart
│   │   │   └── theme/
│   │   │       └── app_theme.dart          # Material 3 Light Mode theme
│   │   ├── features/
│   │   │   └── home/
│   │   │       └── home_placeholder_screen.dart
│   │   └── main.dart                       # Entrypoint wrapped in ProviderScope
│   ├── test/
│   │   └── widget_test.dart                # EN & TR localization + Light Mode widget test
│   ├── .env.example                        # Client-only environment template (no service-role secrets)
│   ├── analysis_options.yaml
│   ├── l10n.yaml
│   └── pubspec.yaml
│
├── backend/
│   ├── .venv/                              # Isolated Python 3.12.10 virtual environment (git-ignored)
│   ├── alembic/
│   │   ├── versions/
│   │   │   └── .gitkeep
│   │   ├── env.py                          # Wired to SQLAlchemy 2.0 Base.metadata & Settings
│   │   └── script.py.mako
│   ├── app/
│   │   ├── api/
│   │   │   ├── __init__.py
│   │   │   ├── deps.py                     # DB session, current user, & Supabase RLS session dependencies
│   │   │   └── health.py                   # GET /health router
│   │   ├── core/
│   │   │   ├── __init__.py
│   │   │   ├── config.py                   # Pydantic Settings (.env loader)
│   │   │   ├── database.py                 # SQLAlchemy 2.0 AsyncEngine, AsyncSession, & RLS context helper
│   │   │   └── security.py                 # Supabase Auth JWT verification (HS256)
│   │   ├── models/
│   │   │   ├── __init__.py
│   │   │   └── base.py                     # SQLAlchemy 2.0 DeclarativeBase + PostgreSQL naming convention
│   │   ├── schemas/
│   │   │   ├── __init__.py
│   │   │   ├── auth.py                     # AuthenticatedUser schema
│   │   │   └── health.py                   # HealthResponse schema
│   │   ├── services/
│   │   │   └── __init__.py
│   │   ├── __init__.py
│   │   └── main.py                         # FastAPI application factory & CORS configuration
│   ├── tests/
│   │   ├── __init__.py
│   │   └── test_health.py                  # Health endpoint test
│   ├── .env.example                        # Backend environment template
│   ├── alembic.ini
│   ├── pytest.ini
│   └── requirements.txt
│
├── docs/
│   └── README.md
│
├── ENVIRONMENT_AUDIT_REPORT.md             # Preserved untouched
├── PHASE_1_MONOREPO_REPORT.md              # Phase 1 initialization report
├── .gitignore                              # Root monorepo ignore rules
└── README.md                               # Monorepo documentation
```

---

## 2. Flutter Dependencies and Resolved Versions

Resolved in `mobile/pubspec.lock` via `flutter pub get`:

| Package | Constraint in `pubspec.yaml` | Resolved Version | Purpose |
| :--- | :--- | :--- | :--- |
| `flutter_riverpod` | `^2.6.1` | `2.6.1` | State management |
| `supabase_flutter` | `^2.8.0` | `2.18.3` (`supabase 2.16.5`, `gotrue 2.27.3`) | Supabase client & Auth |
| `fl_chart` | `^0.70.2` | `0.70.2` | Charts & analytics visualization |
| `http` | `^1.2.2` | `1.6.0` | HTTP client for FastAPI communication |
| `flutter_localizations` | `sdk: flutter` | `0.0.0` (SDK) | Turkish (`tr`) & English (`en`) localization |
| `intl` | `any` | `0.20.3` | Internationalization formatting |
| `cupertino_icons` | `^1.0.8` | `1.0.9` | iOS icons |
| `flutter_lints` (dev) | `^6.0.0` | `6.0.0` | Static analysis rules |

---

## 3. Backend Dependencies and Resolved Versions

Installed inside `backend/.venv` via `pip install -r requirements.txt`:

| Package | Resolved Version | Purpose |
| :--- | :--- | :--- |
| `fastapi` | `0.115.6` | REST API framework |
| `uvicorn[standard]` | `0.34.0` (`httptools 0.9.0`, `watchfiles 1.3.0`) | ASGI server |
| `pydantic` / `pydantic-settings` | `2.10.4` / `2.7.1` | Schema validation & `.env` configuration |
| `SQLAlchemy` | `2.1.6` (`greenlet 3.5.6`) | Async ORM (`DeclarativeBase`, `AsyncSession`) |
| `alembic` | `1.20.1` | Database schema migrations |
| `asyncpg` | `0.32.0` | Async PostgreSQL driver for SQLAlchemy |
| `psycopg` / `psycopg-binary` | `3.3.6` / `3.3.6` | PostgreSQL v3 driver for Alembic |
| `supabase` | `2.16.0` | Supabase Python SDK |
| `PyJWT` / `cryptography` | `2.15.1` / `50.0.2` | Supabase Auth JWT verification |
| `httpx` | `0.28.1` | Async HTTP client & FastAPI `TestClient` |
| `pytest` / `pytest-asyncio` | `9.2.0` / `1.4.1.post1` | Backend test suite |

---

## 4. Python Interpreter and Virtual Environment Verification

- **Virtual Environment Path:** `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\backend\.venv`
- **Verified Interpreter:** `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\backend\.venv\Scripts\python.exe`
- **Verified Version:** `Python 3.12.10 (tags/v3.12.10:0cc8128, Apr 8 2025, 12:21:36) [MSC v.1943 64 bit (AMD64)]`

---

## 5. JDK and Gradle Compatibility Results

- **Active JDK Inspection:**
  - Bundled Android Studio JBR: `OpenJDK Runtime Environment (build 25.0.3+-15898627-b508.16)` at `C:\Program Files\Android\Android Studio\jbr\bin\java.exe`.
- **JDK 21 Availability Check (Reported Before Installing Anything):**
  - Scanned `C:\Program Files\Java`, `C:\Program Files\Eclipse Adoptium`, `C:\Program Files\Microsoft`, `C:\Program Files\Android`, `%USERPROFILE%\.gradle\jdks`, and `%USERPROFILE%\.jdks`.
  - **JDK 21 is not currently installed** on this machine; only OpenJDK `25.0.3` is present (and was left untouched).
- **Generated Android Build Tooling (`mobile/android/`):**
  - **Gradle Wrapper (`gradle-wrapper.properties`):** `gradle-9.3.1-all.zip`
  - **Android Gradle Plugin (`settings.gradle.kts`):** `com.android.application` version `9.1.0`
  - **Kotlin Gradle Plugin (`settings.gradle.kts`):** `org.jetbrains.kotlin.android` version `2.4.0`
  - **Java / Kotlin Bytecode Target (`app/build.gradle.kts`):** `JavaVersion.VERSION_17` / `JvmTarget.JVM_17`
- **`flutter analyze --suggestions` Compatibility Result:**
  ```text
  ┌───────────────────────────────────────────────────────────────────────────┐
  │ General Info                                                              │
  │ [√] App Name: calori_mobile                                               │
  │ [√] Supported Platforms: android, ios                                     │
  │ [√] Is Flutter Package: yes                                               │
  │ [√] Uses Material Design: yes                                             │
  │ [√] Is Plugin: no                                                         │
  │ [√] Java/Gradle/KGP/Android Gradle Plugin: compatible java/gradle/agp/kgp │
  └───────────────────────────────────────────────────────────────────────────┘
  ```

---

## 6. Flutter Analysis and Test Results

- **`flutter analyze`:**
  ```text
  Analyzing mobile...
  No issues found!
  ```
- **`flutter test` (`mobile/test/widget_test.dart`):**
  ```text
  00:00 +0: CaloriApp renders English and Turkish localizations in Light Mode
  00:00 +1: All tests passed!
  ```

---

## 7. Backend Test and Live Endpoint Results

- **`pytest` (`backend/tests/test_health.py`):**
  ```text
  tests/test_health.py::test_health_endpoint_returns_ok PASSED [100%]
  1 passed in 0.57s
  ```
- **Live Uvicorn `GET /health` Verification:**
  ```json
  {"status":"ok","service":"CALORI API","version":"0.1.0","environment":"development"}
  ```

---

## 8. Git Status

Repository initialized at `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\.git` with no commits created yet. `.venv/`, `__pycache__/`, `.pytest_cache/`, `mobile/.dart_tool/`, `mobile/build/`, `mobile/android/local.properties`, and `.env` files are excluded via `.gitignore`:

```text
On branch master

No commits yet

Untracked files:
	.gitignore
	ENVIRONMENT_AUDIT_REPORT.md
	PHASE_1_MONOREPO_REPORT.md
	README.md
	backend/
	docs/
	mobile/
```

---

## 9. Remaining Issues and Recommended Next Steps

1. **Optional Side-by-Side JDK 21 LTS Installation:**
   - Although `flutter analyze --suggestions` reports `[√] compatible java/gradle/agp/kgp` with Gradle `9.3.1` and OpenJDK `25.0.3`, JDK 21 is not currently installed. If desired, Eclipse Temurin JDK 21 can be installed side-by-side and configured via `flutter config --jdk-dir` without modifying JDK 25.
2. **Initial Git Commit:**
   - Once Phase 1 is approved, stage the untracked files and create the initial commit.
3. **Phase 2 Readiness:**
   - Ready to proceed to Phase 2 (domain models, Supabase project connection, authentication flow, or UI screens) upon approval.
