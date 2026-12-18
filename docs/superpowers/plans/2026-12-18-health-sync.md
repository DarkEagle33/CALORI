# CALORI Health & Steps Sync Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Synchronize daily step counts and walking/activity calories burned from Google Health Connect (Android) and CoreMotion `CMPedometer` (iOS, Sideloadly-compatible) into CALORI's Physical Activities screen and backend `DailyActivityLog`.

**Architecture:** Android reads `STEPS`, `DISTANCE_DELTA`, and `ACTIVE_ENERGY_BURNED` via the Flutter `health` package (Health Connect). iOS reads hardware `CMPedometer` step count and distance via a native Swift `MethodChannel` (`com.calori.app/ios_motion`) without requiring a paid Apple Developer HealthKit entitlement, computing walking calories from user body weight. Both platforms persist per-date snapshots locally in `SharedPreferences` and upsert a single deduplicated daily walking entry via `POST /api/v1/activities/sync`.

**Tech Stack:** FastAPI + SQLAlchemy 2.0 + Pydantic v2 (Python), Flutter + Riverpod + `health` plugin (Android Health Connect), Swift `CoreMotion` `CMPedometer` (iOS).

**Spec:** `docs/superpowers/specs/2026-12-18-health-sync-design.md`

## Global Constraints

- **No iOS HealthKit entitlement:** Never add `com.apple.developer.healthkit` or `Runner.entitlements`; iOS must remain buildable and installable via unsigned IPA (Sideloadly / AltStore).
- **No database migration:** Reuse existing `daily_activity_logs` table columns (`source`, `external_sync_id`, `external_origin`, `gross_energy_kcal`) and existing unique index `uq_daily_activity_logs_external_sync`.
- **Android minimum SDK:** `minSdk = 26` for Health Connect; `MainActivity` must extend `FlutterFragmentActivity`.
- **Network security preserved:** `AndroidManifest.xml` must keep `INTERNET` permission and `usesCleartextTraffic="false"`; `Info.plist` must keep `NSAppTransportSecurity` with `NSAllowsLocalNetworking=true` and no `NSAllowsArbitraryLoads`.
- **Bilingual UI (TR / EN):** All new UI labels must respect `Localizations.localeOf(context).languageCode == 'tr'`.

## Review Focus

1. **Zero steps / no activity recorded yet today:** Do not send a `duration_minutes = 0` payload to backend (DB CHECK constraint `duration_minutes > 0`); display 0 steps and 0 kcal cleanly on-device and skip backend upsert when `steps == 0` and `caloriesKcal == 0`.
2. **Health Connect returns steps > 0 but active energy == 0 (no calorie provider connected):** Fall back to `WalkingCalorieEstimator` using distance/steps and user weight (default 70 kg) and mark `isCalorieEstimated = true`.
3. **Repeated syncs on the same day (mid-day -> evening):** Backend `POST /api/v1/activities/sync` must update the existing `(user_id, source, external_sync_id)` row in-place rather than inserting a duplicate or throwing a unique-constraint error.
4. **iOS date older than 7 days (`CMPedometer` hardware retention limit):** Gracefully fall back to the local cached `DailyHealthSnapshot` for that date without crashing or wiping previously cached steps.
5. **Permission denied or Health Connect not installed on Android:** Surface a clear localized status message in the Health Sync card without throwing unhandled exceptions or breaking `ActivityScreen`.

---

### Task 1: Backend Idempotent Health Sync Upsert Endpoint

**Files:**
- Modify: `backend/app/schemas/activity.py`
- Modify: `backend/app/services/activity_service.py`
- Modify: `backend/app/api/v1/activity.py`
- Test: `backend/tests/test_activity_api.py`

**Interfaces:**
- Produces:
  - `DailyActivitySyncUpsert` Pydantic schema in `backend/app/schemas/activity.py`
  - `upsert_synced_activity_log(session: AsyncSession, user_id: uuid.UUID, data: DailyActivitySyncUpsert) -> DailyActivityLog` in `backend/app/services/activity_service.py`
  - `POST /api/v1/activities/sync` returning `DailyActivityResponse` (HTTP 200)

- [ ] **Step 1: Write failing API tests for `POST /api/v1/activities/sync`**
  Add tests to `backend/tests/test_activity_api.py`:
  - `test_sync_activity_creates_and_updates_idempotently`: POSTs `source="health_connect"`, `external_sync_id="daily_walk_2026-12-18"`, `duration_minutes=40`, `gross_energy_kcal=210.5`; asserts 200 and persisted fields; POSTs again with same `external_sync_id` and `duration_minutes=75`, `gross_energy_kcal=390.0`; asserts same `id`, updated values, and total row count == 1.
  - `test_sync_activity_rejects_manual_source`: POSTs `source="manual"` and asserts HTTP 422.
  - `test_sync_activity_isolates_users`: User A and User B sync the same `external_sync_id` (`daily_walk_2026-12-18`) and each gets their own distinct record.

