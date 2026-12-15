# CALORI FastAPI Backend — Production Multi-Stage Dockerfile
FROM python:3.12-slim AS builder

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /build

RUN apt-get update && apt-get install -y --no-install-recommends build-essential libpq-dev \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN python -m venv /opt/venv \
    && /opt/venv/bin/pip install --upgrade pip \
    && /opt/venv/bin/pip install -r requirements.txt

FROM python:3.12-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH" \
    APP_ENV="production" \
    DEBUG="false" \
    VISION_PROVIDER_ENABLED="false" \
    VISION_LIVE_CALLS_ENABLED="false" \
    ALLOW_MOCK_VISION="false"

RUN apt-get update && apt-get install -y --no-install-recommends libpq5 curl \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 10001 calori \
    && useradd --uid 10001 --gid calori --shell /usr/sbin/nologin --create-home calori

WORKDIR /app

COPY --from=builder /opt/venv /opt/venv
COPY --chown=calori:calori app ./app
COPY --chown=calori:calori alembic ./alembic
COPY --chown=calori:calori alembic.ini ./alembic.ini

USER calori

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD curl -fsS http://127.0.0.1:8000/health || exit 1

CMD ["sh", "-c", "alembic upgrade head && python -m app.db.seed_catalog && exec uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 2 --proxy-headers --forwarded-allow-ips=*"]
