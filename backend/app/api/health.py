"""Health and readiness check endpoint router."""

from __future__ import annotations

import time

from fastapi import APIRouter, Depends, Response, status
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings, get_settings
from app.core.database import get_db_session
from app.schemas.health import HealthResponse, ReadinessResponse

router = APIRouter(tags=["Health"])


@router.get("/health", response_model=HealthResponse)
async def health_check(
    settings: Settings = Depends(get_settings),
) -> HealthResponse:
    """Return service liveness and environment metadata."""
    return HealthResponse(
        status="ok",
        service=settings.APP_NAME,
        version=settings.APP_VERSION,
        environment=settings.APP_ENV,
    )


@router.get("/ready", response_model=ReadinessResponse)
async def readiness_check(
    response: Response,
    session: AsyncSession = Depends(get_db_session),
    settings: Settings = Depends(get_settings),
) -> ReadinessResponse:
    """Verify database connectivity and return safe operational readiness metadata."""
    start = time.perf_counter()
    db_status = "ok"
    overall_status = "ready"
    try:
        await session.execute(text("SELECT 1"))
    except Exception:
        db_status = "unavailable"
        overall_status = "not_ready"
        response.status_code = status.HTTP_503_SERVICE_UNAVAILABLE

    latency_ms = round((time.perf_counter() - start) * 1000.0, 2)
    return ReadinessResponse(
        status=overall_status,
        service=settings.APP_NAME,
        version=settings.APP_VERSION,
        environment=settings.APP_ENV,
        database=db_status,
        latency_ms=latency_ms,
        vision_provider_enabled=settings.VISION_PROVIDER_ENABLED,
        vision_live_calls_enabled=settings.VISION_LIVE_CALLS_ENABLED,
    )