- [ ] **Step 2: Run pytest to verify the new tests fail**
  Run: `backend\.venv\Scripts\python.exe -m pytest backend/tests/test_activity_api.py -k "sync_activity" -v`
  Expected: FAIL (404 Not Found).

- [ ] **Step 3: Implement `DailyActivitySyncUpsert`, `upsert_synced_activity_log`, and `POST /api/v1/activities/sync`**
  - In `backend/app/schemas/activity.py`: add `DailyActivitySyncUpsert` restricting `source` to `("apple_health", "health_connect")`, requiring non-blank `external_sync_id` (max 256), optional `external_origin` (max 255), `log_date`, `activity_category` (default `"walking"`), `activity_label`, `duration_minutes` (`> 0, <= 1440`), optional `gross_energy_kcal` (`>= 0`).
  - In `backend/app/services/activity_service.py`: implement `upsert_synced_activity_log` querying `DailyActivityLog` by `(user_id, source, external_sync_id)`; update fields in place if found, else create new `DailyActivityLog`.
  - In `backend/app/api/v1/activity.py`: register `@router.post("/sync", response_model=DailyActivityResponse, status_code=status.HTTP_200_OK)`.

- [ ] **Step 4: Run pytest to verify all activity API tests pass**
  Run: `backend\.venv\Scripts\python.exe -m pytest backend/tests/test_activity_api.py -v`
  Expected: All tests PASS.

---

### Task 2: Native Platform Setup (Android Health Connect & iOS CoreMotion)

**Files:**
- Modify: `mobile/pubspec.yaml`
- Modify: `mobile/android/app/build.gradle.kts`
- Modify: `mobile/android/app/src/main/kotlin/com/calori/calori_mobile/MainActivity.kt`
- Modify: `mobile/android/app/src/main/AndroidManifest.xml`
- Modify: `mobile/ios/Runner/Info.plist`
- Modify: `mobile/ios/Runner/AppDelegate.swift`
- Test: `mobile/test/core/network/manifest_verification_test.dart`

**Interfaces:**
- Produces:
  - `health` package installed in `mobile/pubspec.yaml`
  - Android Health Connect permissions & `FlutterFragmentActivity`
  - iOS `MethodChannel('com.calori.app/ios_motion')` exposing `isAvailable` (`bool`) and `queryDay` (`{startMs: int, endMs: int}` -> `{steps: int, distanceMeters: double}`)

- [ ] **Step 1: Add `health` dependency to `mobile/pubspec.yaml` and run `flutter pub get`**
  Run: `cd mobile; flutter pub add health`
  Expected: Resolves cleanly with Dart SDK `^3.13.5` and updates `pubspec.lock`.

- [ ] **Step 2: Configure Android for Google Health Connect**
  - `mobile/android/app/build.gradle.kts`: set `minSdk = 26`.
  - `mobile/android/app/src/main/kotlin/com/calori/calori_mobile/MainActivity.kt`: extend `FlutterFragmentActivity`.
  - `mobile/android/app/src/main/AndroidManifest.xml`: add `ACTIVITY_RECOGNITION`, `android.permission.health.READ_STEPS`, `android.permission.health.READ_ACTIVE_CALORIES_BURNED`, `android.permission.health.READ_DISTANCE`; add `ACTION_SHOW_PERMISSIONS_RATIONALE` and `VIEW_PERMISSION_USAGE` intent-filters; add `<package android:name="com.google.android.apps.healthdata"/>` under `<queries>`.

- [ ] **Step 3: Configure iOS for CoreMotion (`CMPedometer`) without HealthKit entitlement**
  - `mobile/ios/Runner/Info.plist`: add `NSMotionUsageDescription`.
  - `mobile/ios/Runner/AppDelegate.swift`: register `FlutterMethodChannel(name: "com.calori.app/ios_motion", binaryMessenger: ...)` handling `isAvailable` and `queryDay(startMs, endMs)` using `CMPedometer`.

- [ ] **Step 4: Run manifest verification test to confirm security invariants remain intact**
  Run: `cd mobile; flutter test test/core/network/manifest_verification_test.dart`
  Expected: PASS.

---

### Task 3: Flutter Health Data Source, Calorie Estimator, Repository Sync & Controller

**Files:**
- Create: `mobile/lib/features/activity/domain/health_data_source.dart`
- Modify: `mobile/lib/features/activity/domain/activity_models.dart`
- Modify: `mobile/lib/features/activity/domain/activity_repository.dart`
- Modify: `mobile/lib/features/activity/domain/remote_activity_repository.dart`
- Modify: `mobile/lib/features/activity/application/health_sync_controller.dart`
- Test: `mobile/test/features/activity/health_sync_controller_test.dart`

