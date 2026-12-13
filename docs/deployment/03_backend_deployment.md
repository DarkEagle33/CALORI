# CALORI Deployment — 03: HTTPS Backend Hosting Deployment

**Date:** 2026-11-20 | **Status:** **BLOCKED — REQUIRES OWNER LOGIN ON FREE-TIER HOST (e.g., Render)**

## 1. Exact Blocker
No cloud hosting CLI (`render`, `railway`, `flyctl`, `gcloud`) or authenticated hosting account is available on this workstation, and `docker` CLI is not installed locally.

## 2. Recommended $0 Free-Tier Deployment Path (Render Web Service from GitHub + `backend/Dockerfile`)
1. Push the CALORI repository (ensuring `.env`, `key.properties`, `*.jks` remain untracked) to a private GitHub repository.
2. Open `https://dashboard.render.com` → **New → Web Service** → connect your private repo:
   - **Root Directory:** `backend`
   - **Runtime:** `Docker` (uses `backend/Dockerfile`, non-root user `calori`, port `8000`)
   - **Instance Type:** **Free ($0/mo)**
   - **Health Check Path:** `/health`
3. Enter these exact environment variables directly in Render's **Environment** dashboard (never paste secrets in chat):
   - `APP_ENV=staging` *(or `production` once commercial Kibo/Vision is not needed)*
   - `DEBUG=false`
   - `DATABASE_URL` *(asyncpg URL to `CALORI-STAGING`)*
   - `DATABASE_SYNC_URL` *(psycopg URL to `CALORI-STAGING`)*
   - `SUPABASE_URL` (`https://<NEW_STAGING_PROJECT_REF>.supabase.co`)
   - `SUPABASE_ANON_KEY` *(public anon key of `CALORI-STAGING`)*
   - `SUPABASE_SERVICE_ROLE_KEY` *(service-role key of `CALORI-STAGING`, backend-only)*
   - `SUPABASE_JWT_AUDIENCE=authenticated`
   - `CORS_ORIGINS=["https://<YOUR-RENDER-HOST>.onrender.com"]`
   - `VISION_PROVIDER=mock` *(or `gemini` with flags disabled)*
   - `VISION_PROVIDER_ENABLED=false`
   - `VISION_LIVE_CALLS_ENABLED=false`
   - `ALLOW_MOCK_VISION=false` *(in `production`)*
4. After deploy succeeds, verify:
   - `GET https://<YOUR-RENDER-HOST>.onrender.com/health` → `200 OK` (`status: "ok"`)
   - `GET https://<YOUR-RENDER-HOST>.onrender.com/ready` → `200 OK` (`status: "ready"`, `database: "ok"`)

## 3. Free-Tier Limitations
- Free web services (e.g., Render Free) spin down after ~15 minutes of inactivity, causing a 30–60 second cold start on the first request after idle. Monthly free compute hours are capped; not production-grade SLA.
