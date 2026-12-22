# CALORI — iOS Interactive Workout Live Activity & Lock Screen Redesign

**Date:** 2026-12-22
**Target Platform:** iPhone (iOS 16.2+ Live Activity, iOS 17.0+ 1-Tap Interactive Lock Screen & Dynamic Island, with enhanced iOS Notification fallback)
**Distribution Constraint:** GitHub Actions unsigned `.ipa` -> Sideloadly (Free Apple ID compatible — zero paid-only entitlements, max 2 App IDs)

---

## 1. Problem Statement & Verified Root Causes

Currently, when a workout starts in CALORI and the user locks their iPhone screen, no interactive workout panel appears on the Lock Screen.

### Root Causes Found
1. **Missing trigger in quick/custom & resumed sessions:** `WorkoutController.startOrResumeWorkoutSession()` and `refreshWorkoutData()` never call `_syncLockScreenPanel()`.
2. **iOS notification presentation bug:** `DarwinNotificationDetails` omitted `presentList: true` (required for Notification Center / Lock Screen persistence) and used `InterruptionLevel.timeSensitive` without the corresponding entitlement (silently downgraded by iOS).
3. **Standard notification limitation on iOS:** Even when fixed, a standard `UNNotification` collapses on the Lock Screen and requires long-press/expand to reveal action buttons. It cannot render a persistent, always-visible 1-tap workout control card or Dynamic Island view.

---

## 2. Selected Approach: Native iOS Live Activity + Dynamic Island (Option B)

### Why This Approach Fits
- **Always visible on Lock Screen & StandBy** while a workout is active.
- **True 1-tap interactivity on iOS 17+** using `LiveActivityIntent` buttons directly on the Lock Screen and Expanded Dynamic Island — without unlocking or opening the app.
- **Zero App Group entitlement needed (Sideloadly-safe):** `LiveActivityIntent.perform()` runs directly inside the host `Runner` app process in the background, communicating with `WorkoutLiveActivityManager` and Flutter's `MethodChannel` (plus a `UserDefaults.standard` pending-action queue if the Flutter engine is suspended).
- **Fits Free Apple ID limits:** `com.calori.app` + `com.calori.app.WorkoutLiveActivity` = 2 App IDs (within the 3-App-ID free Sideloadly limit).
- **Zero-CPU native timers:** Elapsed workout time and rest countdown use SwiftUI `Text(timerInterval:, countsDown:)` — ticked natively by iOS on the Lock Screen without waking the app.
- **Graceful Fallback:** If Live Activities are disabled in iOS Settings (or on iOS < 16.2), falls back automatically to the fixed interactive `UNNotification` (`presentList: true` + background action handler).

---

## 3. Visual & Interaction Design — "Obsidian Amber Athlete"

Grounded in CALORI's `amberWarm` palette (`#C8641E`, `#E06324`, `#F28B45`, `#257A63`, `#F2B705`) adapted for OLED Lock Screen readability and WCAG AA+ contrast.

### Color & Typography Tokens
- **Card Surface:** Deep Obsidian `#12100E` with subtle radial warm ember glow (`#C8641E` @ 14%) and 1pt hairline border (`#FFFFFF` @ 10%).
- **Primary Lift Accent:** CALORI Ember `#E06324` → `#F28B45` (active set pill, progress fill, primary CTA).
- **Rest Countdown Accent:** CALORI Emerald `#257A63` / `#34D399` (distinct visual state during rest).
- **Superset Accent:** Kibo Gold `#F2B705` (`⚡ SÜPER SET` badge).
- **Text:** Primary `#FAF7F2`, Secondary `#B8AEA4`, all digits rendered with `.monospacedDigit()`.

### 3.1 Lock Screen & StandBy Card

**Lifting State:**
```text
┌────────────────────────────────────────────────────────┐
│ ● CALORI  •  PUSH DAY                          18:42   │
│                                                        │
│ Bench Press                                   SET 2/4  │
│ 80 kg × 8 tekrar                                       │
│ ████████████░░░░░░░░░░░░  6/12 set (%50)               │
│                                                        │
│  [  ✓ Seti Bitir  ]     [ ⏱ Dinlen ]   [ ⏭ Sonraki ]  │
└────────────────────────────────────────────────────────┘
```

**Superset State:**
```text
┌────────────────────────────────────────────────────────┐
│ ⚡ SÜPER SET  •  OMUZ GÜNÜ                     24:10   │
│                                                        │
│ Lateral Raise + Cable Front Raise             SET 1/3  │
│ 10 kg × 10 tekrar                                      │
│ ████████░░░░░░░░░░░░░░░░  4/12 set (%33)               │
│                                                        │
│  [ ✓ Süper Seti Bitir ] [ ⏱ Dinlen ]   [ ⏭ Sonraki ]  │
└────────────────────────────────────────────────────────┘
```

