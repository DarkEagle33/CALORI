# CALORI — Unified UI/UX Design System & All-Panel Architecture (`DESIGN_SYSTEM.md`)

**Direction:** Obsidian Ember Studio (Adaptive Dark + Light Mode, 4 Palettes, iPhone-First Flutter)
**Architecture:** 3-Layer Token System (`Primitive → Semantic → Component`)

---

## 1. Three-Layer Token Architecture

### Layer 1: Primitive Tokens
| Category | Token | Value |
|---|---|---|
| **Neutrals (Dark)** | `obsidian-950` / `900` / `850` / `800` | `#0B0A09` / `#12100E` / `#1A1714` / `#25211D` |
| **Neutrals (Light)** | `alabaster-50` / `100` / `200` / `300` | `#FAF7F2` / `#FFFFFF` / `#F3ECE2` / `#E7DDD0` |
| **Brand Ember** | `ember-500` / `400` / `600` | `#E06324` / `#F28B45` / `#C8561A` |
| **Emerald Recovery** | `emerald-500` / `400` / `600` | `#257A63` / `#34D399` / `#1B5E4B` |
| **Kibo Gold** | `gold-500` / `400` | `#F2B705` / `#FACC15` |
| **Semantic Status** | `danger-500` / `info-500` | `#EF4444` / `#38BDF8` |

### Layer 2: Semantic Tokens (Dark / Light Paired)
| Semantic Role | Dark Mode (`Obsidian`) | Light Mode (`Alabaster`) | Contrast Ratio |
|---|---|---|---|
| `surface.canvas` | `#0B0A09` | `#FAF7F2` | — |
| `surface.card` | `#151311` | `#FFFFFF` | — |
| `surface.elevated` | `#1E1B18` | `#F5EFE6` | — |
| `border.subtle` | `rgba(255,255,255,0.09)` | `#EAE0D3` | ≥ 3:1 interactive |
| `text.primary` | `#FAF7F2` | `#1C1713` | > 14:1 (AAA) |
| `text.secondary` | `#B2A89E` | `#63574C` | > 6.2:1 (AA+) |
| `accent.primary` | `#F28B45` (or active palette) | `#C8641E` (or active palette) | ≥ 4.8:1 |
| `accent.rest` | `#34D399` | `#1F7A60` | ≥ 4.6:1 |
| `accent.superset` | `#F2B705` | `#B47B00` | ≥ 4.5:1 |

*(All 4 existing CALORI palettes — `amberWarm`, `greenNatural`, `deepBlue`, `tealTurquoise` — map cleanly onto `accent.primary` and `accent.container` in both Dark and Light modes without changing layout structure.)*

### Layer 3: Component Tokens
- **Spacing Scale (4pt base):** `xs: 4`, `sm: 8`, `md: 12`, `lg: 16`, `xl: 20`, `2xl: 24`, `3xl: 32`.
- **Radius Scale:** `chip: 10`, `button: 14`, `card: 22`, `heroCard: 26`, `sheet: 28`, `pill: 999`.
- **Typography Scale (SF Pro / Inter, `FontFeature.tabularFigures()` on all numbers):**
  - `displayHero`: 34pt Bold, tracking `-0.8` (Calorie Balance / Active Timer)
  - `titleLarge`: 22pt Bold, tracking `-0.4` (Screen Header)
  - `titleMedium`: 16pt SemiBold, tracking `-0.2` (Card Title / Exercise Name)
  - `bodyMedium`: 14pt Regular, line-height `1.45`
  - `labelSmall`: 12pt SemiBold, tracking `+0.2` (Badges, Pills, Nav Labels — strict 12pt minimum)
- **Touch Targets:** Minimum `44×44pt` on all interactive controls, `8pt+` separation between adjacent buttons.
- **Motion:** Standard transitions `220ms cubic-bezier(0.22, 1, 0.36, 1)`; exit `160ms`; respects `MediaQuery.disableAnimations`.

---

## 2. Complete All-Panel UI/UX Architecture (9 Panels)

### Panel 1: App Navigation Shell (`AppShellScreen`)
- **Floating Frosted Bottom Pill Bar** (`5 destinations`): `Ana Sayfa`, `Beslenme`, `Antrenman`, `Analiz`, `Profil` (12pt labels, icon + active Ember pill indicator, safe-area inset aware).
- **Persistent Context Header:** Date selector + **Kibo Companion Orb** (top-right, live mood ring, 1-tap opens Kibo AI sheet/screen without cluttering the bottom nav).
- **Active Workout Mini-Bar (when session active):** Docked immediately above the bottom nav pill — shows current exercise, set count, ticking timer, and 1-tap `✓ Seti Bitir` (mirrors the iOS Lock Screen Live Activity!).

### Panel 2: Home Dashboard (`HomeScreen`)
- **Hero — Unified Energy Balance Card:**
  - Semicircular/arc gauge showing **Alınan (Intake)** vs. **Günlük Hedef (Target)** and **Kalan (Remaining)** in crisp tabular numerals.
  - Inline 3-pillar **Macro Strip** (Protein / Karb / Yağ) with thin capsule bars and gram targets.
