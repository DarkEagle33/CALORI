# CALORI Deployment — 01: Preflight & Infrastructure Discovery

**Date:** 2026-11-20 | **Workspace:** `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI`

## 1. Local Environment Audit
| Tool / Component | Status | Observed Version / Path |
| :--- | :--- | :--- |
| **OS** | Available | Windows 11 (`Microsoft Windows NT 10.0.26200.0`) |
| **Python** | Available | `Python 3.12.10` (`backend/.venv/Scripts/python.exe`) |
| **Flutter / Dart** | Available | `Flutter 3.47.7 (stable)`, Dart `^3.13.5` |
| **Isolated PostgreSQL 17** | Running | `PostgreSQL 17.2` on `127.0.0.1:54329` (Local Alembic head: `0008_prod_dob_consent_indexes`) |
| **Android SDK / ADB** | Available | `C:\Users\vahat\AppData\Local\Android\Sdk\platform-tools\adb.exe` |
| **Connected Android Devices** | **NONE** | `adb devices -l` returned empty device list (Samsung Galaxy Tab not connected via USB/ADB) |
| **Docker CLI** | **NOT FOUND** | Not installed on workstation |
| **Supabase CLI** | **NOT FOUND** | Not installed; no authenticated Supabase CLI session |
| **Hosting CLIs (`railway`, `flyctl`, `gcloud`, `render`, `gh`)** | **NOT FOUND** | None installed or authenticated on workstation |

## 2. Safety Verification
- Existing live Supabase project `CALORI_EU` (`doegvbywipueeyjromer` / `https://doegvbywipueeyjromer.supabase.co`): **UNTOUCHED** (`0` connections, `0` queries).
- AI provider flags: `VISION_PROVIDER_ENABLED=false`, `VISION_LIVE_CALLS_ENABLED=false`, budget `$0.00`.
- Phase 2.5.2 Energy Engine: **FROZEN & UNTOUCHED**.