**Interfaces:**
- Consumes: `POST /api/v1/activities/sync` (Task 1), `health` package & `com.calori.app/ios_motion` channel (Task 2)
- Produces:
  - `DailyHealthSnapshot` (`dateKey`, `steps`, `distanceMeters`, `caloriesKcal`, `estimatedWalkingMinutes`, `source`, `isCalorieEstimated`, `lastSyncedIso`)
  - `WalkingCalorieEstimator.estimate({required int steps, double? distanceMeters, required double weightKg})`
  - `HealthDataSource` interface + `healthDataSourceProvider`
  - `ActivityRepository.syncActivity(...)`
  - `HealthSyncController` with `connectAndSync`, `syncDateIfConnected`, `disconnect`, and `snapshotForDate(String dateKey)`

- [ ] **Step 1: Write failing unit tests in `mobile/test/features/activity/health_sync_controller_test.dart`**
  Cover:
  - `WalkingCalorieEstimator` with distance vs. steps-only vs. zero steps.
  - `HealthSyncController.connectAndSync` fetches today + yesterday, caches snapshots in `SharedPreferences`, and calls `syncActivity` with deterministic `externalSyncId = 'daily_walk_$dateKey'`.
  - Fallback calorie estimation when Health Connect returns `steps > 0` and `activeEnergyKcal == 0`.
  - Skipping backend upsert when `steps == 0` and `caloriesKcal == 0`.
  - Permission denied sets user-facing error state without throwing.
  - Preserving cached snapshot when iOS CoreMotion returns null/unavailable for dates older than 7 days.

- [ ] **Step 2: Run test to verify it fails**
  Run: `cd mobile; flutter test test/features/activity/health_sync_controller_test.dart`
  Expected: FAIL (missing classes/methods).

- [ ] **Step 3: Implement `health_data_source.dart`, `ActivityRepository.syncActivity`, and `HealthSyncController`**
  - Implement `DailyHealthSnapshot`, `WalkingCalorieEstimator`, `HealthDataSource`, `AndroidHealthConnectDataSource`, `IosCoreMotionDataSource`, `UnsupportedPlatformHealthDataSource`.
  - Add `externalSyncId`, `externalOrigin`, and `toSyncPayload()` to `DailyActivity`; add `syncActivity(...)` to `ActivityRepository`, `LocalDevelopmentActivityRepository`, and `RemoteDailyActivityRepository`.
  - Upgrade `HealthSyncController` and `HealthSyncState` with per-date snapshot map, loading/error states, and backend sync callback.

- [ ] **Step 4: Run Flutter unit tests**
  Run: `cd mobile; flutter test test/features/activity/health_sync_controller_test.dart test/features/activity/activity_model_test.dart test/features/activity/remote_activity_repository_test.dart`
  Expected: All PASS.

---

### Task 4: Fiziksel Aktiviteler & Profil UI Integration + Full Verification

**Files:**
- Create: `mobile/lib/features/activity/presentation/health_sync_summary_card.dart`
- Modify: `mobile/lib/features/activity/activity_screen.dart`
- Modify: `mobile/lib/features/profile/profile_screen.dart`
- Test: `mobile/test/features/activity/activity_screen_test.dart`

**Interfaces:**
- Consumes: `healthSyncProvider`, `HealthSyncState`, `DailyHealthSnapshot`, `activityControllerProvider`, `onboardingControllerProvider`, `analyticsControllerProvider`
- Produces:
  - `HealthSyncSummaryCard` widget displaying platform connection prompt or daily steps, 10,000-step progress bar, walking/activity calories burned (`kcal`), distance (`km`), last synced time, and manual sync button.

- [ ] **Step 1: Write failing widget tests in `mobile/test/features/activity/activity_screen_test.dart`**
  Add tests:
  - Renders Health Sync connect prompt card when not connected.
  - Renders synced steps (`7,840`), walking/activity calories (`312 kcal`), and distance when connected with a snapshot for the selected date.

- [ ] **Step 2: Run widget test to verify new tests fail**
  Run: `cd mobile; flutter test test/features/activity/activity_screen_test.dart`
  Expected: FAIL.

- [ ] **Step 3: Implement `HealthSyncSummaryCard`, integrate into `ActivityScreen` and `ProfileScreen`**
  - Build `HealthSyncSummaryCard` following `CaloriThemeTokens` and `PremiumSectionCard` visual language.
  - Convert `ActivityScreen` to `ConsumerStatefulWidget` (or trigger sync on init/date change/refresh) so connected users automatically sync on screen open, date change, and pull-to-refresh, then reload activities when a backend upsert occurs.
  - Update `ProfileScreen` "Sağlık Bağlantısı" bento card to trigger real `connectAndSync` or show connection status / sync now / disconnect dialog.

- [ ] **Step 4: Run full verification suite (Backend + Mobile)**
  - Run: `backend\.venv\Scripts\python.exe -m pytest backend/tests/test_activity_api.py -v`
  - Run: `cd mobile; flutter analyze`
  - Run: `cd mobile; flutter test`
  Expected: Zero analyzer errors, all backend and mobile tests PASS.