- **Health & Activity Integrity Strip:**
  - Apple CoreMotion / Health Connect synced **Adım**, **Yürüyüş Kalorisi**, and **Aktif Dakika** with an explicit **`✓ Çift Sayım Korumalı`** badge (never double-counts workout + walking calories).
- **1-Thumb Quick Action Row:** `📷 Fotoğraf Analiz`, `+ Su (+250ml)`, `🏋️ Antrenman Başlat`, `🐾 Kibo'ya Sor`.
- **Today's Recovery & Next Workout Preview:** Compact 1-line muscle readiness & next scheduled program day card.

### Panel 3: Nutrition & AI Food Analysis (`NutritionScreen` + 5 Sheets)
- **Compact Sticky Summary Header:** Calories + P/C/F rings + Hydration pill (`1.8 / 2.5 L` with instant `+250ml` tap).
- **Primary Input Dock:** 3 clear modes — **AI Kamera**, **Barkod Tara**, **Hızlı Arama / Şablon**.
- **AI Photo Analysis Sheet (`ai_photo_analysis_sheet`):**
  - Shows detected items as editable cards with **explicit confidence & range pill** (`Tahmin Aralığı: 390–450 kcal • %86 güven`), gram stepper (`-25g / +25g`), and explicit **"Onayla ve Kaydet"** gate (never auto-commits unconfirmed AI guesses).
- **Collapsible Meal Timeline:** Kahvaltı, Öğle, Akşam, Ara Öğün — clean hairline rows with swipe-to-delete and 1-tap "Şablon Olarak Kaydet".

### Panel 4: Workout & Lock Screen Ecosystem (`WorkoutScreen` + 7 Sheets + iOS Live Activity)
- **Hero Action Card:** Resume Active Workout (Ember glow) OR Start Today's Program Day (shows Progressive Overload target e.g. `+2.5 kg hedef`).
- **72h Anatomical Muscle Recovery Card:** Clean dark-obsidian silhouette with Ember (fatigued), Gold (recovering), Emerald (ready) muscle highlights + 1-tap muscle filter.
- **Active Workout Logger (`workout_logger_sheet`):**
  - Sticky Rest Timer Banner (morphs to Emerald when resting, `+30sn` / `Geç` controls, 1:1 synced with iOS Lock Screen Live Activity & Dynamic Island).
  - Compact tabular set rows (`Set | Önceki | kg | Tekrar | ✓`), 1-tap Superset link (`⚡ Süper Set`), and inline Progressive Overload badge.

### Panel 5: Activity & Health Sync (`ActivityScreen` + `HealthSyncSummaryCard`)
- **Live Sensor Sync Card:** Last sync timestamp, Apple CoreMotion / Health Connect status, manual refresh button, and clear separation between **Sensör Adımları** and **Manuel Aktiviteler**.
- **Deduplication Transparency Pill:** Explains when overlapping manual/sensor entries are automatically deduplicated.

### Panel 6: Analytics & Progress (`AnalyticsScreen` + `WeightEntrySheet`)
- **Segmented Timeframe Control:** `7G` | `30G` | `90G` | `Tümü`.
- **Smoothed Weight Trend Card:** Raw daily dots + 3-point smoothed Ember trend curve + Goal Alignment badge (`Hedefle Uyumlu`).
- **Adaptive Energy Calibration Card:** Displays empirical TDEE estimate, data-sufficiency progress bar, and transparent confidence status.
- **Strength PR & Volume Card:** Top 1RM (Epley) personal records + weekly tonnage bar chart.

### Panel 7: Kibo AI Companion (`KiboChatScreen` + `KiboWeeklyReportSheet`)
- **Grounded Context Bar:** Horizontal scrollable chips showing the exact confirmed data Kibo sees today (`1.480 kcal`, `112g protein`, `7.420 adım`, `1 antrenman`) — builds trust and prevents hallucination confusion.
- **Chat Stream:** Clean message bubbles + inline interactive **Action Cards** (e.g., "Antrenmana Ekle", "Haftalık Raporu Aç") + Voice Kibo mic button.

### Panel 8: Profile & Settings (`ProfileScreen` + 4 Sheets)
- **Identity & Goal Summary Header:** Compact avatar, primary goal pill, current vs. target weight.
- **Appearance & Theme Matrix:** Live 4-palette swatch selector + **Sistem / Koyu (Obsidian) / Açık (Alabaster)** toggle.
- **Grouped iOS Inset Settings Lists:** Kişisel Bilgiler, Vücut Ölçüleri, BYOK Gemini AI Ayarları, Bildirimler & Canlı Etkinlikler, Dil (`TR / EN`), Hesap Yönetimi.

### Panel 9: Auth & Onboarding (`Welcome` → `OnboardingFlowScreen`)
- **Welcoming Brand Hero:** Obsidian Amber glow + Kibo emblem + single clear primary CTA + transparent privacy reassurance.
- **6-Step Progressive Onboarding:** 1 question per viewport, animated progress bar, inline numeric steppers/sliders, zero overwhelming multi-field forms, editable summary step before entering the shell.
