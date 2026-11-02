# Fitness & Nutrition App — Development Environment Audit Report

**Audit Date:** 2026-11-02 (Updated after Git installation)  
**Workspace:** `c:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI`  
**Plugin Status:** Official **Dart and Flutter** plugin installed and active.

---

## 1. Environment Summary

- **Operating System:** Microsoft Windows 11 (25H2, Build `10.0.26200.9711`, locale `tr-TR`)
- **Git Status (Resolved):** Git for Windows `2.56.0.windows.4` (`C:\Program Files\Git\cmd\git.exe`) is installed and active on the system `PATH`.
- **Flutter & Dart Status (Resolved):** Flutter `3.47.7` (stable) and Dart `3.13.5` (stable) both run cleanly from the command line. The previous `dart --version` failure caused by a missing `git` binary is completely resolved.
- **Android Development Status:** Fully configured (`[√]` in `flutter doctor -v`). Android SDK `36.0.0`, Platform `android-37.2`, Android Studio bundled OpenJDK `25.0.3`, accepted Android licenses, and the `Medium_Phone_API_37.0` Android Emulator are ready for mobile development.
- **Python Backend Status:** Python `3.12.10` (`python` on `PATH`, `pip 25.0.1`) and Python `3.14.7` (via `py` launcher) are installed. Core web packages (`fastapi`, `uvicorn`, `pydantic`, `pydantic-settings`, `python-dotenv`, `httpx`) are available globally in Python 3.12, while database/ORM packages (`sqlalchemy`, `alembic`, `asyncpg`, `psycopg`, `supabase`, `pyjwt`) will be installed into an isolated project virtual environment (`backend/.venv`).

---

## 2. Existing Project Structure

The workspace directory `c:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI` currently contains only this audit report file:

```text
c:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\
└── ENVIRONMENT_AUDIT_REPORT.md
```

| Component | Existing State | Details |
| :--- | :--- | :--- |
| **Git Repository (`.git/`)** | Not initialized | Ready to initialize with `git init` |
| **Flutter Project (`mobile/`)** | Not initialized | No `pubspec.yaml`, `lib/`, `android/`, or `ios/` directories yet |
| **Python Backend Project (`backend/`)** | Not initialized | No `.venv/`, `requirements.txt`, `app/`, or `alembic.ini` yet |
| **Supabase Configuration** | Not present | No `.env` or `supabase/` configuration files yet |

---

## 3. Installed Tool Versions

| Tool / Component | Status | Verified Version & Path |
| :--- | :--- | :--- |
| **Git** | **Verified** | `2.56.0.windows.4` (`C:\Program Files\Git\cmd\git.exe`) |
| **Flutter SDK** | **Verified** | `3.47.7` (channel `stable`, revision `abaf9c5237`, at `C:\flutter`) |
| **Dart SDK** | **Verified** | `3.13.5` (stable, `windows_x64`) — `dart --version` succeeds cleanly |
| **DevTools** | **Verified** | `2.60.0` |
| **Android SDK & Build Tools** | **Verified** | SDK `36.0.0`, Platform `android-37.2`, all licenses accepted (`C:\Users\vahat\AppData\Local\Android\sdk`) |
| **Android Emulator** | **Verified** | `37.2.12.0` — 1 AVD available: `Medium_Phone_API_37.0` (Android API 37.0) |
| **Java / JDK** | **Verified** | OpenJDK `25.0.3` (`C:\Program Files\Android\Android Studio\jbr\bin\java`) |
| **Python (Default on `PATH`)** | **Verified** | `3.12.10` (64-bit) with `pip 25.0.1` |
| **Python (`py` launcher)** | **Verified** | `3.14.7` (default in `py`) and `3.12.10` (`py -3.12`) |
| **Chrome / Edge (Web)** | **Verified** | Chrome `156.0.8078.76`, Edge `156.0.4314.50` |
| **Official Dart & Flutter Plugin** | **Verified** | Installed and active in Antigravity |
| **Visual Studio (C++ workload)** | Not installed | Only needed for native Windows desktop apps; not needed for Android/iOS |
| **Docker / Supabase CLI / psql** | Not installed | Optional; not required when connecting to a hosted Supabase PostgreSQL & Auth project |

---

## 4. Missing Requirements (To Be Installed During Project Initialization)

### Python Backend (`backend/`)
- **Already Present in Global Python 3.12:** `fastapi 0.115.6`, `uvicorn 0.34.0`, `pydantic 2.10.4`, `pydantic-settings 2.7.1`, `python-dotenv 1.0.1`, `python-multipart 0.0.18`, `httpx 0.28.1`
- **To Be Installed in `backend/.venv` (Python 3.12):**
  - `fastapi`, `uvicorn[standard]`, `pydantic`, `pydantic-settings`, `python-dotenv`
  - `sqlalchemy[asyncio]` (ORM)
  - `alembic` (Database migrations)
  - `asyncpg` & `psycopg[binary]` (PostgreSQL drivers for async runtime and Alembic)
  - `supabase` & `pyjwt[crypto]` (Supabase client and Auth JWT validation)

### Flutter Mobile (`mobile/`)
- **To Be Added in `mobile/pubspec.yaml`:**
  - `flutter_riverpod` (State management)
  - `supabase_flutter` (Supabase client & Auth)
  - `fl_chart` (Nutrition & fitness progress charts)
  - `flutter_localizations` (SDK) & `intl` (Turkish `tr` and English `en` localization)
  - `http` or `dio` (FastAPI backend integration)

### Supabase Project Credentials
- Cloud Supabase project credentials (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_JWT_SECRET`, and PostgreSQL `DATABASE_URL`) stored in `.env` files (with `.env.example` templates committed).

---

## 5. Potential Compatibility Issues

1. **Python 3.12 Virtual Environment Selection:**
   - Because both Python `3.12.10` and `3.14.7` exist on the machine, we will explicitly use `python -m venv backend/.venv` (Python `3.12.10`) so all PostgreSQL and SQLAlchemy C-extension packages (`asyncpg`, `greenlet`, `psycopg[binary]`) install from prebuilt Windows wheels without needing Visual Studio C++ Build Tools.
2. **OneDrive Sync Folder (`c:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI`):**
   - Because the workspace is inside a OneDrive-synced folder, OneDrive may occasionally lock transient build files inside `mobile/build/`, `mobile/.dart_tool/`, or `backend/.venv/`. If file-lock errors occur during builds, excluding those directories from sync or moving the workspace outside OneDrive is recommended.
3. **iOS Target on Windows:**
   - The `ios/` folder and cross-platform Dart code will be generated and maintained here, while local compilation/debugging will run on the configured Android Emulator (`Medium_Phone_API_37.0`) or Web.

---

## 6. Recommended Next Steps

1. Initialize the root Git repository (`git init`) and create a comprehensive `.gitignore` (excluding `.venv/`, `build/`, `.dart_tool/`, `.env`, etc.).
2. Scaffold the monorepo structure:
   - **`mobile/`** — Flutter project (Android & iOS, Light Mode theme, Turkish & English localization, Riverpod, Supabase Auth, FL Chart).
   - **`backend/`** — Python 3.12 virtual environment (`.venv`), FastAPI app structure, SQLAlchemy 2.0 + Alembic configuration, Supabase Auth dependency setup, and `.env.example`.
