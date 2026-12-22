# CALORI — Lock Screen Passcode Fix, Workout & Cardio V2, Smart Input Modes & Nutrition Unit Entry Design

**Date:** 2026-12-22
**Status:** Implemented — Verified with Static Analysis & Unit Tests

---

## 1. iOS Lock Screen: Zero-Passcode 1-Tap Set Completion

### Root Cause
In `mobile/ios/Runner/CaloriWorkoutIntents.swift`, `LiveActivityIntent` inherits from `AppIntent`, whose default `authenticationPolicy` on iOS 17+ is `.requiresAuthentication`. That forces Face ID / Passcode when tapping `✓ Seti Bitir` on a locked iPhone (unlike media/timer controls).

### Design Fix
- Set `public static var authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed` and `public static var openAppWhenRun: Bool = false` on all 4 intents (`CompleteWorkoutSetIntent`, `SkipWorkoutExerciseIntent`, `StartOrExtendRestIntent`, `SkipRestIntent`).
- Result: Tapping `✓ Seti Bitir`, `⏱ Dinlen`, `+30sn`, `Dinlenmeyi Geç`, or `⏭` executes silently in the background on a locked iPhone with **zero passcode / Face ID prompt**.

---

## 2. Fixing Garbled Exercise Names & Disappearing Program Exercises

### Verified Root Causes
1. `custom_program_builder_sheet.dart:399–401` only looked up `ExerciseGuideCatalog.findById(slot.exerciseId)` and fell back to rendering the raw `slot.exerciseId` (backend UUID or unmapped slug).
2. `workout_controller.dart:304–309` dropped any exercise whose `slot.exerciseId` wasn't found in `ExerciseGuideCatalog` or the currently filtered `state.filteredExercises` (`if (ex == null) continue;`).

### Permanent Architectural Fix
- Persist lightweight snapshot fields on `WorkoutProgramExercise`: `exerciseNameTr`, `exerciseNameEn`, `equipment`, `muscleGroups`, `trackingMode`, `weightEntryMode`.
- Maintain an unfiltered `allExercises` list in `WorkoutDashboardState` separate from `filteredExercises`.
- Resolve every slot through a 4-tier resolver: `ExerciseGuideCatalog.findById` → `allExercises` by ID → normalized name match → synthetic `Exercise` from the saved snapshot. Zero garbled IDs and zero dropped exercises ever.

---

## 3. Expanded Exercise Catalog (90+ Exercises) + Dedicated Cardio Section

### New Strength Exercises (40+ Additions)
- **Chest:** Decline Barbell Bench Press, Decline Dumbbell Bench Press, Machine Chest Press, Incline Dumbbell Fly, Landmine Press, Svend Press, Weighted Push-Up
- **Back:** T-Bar Row, Chest-Supported Dumbbell Row, Pendlay Row, Straight-Arm Cable Pulldown, Close-Grip Lat Pulldown, Meadows Row, Rack Pull, Back Extension (Hyperextension), Inverted Row
- **Shoulders:** Machine Shoulder Press, Cable Lateral Raise, Upright Row, Reverse Pec Deck, Barbell Shrug, Dumbbell Shrug
- **Biceps & Forearms:** Incline Dumbbell Curl, Concentration Curl, Cable Bicep Curl, Spider Curl, Reverse Barbell Curl, Wrist Curl, Farmer's Walk
- **Triceps:** Cable Overhead Tricep Extension (Rope), Dumbbell Tricep Kickback, Diamond Push-Up, Bench Dip, Single-Arm Cable Pushdown
- **Legs & Glutes:** Front Squat, Hack Squat, Goblet Squat, Seated Leg Curl, Sumo Deadlift, Dumbbell Step-Up, Seated Calf Raise, Hip Abduction Machine, Hip Adduction Machine, Cable Glute Kickback, Nordic Hamstring Curl
- **Core:** Ab Wheel Rollout, Russian Twist, Dead Bug, Bicycle Crunch, Side Plank, Pallof Press, Mountain Climbers