**Resting State (auto-triggered after completing a set, configurable default 60s/90s):**
```text
┌────────────────────────────────────────────────────────┐
│ 🟢 DİNLENME  •  PUSH DAY                      -01:15   │
│                                                        │
│ Sıradaki: Bench Press                         SET 3/4  │
│ 80 kg × 8 tekrar                                       │
│ ██████████████░░░░░░░░░░  7/12 set (%58)               │
│                                                        │
│  [   +30sn   ]  [ Dinlenmeyi Geç ]  [ ✓ Seti Bitir ]   │
└────────────────────────────────────────────────────────┘
```

### 3.2 Dynamic Island Layouts
- **Compact Leading:** Ember/Emerald status ring + `2/4` set ratio.
- **Compact Trailing:** Native ticking elapsed timer (lifting) or emerald countdown timer (resting).
- **Minimal:** Circular progress ring with completed/total set fraction.
- **Expanded (Long-Press):** Exercise title, `kg × reps`, progress bar, and 1-tap `✓ Seti Bitir` + `⏭ Sonraki` controls.

---

## 4. Technical Architecture & Data Flow

### Native iOS Layer (`mobile/ios/`)
1. **Shared Activity Attributes (`CaloriWorkoutAttributes.swift`):** Compiled into both `Runner` and `CaloriWorkoutLiveActivityExtension`.
   - Static attributes: `sessionId`, `workoutTitle`, `startedAt`, `languageCode`.
   - Dynamic `ContentState`: `exerciseTitle`, `detailText`, `isSuperset`, `currentSet`, `totalSets`, `completedSetsTotal`, `plannedSetsTotal`, `isResting`, `restEndDate`, `isFinished`.
2. **WidgetKit Extension (`mobile/ios/CaloriWorkoutLiveActivity/`):**
   - `CaloriWorkoutLiveActivityBundle.swift`
   - `CaloriWorkoutLiveActivityWidget.swift` (Lock Screen + StandBy + Dynamic Island views)
3. **Interactive Intents (`CaloriWorkoutIntents.swift` — iOS 17+):**
   - `CompleteWorkoutSetIntent`
   - `SkipWorkoutExerciseIntent`
   - `StartOrExtendRestIntent` (`+30sn` / start rest)
   - `SkipRestIntent`
   - All conform to `LiveActivityIntent` so iOS executes them directly in the main app process without opening the UI.
4. **Main App Bridge (`WorkoutLiveActivityManager.swift` + `AppDelegate.swift`):**
   - MethodChannel `com.calori.app/workout_live_activity` with methods: `isSupported`, `startOrUpdate`, `end`, `consumePendingActions`.
   - When an intent fires while Flutter is alive, immediately forwards action over `MethodChannel`; if Flutter is suspended, persists action to `UserDefaults.standard` and updates the Live Activity optimistically so the Lock Screen responds instantaneously, then replays on resume.
5. **Info.plist & Xcode Project:**
   - Add `NSSupportsLiveActivities = true` and `NSSupportsLiveActivitiesFrequentUpdates = true` to `mobile/ios/Runner/Info.plist`.
   - Add `CaloriWorkoutLiveActivityExtension` target to `Runner.xcodeproj` embedded into `Runner.app/PlugIns/`.
   - Verify `.github/workflows/ios-ipa.yml` builds unsigned `Runner.app` + embedded `.appex` cleanly.

### Flutter Layer (`mobile/lib/`)
1. `WorkoutLiveActivityService` (interface + MethodChannel implementation + graceful no-op on unsupported platforms).
2. `WorkoutController` integration:
   - Sync Live Activity on `startOrResumeWorkoutSession()`, `startWorkoutFromProgramDay()`, `refreshWorkoutData()` (when active session exists), `toggleSetCompletion()`, `addSetToExercise()`, `deleteSetFromExercise()`, `toggleSupersetWithNext()`, `finishActiveWorkout()`, `discardActiveWorkout()`.
   - Rest timer state (`restEndTime`, `startRestTimer()`, `extendRestTimer(30)`, `skipRestTimer()`) synchronized between in-app workout logger and Lock Screen Live Activity.
   - Replay any queued Lock Screen actions on `AppLifecycleState.resumed`.
3. Enhanced `LocalNotificationService` fallback:
   - Add `presentList: true` on iOS, remove unentitled `timeSensitive`, and wire `@pragma('vm:entry-point')` background action handler.

---

## 5. Post-Approval Phase 2: Full Project & Backend Optimization Audit

Immediately after completing and verifying Phase 1:
1. **Backend (`backend/app/`):** Audit & optimize FastAPI endpoints, SQLAlchemy async queries (N+1, missing indexes, connection pool tuning), Pydantic schemas, cold-start/timeout resilience, caching, security headers/auth boundaries, and run full `pytest`.
2. **Mobile (`mobile/lib/`):** Audit & optimize Riverpod providers/rebuilds, lifecycle cleanup, workout/nutrition/activity invariants, `flutter analyze`, and full `flutter test`.
3. **Quality Gate:** Run `clean-code-guard`, `test-guard`, `security-audit`, `performance-reliability-audit`, and `independent-judge` (≥ 85/100 threshold).
