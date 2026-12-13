# CALORI Deployment — 05: Daily-Use Feature Acceptance (Staging & Tablet)

**Date:** 2026-11-20 | **Staging Server Status:** **BLOCKED (Not Provisioned Yet)** | **Real AI Vision:** **DISABLED (`$0.00`)**

| # | Daily-Use Workflow | Local Automated Evidence | Live Staging Server Test | Physical Samsung Galaxy Tab |
| :--- | :--- | :--- | :--- | :--- |
| 1–4 | Registration, Email Auth, Login, Session Restore | PASS (Unit/Widget) | BLOCKED (Needs `CALORI-STAGING`) | NOT EXECUTED |
| 5–7 | 18+ Onboarding, Profile, Goals | PASS (E2E Journey A, Flutter) | BLOCKED | NOT EXECUTED |
| 8–9 | Manual Nutrition Logging & Dashboard | PASS (E2E Journey B, Flutter) | BLOCKED | NOT EXECUTED |
| 10–11 | AI Food Draft (Mock) & Explicit Confirmation | PASS (E2E Journey C, PG17) | BLOCKED (Real AI Vision: **DISABLED**) | NOT EXECUTED |
| 12–15 | Workouts, Walking, Cardio, Sport | PASS (E2E Journeys D & E) | BLOCKED | NOT EXECUTED |
| 16 | Kibo Companion (Mock) | PASS (E2E Journey F, `test_kibo`) | BLOCKED (Commercial LLM: **DISABLED**) | NOT EXECUTED |
| 17–18 | Logout & Cross-User Isolation | PASS (PG17 RLS, Flutter) | BLOCKED | NOT EXECUTED |
