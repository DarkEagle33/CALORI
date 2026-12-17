<div align="center">

<img src="mobile/assets/calori_app_icon.png" alt="CALORI App Icon" width="92" />
&nbsp;&nbsp;&nbsp;
<img src="mobile/assets/kibo/kibo_encouraging.jpg" alt="Kibo 3D Mascot" width="92" style="border-radius: 50%;" />

# CALORI

### AI-Powered Fitness, Nutrition & Personal Companion Platform

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![FastAPI](https://img.shields.io/badge/FastAPI-Async-009688?style=flat-square&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com)
[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat-square&logo=python&logoColor=white)](https://python.org)
[![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL%20%2B%20RLS-3ECF8E?style=flat-square&logo=supabase&logoColor=white)](https://supabase.com)
[![Gemini AI](https://img.shields.io/badge/Google%20Gemini-Vision%20%26%20Kibo-4285F4?style=flat-square&logo=google&logoColor=white)](https://ai.google.dev)
[![Localization](https://img.shields.io/badge/i18n-EN%20%7C%20TR-C85A17?style=flat-square)](#)

**English** · [Türkçe](README.tr.md)

[Latest](#-latest) · [Features](#-key-features) · [Meet Kibo](#-meet-kibo--3d-actionable-ai-coach) · [3D Muscle Map](#-workout--v2-3d-anatomical-muscle-map) · [Architecture](#-system-architecture) · [Getting Started](#-getting-started) · [Security & Testing](#-security-testing--cicd)

</div>

---

**CALORI** is a full-stack cross-platform mobile application (**Flutter**) and async backend (**FastAPI + Supabase PostgreSQL**) built for intelligent nutrition tracking, personalized hydration, structured strength training, physical activity logging, and actionable AI coaching through **Kibo** — a 3D red panda fitness companion.

---

## 📦 Latest

Download the latest Android APK directly from GitHub Releases:

[![Download Latest APK](https://img.shields.io/badge/Download-Latest%20Android%20APK-1E5631?style=for-the-badge&logo=android&logoColor=white)](https://github.com/DarkEagle33/CALORI/releases/latest)
&nbsp;
[![GitHub Actions Builds](https://img.shields.io/badge/GitHub%20Actions-iOS%20IPA%20%26%20CI-24292F?style=for-the-badge&logo=githubactions&logoColor=white)](https://github.com/DarkEagle33/CALORI/actions)

- **Android (`.apk`):** [Latest Release Downloads](https://github.com/DarkEagle33/CALORI/releases/latest)
- **iOS (`.ipa`):** [GitHub Actions — iOS IPA Workflow](https://github.com/DarkEagle33/CALORI/actions/workflows/ios-ipa.yml)

---

## ✨ Key Features

| Module | Highlights |
| :--- | :--- |
| **🐾 Kibo 3D AI Coach** | Context-aware AI companion with **6 consistent 3D mood poses**, a live Daily Briefing card, and **1-tap confirmed action cards** to log meals, update today's workout sets, log water, or adjust daily targets directly from chat. |
| **🍽️ Smart Nutrition & Local Catalog** | Circular countdown gauges for daily calories & macros, **AI food photo analysis**, quick-calorie logging, and a bilingual EN/TR catalog including **USDA whole foods, Turkish home cooking, KYK dormitory menus, and Eating Out** (with **piece-based / `adet` selection** for Kayseri pides, lahmacun, etc.). |
| **💧 Customizable Hydration & Activity** | Weight- and active-day-aware daily water targets (`kg × 35 ml`, `+500 ml` workout boost), customizable container shortcuts, intraday log & undo, smart local reminders (auto-mute when goal reached), hydration streaks, and **circular progress rings** for both water and physical activity. |
| **🏋️ Workouts & V2 3D Anatomy** | **40+ diversified exercises** across all muscle groups and equipment types, **2-frame real athlete demonstration photos** (in both catalog lists and detail view), **V2 3D sculpted Front & Back anatomical muscle map** with separated sub-muscle highlighting, and Progressive Overload tracking. |
| **📊 Analytics & Adaptive Targets** | Weight trend tracking, workout consistency & volume summaries, adaptive calorie recommendations, **4 switchable themes**, and full **Turkish (`tr`) & English (`en`)** localization. |

---

## 🐾 Meet Kibo — 3D Actionable AI Coach

Kibo adapts its 3D expression and ring accent to your live progress across every screen and turns natural-language messages into **1-tap confirmed app actions** (never silently mutating data without confirmation):

> *"I ate 2 Kayseri minced beef pides for dinner"* → Proposes a Dinner Meal Card (`520 g`, calculated kcal & macros)  
> *"Today I did 4x10 60 kg bench press and 3x12 skull crushers"* → Updates today's workout session with sets, reps & weight  
> *"Set my daily water target to 3200 ml"* → Updates your personalized hydration goal in 1 tap

<div align="center">

| Encouraging | Happy (Goal Reached) | Thinking (AI Analysis) | Workout | Resting | Hydration |
| :---: | :---: | :---: | :---: | :---: | :---: |
| <img src="mobile/assets/kibo/kibo_encouraging.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_happy.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_thinking.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_workout.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_resting.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_hydration.jpg" width="105" /> |

</div>

---

## 🏋️ Workout & V2 3D Anatomical Muscle Map

Every exercise includes:
- **V2 3D Sculpted Front & Back Anatomy:** Studio-lit 3D alabaster figures with `BlendMode.multiply` separated muscle-region overlays (upper/lower pecs, 3-head quads, 6-pack & obliques, long/lateral triceps, traps/lats/erector spinae, gluteus medius/maximus, hamstrings & calves).
- **2-Frame Real Exercise Demonstration Photos:** Start ↔ Peak auto-looping gym photography with Play/Pause and Frame 1 / Frame 2 controls, plus compact thumbnails in the exercise catalog.

<div align="center">

| Front View (3D Anatomy Base) | Back View (3D Anatomy Base) |
| :---: | :---: |
| <img src="mobile/assets/anatomy/male_front.jpg" width="170" /> | <img src="mobile/assets/anatomy/male_back.jpg" width="170" /> |

</div>

---

## 🏛️ System Architecture

```mermaid
flowchart LR
    subgraph Mobile["Flutter Mobile App (iOS & Android)"]
        UI["Screens & Widgets\n(Home, Nutrition, Workout, Activity, Analytics, Kibo)"]
        RP["Riverpod Controllers\n(Offline Dev Mode & Remote Sync)"]
        LN["Local Notifications\n& SharedPreferences"]
        UI --> RP
        RP --> LN
    end

    subgraph Backend["FastAPI Async Backend (Python 3.12)"]
        API["REST API v1\n(JWT Auth & RLS Session)"]
        SVC["Domain Services\n(Energy Engine, Nutrition, Workout, Kibo)"]
        API --> SVC
    end

    subgraph Cloud["Data & AI Providers"]
        DB[("Supabase PostgreSQL\nRow Level Security (RLS)")]
        AI["Google Gemini\n(Food Vision & Kibo Coach)"]
    end

    RP <-->|"HTTPS + Bearer JWT"| API
    SVC <-->|"SQLAlchemy 2.0 Async"| DB
    SVC <-->|"Strict Safety Guardrails"| AI
```

---

## 🧰 Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Mobile (`mobile/`)** | Flutter, Dart 3, Riverpod, FL Chart, `flutter_local_notifications`, `shared_preferences`, Supabase Flutter, Material 3 (4 themes), `intl` (EN/TR) |
| **Backend (`backend/`)** | Python 3.12, FastAPI, Uvicorn, SQLAlchemy 2.0 (Async), Alembic, Pydantic v2, Asyncpg / Psycopg, HTTPX |
| **Database & Auth** | PostgreSQL (Supabase) with strict **Row Level Security (RLS)** and Supabase JWT verification |
| **AI Services** | Google Gemini (Food Photo Vision Analysis & Kibo Contextual Coach) with deterministic fallback and medical-safety guardrails |
| **DevOps & CI/CD** | Docker Compose (`docker-compose.prod.yml`), GitHub Actions (iOS IPA build & automated test pipelines) |

---

## 📂 Repository Structure

```text
CALORI/
├── mobile/                              # Flutter cross-platform app (iOS & Android)
│   ├── assets/
│   │   ├── anatomy/                     # V2 3D sculpted front & back anatomy models
│   │   ├── kibo/                        # 6 consistent 3D Kibo mascot mood portraits
│   │   └── calori_app_icon.png
│   ├── lib/
│   │   ├── app/                         # App shell, navigation & root configuration
│   │   ├── core/                        # Localization (EN/TR), themes, networking, notifications
│   │   └── features/
│   │       ├── activity/                # Physical activity logging & circular ring overview
│   │       ├── analytics/               # Weight trend, consistency & adaptive calorie engine
│   │       ├── auth/                    # Supabase Auth & session isolation
│   │       ├── companion/               # Kibo 3D avatar, banner, chat & natural-language action engine
│   │       ├── home/                    # Hero calorie, macro, water & activity ring dashboard
│   │       ├── nutrition/               # Food search (gram & piece), AI vision, hydration tracker
│   │       ├── onboarding/              # Multi-step profile & fitness goal setup
│   │       ├── profile/                 # Settings, language, theme & reminder preferences
│   │       └── workout/                 # Programs, V2 3D muscle map, 2-frame demo player, logger
│   └── test/                            # Unit & widget test suite
├── backend/                             # Python 3.12 FastAPI async service
│   ├── app/
│   │   ├── api/v1/                      # Versioned REST routers (nutrition, workout, kibo, analytics...)
│   │   ├── core/                        # Config, async DB sessions, JWT & RLS enforcement
│   │   ├── db/seed_catalog.py           # Idempotent food (USDA/TR/KYK/Eating Out) & 40-exercise seeder
│   │   ├── models/                      # SQLAlchemy 2.0 ORM models with DB check constraints
│   │   ├── schemas/                     # Pydantic v2 request/response contracts
│   │   └── services/                    # Nutrition, Workout, Analytics, Energy Engine, Kibo & Vision
│   ├── alembic/                         # Database migrations
│   └── tests/                           # Pytest integration & security test suite
├── supabase/                            # Supabase SQL policies & configuration
├── docs/                                # Architecture notes & screenshots folder
└── docker-compose.prod.yml              # Production container orchestration
```

---

## 📱 Screenshots

> Add real device screenshots into [`docs/screenshots/`](docs/screenshots/) (e.g. `home.png`, `hydration.png`, `kibo_chat.png`, `workout_anatomy.png`) and link them here to showcase the live iOS/Android builds.

---

## 🚀 Getting Started

### 1. Backend (`backend/`)

```bash
cd backend
python -m venv .venv
# Windows PowerShell: .\.venv\Scripts\Activate.ps1
# macOS / Linux:      source .venv/bin/activate

pip install -r requirements.txt
cp .env.example .env

# Run migrations & idempotent food/exercise catalog seeder
alembic upgrade head
python -m app.db.seed_catalog

# Start development server
uvicorn app.main:app --reload
```

### 2. Mobile (`mobile/`)

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

### 3. Production (Docker)

```bash
docker compose -f docker-compose.prod.yml up --build -d
```

---

## 🛡️ Security, Testing & CI/CD

- **Data Isolation:** All user tables enforce PostgreSQL **Row Level Security (RLS)** scoped strictly to the authenticated JWT `user_id`.
- **Grounded AI Safety:** Kibo only reads confirmed user metrics (never fabricating missing records or counting unconfirmed AI food drafts), enforces non-medical coaching boundaries, and requires explicit 1-tap user confirmation before modifying meals, workouts, or targets.
- **Automated Verification:**
  - Mobile: `cd mobile && flutter analyze && flutter test`
  - Backend: `cd backend && pytest`
  - CI/CD: GitHub Actions workflows build and verify the iOS `.ipa` package on push.
