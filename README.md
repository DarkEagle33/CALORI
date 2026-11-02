# CALORI — AI-Powered Fitness & Nutrition Platform

CALORI is a cross-platform mobile application and backend service for intelligent nutrition tracking, workout logging, and adaptive calorie management.

## Architecture & Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Mobile Frontend (`mobile/`)** | Flutter & Dart (Android & iOS), Riverpod, Supabase Flutter, FL Chart, Turkish (`tr`) & English (`en`) Localization, Light Mode Theme |
| **Backend API (`backend/`)** | Python 3.12, FastAPI, Uvicorn, SQLAlchemy 2.0 (Async), Alembic, Asyncpg & Psycopg |
| **Database & Auth** | PostgreSQL (Supabase) with Row Level Security (RLS) & Supabase Auth (JWT) |

## Repository Structure

```text
CALORI/
├── mobile/                  # Flutter mobile application (Android & iOS)
│   ├── lib/
│   │   ├── app/             # Root application widget and configuration
│   │   ├── core/            # Shared constants, theme, localization, routing
│   │   └── features/        # Feature-first modules (e.g., home)
│   ├── assets/              # Static assets (images, icons, fonts)
│   └── test/                # Widget and unit tests
├── backend/                 # Python 3.12 FastAPI backend service
│   ├── app/
│   │   ├── api/             # FastAPI routers and dependencies
│   │   ├── core/            # Config, database session, Supabase JWT security
│   │   ├── models/          # SQLAlchemy 2.0 declarative models
│   │   ├── schemas/         # Pydantic v2 request/response schemas
│   │   ├── services/        # Business logic services
│   │   └── main.py          # FastAPI application entrypoint
│   ├── alembic/             # Alembic migration environment
│   ├── tests/               # Pytest test suite
│   ├── requirements.txt     # Pinned backend dependencies
│   └── .env.example         # Backend environment variable template
├── docs/                    # Architecture and API documentation
├── ENVIRONMENT_AUDIT_REPORT.md
├── .gitignore
└── README.md
```

## Getting Started

### 1. Backend (`backend/`)

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
uvicorn app.main:app --reload
```

Run backend tests:
```powershell
.\.venv\Scripts\pytest
```

### 2. Mobile (`mobile/`)

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
```
