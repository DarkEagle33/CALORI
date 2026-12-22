"""CALORI FastAPI application entrypoint."""

from __future__ import annotations

from contextlib import asynccontextmanager
import logging
import time
import uuid

from fastapi import FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware

from app.api.health import router as health_router
from app.api.v1 import api_v1_router
from app.core.config import get_settings
from app.core.database import engine
from app.core.security import close_jwks_http_client

logger = logging.getLogger("calori.http")


@asynccontextmanager
async def _lifespan(_application: FastAPI):
    """Manage graceful startup and resource disposal on shutdown."""
    try:
        yield
    finally:
        await close_jwks_http_client()
        await engine.dispose()


def create_application() -> FastAPI:
    """Construct and configure the FastAPI application instance."""
    settings = get_settings()
    is_production = settings.APP_ENV.lower() == "production"

    application = FastAPI(
        title=settings.APP_NAME,
        version=settings.APP_VERSION,
        docs_url=None if is_production else "/docs",
        redoc_url=None if is_production else "/redoc",
        openapi_url=None if is_production else "/openapi.json",
        lifespan=_lifespan,
    )

    application.add_middleware(GZipMiddleware, minimum_size=500)
    application.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @application.middleware("http")
    async def security_headers_and_request_id(request: Request, call_next) -> Response:
        """Attach request correlation ID, timing header, and baseline security headers.

        Never logs request bodies, authorization tokens, or image payloads.
        """
        request_id = request.headers.get("X-Request-ID") or str(uuid.uuid4())
        start = time.perf_counter()
        response: Response = await call_next(request)
        duration_ms = round((time.perf_counter() - start) * 1000.0, 2)

        response.headers["X-Request-ID"] = request_id
        response.headers["X-Process-Time-Ms"] = str(duration_ms)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["Permissions-Policy"] = "geolocation=(), microphone=()"

        logger.debug(
            "http_request method=%s path=%s status=%s duration_ms=%.2f request_id=%s",
            request.method,
            request.url.path,
            response.status_code,
            duration_ms,
            request_id,
        )
        return response

    application.include_router(health_router)
    application.include_router(api_v1_router)
    return application


app = create_application()
