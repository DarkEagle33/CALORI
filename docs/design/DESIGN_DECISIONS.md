# CALORI — UI/UX Architecture & Visual Direction Decisions (`DESIGN_DECISIONS.md`)

**Date:** 2026-12-22
**Scope:** Full-app UI/UX Architecture Redesign across all 9 CALORI panels (App Shell, Home, Nutrition, Workout + iOS Live Activity, Activity/Health Sync, Analytics, Kibo AI, Profile/Settings, Auth/Onboarding)
**Primary Target:** iPhone (iOS 17+ OLED, Dynamic Island, Lock Screen Live Activity) + Flutter multi-theme (`amberWarm`, `greenNatural`, `deepBlue`, `tealTurquoise`) in **both Dark & Light modes**.

---

## 1. Strategic UX Goals & Non-Negotiable Product Rules

1. **Zero Visual Disconnect (Lock Screen ↔ In-App):** The approved **"Obsidian Amber Athlete"** iOS Lock Screen Live Activity must feel like a native extension of the in-app experience, not a separate app.
2. **Calorie & Activity Honesty (Anti-Double-Counting):** Every energy/activity panel must make it visually obvious how Apple CoreMotion / Health Connect steps and manual workouts are deduplicated — never inflating burned calories.
3. **AI Uncertainty Transparency:** AI Food Photo Analysis must display editable portion weights and confidence/range cues (e.g., `~420 kcal • ±10%`) instead of false precision.
4. **1-Thumb Gym Ergonomics:** All primary logging actions (Add Meal, Complete Set, +250ml Water, Start Workout, Ask Kibo) must sit within bottom-third thumb reach with ≥ 44×44pt touch targets.
5. **No Generic AI-Slop Dashboards:** Zero repetitive 3-column icon-card grids, zero gratuitous neon purple gradients, zero clutter.

---

## 2. Three Distinct Visual Directions (9-Dimension Comparison)

### Direction A — **"Obsidian Ember Studio"** *(Recommended Winner)*
- **Concept:** Native iPhone OLED dark-first precision studio with an equally refined warm alabaster daylight mode. Inspired by Apple Fitness+, Hevy, and Whoop's clarity — elevated with CALORI's warm ember brand voice and Kibo's personality.
- **Signature Element:** Continuous **Obsidian/Alabaster Surface Hierarchy** + **Segmented Energy Arc** + **Floating Translucent Pill Navigation** + **1-Tap Live Workout Dock** that mirrors the iOS Lock Screen Live Activity pixel-for-pixel.

### Direction B — **"Swiss Kinetic Editorial"**
- **Concept:** High-contrast daylight editorial magazine meets precision Swiss telemetry. Crisp `#F7F5F0` paper canvas, 1px ink hairlines, oversized tabular display typography, zero shadows, strict modular rules.
- **Trade-off:** Visually striking for analytics/reports, but harsh in dim gym lighting, less natural on OLED iPhones at night, and creates a jarring dark-to-light jump from the Lock Screen Live Activity.

### Direction C — **"Organic Bento Calm"**
- **Concept:** Soft pastel sage & warm cream modular Bento cards with generous 28px corners, playful Kibo-led storytelling banners, and low-density breathing room.
- **Trade-off:** Approachable for casual habit trackers, but sacrifices mid-workout scannability (sets, reps, RPE, progressive overload, supersets) and requires excessive vertical scrolling on iPhone.

---

## 3. 9-Dimension Evaluation Matrix

| Dimension | Direction A: Obsidian Ember Studio *(Winner)* | Direction B: Swiss Kinetic Editorial | Direction C: Organic Bento Calm |
|---|---|---|---|
| **1. Visual Identity** | Distinctive athlete-grade OLED warmth; unifies Lock Screen, Dynamic Island & all 9 panels. | Bold editorial telemetry; feels like a print journal. | Soft wellness boutique; risks blending into generic habit apps. |
| **2. Typography** | SF Pro Display / Inter + `tabular-nums` on every kcal, kg, rep, timer. Crisp 3-level hierarchy. | Expressive editorial serif headings + mono metrics; high contrast. | Rounded friendly sans; softer hierarchy, lower numeric scan speed. |
| **3. Color Palette** | Adaptive Dark (`#0E0D0C`) & Light (`#FAF7F2`) across all 4 CALORI palettes (`Ember`, `Emerald`, `Deep Blue`, `Teal`). | Stark ink `#141210` on ivory `#F7F5F0` + single vermilion accent. | Soft sage `#EDF5F0`, warm cream `#FDF9F3`, muted terracotta. |
| **4. Layout** | Asymmetric hero + compact horizontal telemetry strips + progressive-disclosure bottom sheets. | Strict 12-column hairline grid with boxed tabular rows. | Uniform 2-column Bento tiles with high vertical padding. |
| **5. Navigation** | 5-tab floating frosted iOS pill bar (`Ana Sayfa`, `Beslenme`, `Antrenman`, `Analiz`, `Profil`) + persistent Kibo quick-access orb. | Top segmented strip + bottom text tab bar. | Standard flat bottom bar + center FAB. |
| **6. Interaction** | 1-thumb quick actions (`+250ml`, `✓ Set`, `📷 Öğün`), swipe-to-log, instant haptic feedback. | Tap-to-drill-down rows; heavier modal navigation. | Card-tap modals; more taps per workout set. |
| **7. Motion** | Spring-physics (`220–280ms` ease-out), shared-element Hero transitions, smooth state morph (Lifting Ember → Resting Emerald), respects `MediaQuery.disableAnimations`. | Snappy mechanical `150ms` linear/ease cuts; minimal motion. | Slow bouncy `350ms` elastic cards. |
| **8. Usability** | Fastest daily logging (≤2 taps to log meal/water/set); zero ambiguity between lifting, resting, and health-synced steps. | Strong for reading trends; slower for rapid gym set entry. | Comfortable for reading; slow for power-user workout logging. |
| **9. Accessibility** | WCAG AA+ (≥ 7:1 primary text, ≥ 4.5:1 secondary text in both Dark & Light), ≥ 44pt targets, color + icon + label redundancy. | High contrast in daylight; low adaptability for dark-mode sensitivity. | Pastel-on-pastel borders risk failing 3:1 non-text contrast. |

---

## 4. Winning Direction Decision

**Selected Direction:** **Direction A — "Obsidian Ember Studio"** (Dark-first with full Adaptive Light Mode support across all 4 CALORI palettes).

### Rationale
1. **End-to-End Platform Cohesion:** Directly connects our newly shipped iOS Lock Screen Live Activity & Dynamic Island to every in-app panel.
2. **Fixes Existing Flutter Audit Gap:** Addresses `ui-ux-pro-max` Flutter guideline #1 (CALORI currently forces `ThemeMode.light` only — this architecture introduces first-class `ThemeMode.system` / Dark / Light support without breaking existing 4-palette persistence).
3. **Superior Gym & Daily Logging Ergonomics:** High-contrast tabular numbers, 1-thumb quick actions, clear anti-double-counting indicators, and transparent AI food estimation cues.
