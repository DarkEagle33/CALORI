"""Health and readiness check response schemas."""

from __future__ import annotations

from pydantic import BaseModel


class HealthResponse(BaseModel):
    """Response model for `GET /health` (process liveness)."""

    status: str
    service: str
    version: str
    environment: str


class ReadinessResponse(BaseModel):
    """Response model for `GET /ready` (dependency readiness)."""

    status: str
    service: str
    version: str
    environment: str
    database: str
    latency_ms: float
    vision_provider_enabled: bool
    vision_live_calls_enabled: bool
