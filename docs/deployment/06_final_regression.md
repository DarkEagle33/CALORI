# CALORI Deployment — 06: Final Regression & Verification Summary

**Date:** 2026-11-20

| Layer | Check | Status | Exact Result |
| :--- | :--- | :--- | :--- |
| **Local Backend + PG17** | `pytest backend/tests/ -v` | **PASS** | `283 passed, 8 skipped, 0 failed` (`exit 0`; Alembic head `0008_prod_dob_consent_indexes`) |
| **Local Flutter** | `flutter analyze` & `flutter test` | **PASS** | `0 issues`, `269 passed, 0 failed` (`exit 0`) |
| **Local Android Build** | `flutter build apk --debug` & `--release` | **PASS (Config Validation)** | `app-debug.apk` (`158.13 MB`) & test-signed `app-release.apk` (`62.66 MB`, R8 + HTTPS-only manifest verified) |
| **Staging Server (`/health`, `/ready`, Auth, Isolation)** | Live HTTPS checks | **BLOCKED** | Staging Supabase & HTTPS backend not yet provisioned |
| **Physical Samsung Galaxy Tab** | ADB install & 23-step device test | **BLOCKED** | `adb devices -l` empty (tablet not connected via USB) |