### New Cardio Section (`MuscleGroup.cardio`, `ExerciseCategory.cardio`, `ExerciseEquipment.cardioMachine`)
- Walking (Açık Hava / Koşu Bandı Yürüyüşü)
- Incline Treadmill Walk (Eğimli Yürüyüş — 12-3-30)
- Treadmill Running (Koşu Bandı Koşusu)
- Outdoor Running (Açık Hava Koşusu)
- Stationary Bike / Spinning (Kondisyon Bisikleti)
- Elliptical Trainer (Eliptik Bisiklet)
- Rowing Machine (Kürek Makinesi)
- StairMaster (Merdiven Makinesi)
- Jump Rope (İp Atlama)
- HIIT Sprint Intervals
- Swimming (Yüzme)
- **Anti-Double-Counting Invariant:** Cardio sessions logged inside Workout carry an explicit deduplication link so Apple CoreMotion / Health Connect walking calories are never double-counted.

---

## 4. Redesigned Workout Builder & Exercise-Specific Input Systems (`ExerciseTrackingMode`)

Each exercise automatically opens with the right input schema for its biomechanics:

| Tracking Mode | Examples | Inputs & Weight Logic |
|---|---|---|
| `dumbbellPerHand` | Dumbbell Press, Lateral Raise, Hammer Curl | **Single dumbbell weight (`kg / el`)** by default with live `(Toplam: 2× kg)` hint + 1-tap `Tek El / Toplam` toggle. |
| `barbellTotal` | Bench Press, Squat, Deadlift, Decline Press | Total bar + plates (`kg`) + optional bar preset (`20 kg Olimpik / 10 kg EZ-Bar`) & quick `+2.5/+5/+10` chips. |
| `machineOrCable` | Lat Pulldown, Cable Fly, Leg Press, Pec Deck | Pin/stack weight (`kg`) with clear `Tek Kol / Çift Kol` indicator where applicable. |
| `bodyweight` / `weightedBodyweight` | Push-Up, Pull-Up, Dips | Reps primary; optional `+ Ek Ağırlık (kg)` or `- Yardım (Assisted kg)` for assisted pull-up/dip machines. |
| `timedIsometric` | Plank, Side Plank, Dead Hang | **Duration (seconds)** instead of reps + built-in live timer. |
| `cardio` | Walking, Incline Walk, Running, Bike, Rowing | **Duration (min)**, **Distance (km)**, **Incline (%)**, **Speed/Pace (km/h)**, estimated kcal. |

### Builder & Logger Upgrades
- **Set Types:** `Isınma (W)`, `Normal`, `Drop Set (D)`, `Tükeniş (F)`.
- **Per-Exercise Rest Timer:** `45s / 60s / 90s / 120s / 180s` — synced directly to the iOS Lock Screen Live Activity countdown!
- **Edit Existing Custom Programs:** Open and modify saved custom routines (add/remove/reorder exercises, edit sets/reps/weights/supersets) instead of recreating from scratch.

---

## 5. Smart Unit & Piece Entry for Nutrition (`FoodPortionUnit`)

Expand `Food.pieceBasedCodes` into a full unit engine supporting **Adet, Dilim, Porsiyon, Kase, Bardak, Yemek Kaşığı, Ölçek (Scoop), and Gram (g)**:
- **Auto-Unit Foods:** Pide, lahmacun, fruits (elma, muz, portakal, mandalina, armut, avokado, şeftali, kivi, hurma...), yumurta, ekmek/tost dilimi, simit, poğaça, börek, köfte, dürüm/burger/sandviç, protein bar & protein ölçek, çorba/yoğurt kasesi, süt/ayran/kahve bardağı, zeytinyağı/bal/fıstık ezmesi yemek kaşığı.
- **Fractional Quick Chips:** `0.5`, `1`, `1.5`, `2`, `3` + custom decimal input + 1-tap `Birim ↔ Gram (g)` toggle.
- **Transparent Deterministic Conversion:** Displays `1 adet ≈ 180 g` and converts to exact grams (`quantity × unitGrams`) for macro/calorie calculation so backend and arithmetic stay 100% accurate.

---

## 6. Proactive Recommendations
1. **Per-Exercise Lock Screen Rest Duration:** Compound lifts auto-start 120–180s rest on Lock Screen, isolations auto-start 60s.
2. **Inline Barbell Plate Helper:** Shows per-side plate breakdown (e.g. `80 kg = 20 bar + 2×(20+10)`).
3. **Previous Session Ghost Values:** Displays last workout's weight/reps subtly on each set row.
4. **Nutrition "Dünkü Öğünü Kopyala" & Favorite Foods:** 1-tap repeat for recurring breakfasts/snacks.
