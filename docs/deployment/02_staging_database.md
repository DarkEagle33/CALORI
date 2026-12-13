# CALORI Deployment — 02: Staging Supabase Database & Auth Provisioning

**Date:** 2026-11-20 | **Status:** **BLOCKED — REQUIRES OWNER LOGIN IN SUPABASE DASHBOARD**

## 1. Exact Blocker
No `supabase` CLI or authenticated Supabase cloud session is available on this workstation. Per security rules, the existing live project `CALORI_EU` (`doegvbywipueeyjromer`) was **never** accessed or reused.

## 2. Exact Owner Action Required (Supabase Dashboard — Free Tier)
1. Open `https://supabase.com/dashboard` and sign in directly.
2. Click **New Project** → Name: `CALORI-STAGING` → Plan: **Free ($0/mo)** → Region: nearest EU region → PostgreSQL 17 → set a strong new database password (do **not** reuse `CALORI_EU` password).
3. In `CALORI-STAGING` → **Authentication → URL Configuration**:
   - **Site URL:** `com.calori.app://auth-callback`
   - **Redirect URLs:** add `com.calori.app://auth-callback`
4. In **Authentication → Providers**: ensure **Email** (Email/Password) is enabled.
5. Once `CALORI-STAGING` is active, run Alembic locally against **only** the new staging DB (never `doegvbywipueeyjromer`):
   ```powershell
   $env:ALEMBIC_TARGET_ENV="production"
   $env:SUPABASE_PROJECT_REF="<NEW_STAGING_PROJECT_REF>"
   $env:DATABASE_SYNC_URL="postgresql+psycopg://postgres.<NEW_STAGING_PROJECT_REF>:<STAGING_DB_PASSWORD>@<STAGING_POOLER_HOST>:5432/postgres"
   cd backend
   .\.venv\Scripts\alembic.exe upgrade head
   ```
6. Verify `alembic current` reports `0008_prod_dob_consent_indexes (head)`.

## 3. Supabase Free-Tier Limitations
- Free-tier databases pause automatically after 7 days of inactivity and have 500 MB DB storage, limited built-in SMTP email rate limits (typically 2 emails/hour on default SMTP), and no Point-in-Time Recovery (PITR). Not production-grade SLA.
