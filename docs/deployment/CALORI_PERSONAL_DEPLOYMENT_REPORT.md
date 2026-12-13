# CALORI — Personal Staging Deployment & Samsung Galaxy Tab Handover Report

**Date:** 2026-11-20 | **Status:** **LOCAL ARTIFACTS & PREFLIGHT COMPLETE — WAITING ON OWNER CLOUD AUTH & USB TABLET CONNECTION**

1. **Staging Supabase Project Status:** **BLOCKED (Owner Action Required)** — No Supabase CLI/auth session on host. Existing live project `CALORI_EU` (`doegvbywipueeyjromer`) was **NEVER** accessed or modified.
2. **Staging Database Migration Revision:** Not applied yet (local isolated PG17 verified at `0008_prod_dob_consent_indexes`).
3. **Backend Hosting Provider:** Recommended $0 free tier: **Render** (Docker from GitHub using `backend/Dockerfile`) — **BLOCKED (Owner Login Required)**.
4. **HTTPS Backend URL:** Pending owner staging deployment (`https://<YOUR-STAGING-HOST>`).
5. **Backend Health Status:** Local `/health` & `/ready` verified in pytest; remote staging **BLOCKED**.
6. **Authentication Status:** Callback `com.calori.app://auth-callback` verified in Android merged release manifest and iOS `Info.plist`; remote staging Supabase Auth **BLOCKED**.
7. **Android APK Locations (Local):**
   - Debug APK: `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\mobile\build\app\outputs\flutter-apk\app-debug.apk` (`158.13 MB`)
   - Test-Signed Release APK (Placeholder URLs — rebuild once staging URLs exist): `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\mobile\build\app\outputs\flutter-apk\app-release.apk` (`62.66 MB`)
8. **APK SHA-256 Checksums:**
   - `app-debug.apk`: `53EA2CC3F089CFA918D55D95B8D916B5517AB2FC010EE553B8319B5E053F2E12`
   - `app-release.apk`: `DFB8B108F28AB8CCFC0C26C20964198A5172969C274D5F7BE7EB1A9BF977224D`
9. **Signing Status:** Local test-signed (debug key fallback; `mobile/android/key.properties` absent — **NOT production-signed**).
10. **Tablet Installation Status:** **NOT INSTALLED** (`adb devices -l` returned 0 attached devices).
11. **Physical Device Test Results:** **NOT EXECUTED** (tablet not connected via ADB).
12. **Flutter Test Results:** `flutter analyze`: `0 issues`; `flutter test`: `269 passed, 0 failed` (`exit 0`).
13. **Backend Test Results:** Full suite: `283 passed, 8 skipped, 0 failed` (`exit 0`); targeted regression: `13 passed, 0 failed`.
14. **Security Status:** `0` real secrets in repo, `0` tracked `.env`/keystore files, release manifest verified `allowBackup="false"`, `usesCleartextTraffic="false"`, HTTPS-only `network_security_config.xml`, loopback/emulator URLs blocked in release.
15. **AI Activation Status:** **DISABLED** (`VISION_PROVIDER_ENABLED=false`, `VISION_LIVE_CALLS_ENABLED=false`, `$0.00` budget).
16. **Costs Incurred:** **`$0.00`**.
17. **Free-Tier Limitations:** Supabase Free pauses DB after 7 days idle (500 MB storage, no PITR, strict default SMTP limits); Render Free spins down after ~15 min idle (30–60s cold start). Not production-grade SLA.
18. **Remaining Manual Owner Actions:**
    - Create `CALORI-STAGING` on Supabase Free Tier and set redirect URL `com.calori.app://auth-callback`.
    - Run `alembic upgrade head` against `CALORI-STAGING` only.
    - Deploy `backend/Dockerfile` on Render Free Tier with `CALORI-STAGING` env vars.
    - Rebuild `app-release.apk` with the real staging `--dart-define` values and connect Samsung Galaxy Tab via USB debugging (or transfer APK manually).
19. **Backup & Recovery Instructions:** Trigger manual Supabase backup/snapshot before migrations; verify restore on a disposable DB before any schema change.
20. **How to Rebuild:** See `research/deployment/04_samsung_tablet_installation.md`.
