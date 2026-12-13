"""API tests for CALORI Vision recognition endpoint (Package 5B).

Verifies:
1. Unauthenticated requests are rejected with 401.
2. Valid JPEG/PNG/WebP upload creates an unconfirmed draft in 'pending_confirmation'.
3. Multi-item detected items are persisted with preparation state and confidence scores.
4. Data Integrity:
   - ZERO MealEntry records created.
   - ZERO NutritionDay calorie/macro changes.
   - Status remains pending_confirmation (not completed).
5. Input Validation:
   - Invalid MIME rejected with 415.
   - Mismatched signature rejected with 415.
   - Oversized payload (> 5MB) rejected with 413.
   - Malformed/corrupted images rejected with 422.
   - Decompression bomb dimensions (> 4096px) rejected with 422.
6. Rate Limiting: 10 requests allowed, 11th returns 429 with Retry-After.
7. Resilience: Timeout yields 504, unavailable yields 503.
8. Multi-tenancy: User B cannot access or confirm User A's draft.
"""

from __future__ import annotations

import struct
import uuid
from collections.abc import AsyncGenerator
from datetime import datetime, timezone
from decimal import Decimal

import pytest
import pytest_asyncio
from fastapi import status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import event, select
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import (
    get_current_user,
    get_db_session,
    get_rls_db_session,
    get_vision_provider,
    get_vision_rate_limiter,
)
from app.main import create_application
from app.models import Base
from app.models.nutrition import (
    AIFoodAnalysis,
    AIFoodAnalysisItem,
    MealEntry,
    NutritionDay,
)
from app.schemas.auth import AuthenticatedUser
from app.services.vision.mock_provider import MockVisionProvider
from app.services.vision.rate_limiter import PerUserSlidingWindowRateLimiter

USER_A_ID = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
USER_B_ID = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"


def create_minimal_jpeg(width: int = 100, height: int = 100) -> bytes:
    """Construct a minimal valid JPEG byte stream with SOF0 header."""
    soi = b"\xff\xd8"
    app0 = b"\xff\xe0\x00\x10JFIF\x00\x01\x01\x01\x00`\x00`\x00\x00"
    sof0_payload = struct.pack(">BHHB", 8, height, width, 3) + b"\x01\x11\x00\x02\x11\x01\x03\x11\x01"
    sof0_len = struct.pack(">H", len(sof0_payload) + 2)
    sof0 = b"\xff\xc0" + sof0_len + sof0_payload
    eoi = b"\xff\xd9"
    return soi + app0 + sof0 + eoi


def create_minimal_png(width: int = 100, height: int = 100) -> bytes:
    """Construct a minimal valid PNG byte stream with IHDR chunk."""
    sig = b"\x89PNG\r\n\x1a\n"
    ihdr_data = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    ihdr = struct.pack(">I", len(ihdr_data)) + b"IHDR" + ihdr_data + b"\x00\x00\x00\x00"
    return sig + ihdr


def create_minimal_webp(width: int = 100, height: int = 100) -> bytes:
    """Construct a minimal valid WebP VP8 byte stream."""
    riff_header = b"RIFF"
    webp_format = b"WEVP"
    vp8_fourcc = b"VP8 "
    keyframe_header = b"\x00\x00\x00\x9d\x01\x2a"
    dims = struct.pack("<HH", width, height)
    vp8_payload = keyframe_header + dims + b"\x00" * 10
    vp8_chunk = vp8_fourcc + struct.pack("<I", len(vp8_payload)) + vp8_payload
    file_size = len(webp_format) + len(vp8_chunk)
    return riff_header + struct.pack("<I", file_size) + b"WEBP" + vp8_chunk


@pytest_asyncio.fixture()
async def test_engine():
    """Create an isolated in-memory SQLite async engine with PRAGMA foreign_keys = ON."""
    engine = create_async_engine(
        "sqlite+aiosqlite:///:memory:",
        echo=False,
    )

    @event.listens_for(engine.sync_engine, "connect")
    def _enable_fks(dbapi_connection, _):
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    try:
        yield engine
    finally:
        await engine.dispose()


@pytest_asyncio.fixture()
async def session_factory(test_engine):
    """Provide an async session factory for the test engine."""
    return async_sessionmaker(
        bind=test_engine,
        class_=AsyncSession,
        expire_on_commit=False,
        autoflush=False,
    )


def build_vision_test_app(
    session_factory,
    active_user: AuthenticatedUser | None,
    provider_override=None,
    rate_limiter_override=None,
):
    """Build a test FastAPI instance with overridden session, auth, and vision components."""
    app = create_application()

    async def _override_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    async def _override_rls_db_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db_session] = _override_db_session
    app.dependency_overrides[get_rls_db_session] = _override_rls_db_session

    if active_user is not None:
        app.dependency_overrides[get_current_user] = lambda: active_user

    if provider_override is not None:
        app.dependency_overrides[get_vision_provider] = lambda: provider_override

    limiter = rate_limiter_override or PerUserSlidingWindowRateLimiter(max_requests=10, window_seconds=60)
    app.dependency_overrides[get_vision_rate_limiter] = lambda: limiter

    return app




# ==============================================================================
# 1. Unauthenticated Request Rejection
# ==============================================================================


@pytest.mark.asyncio
async def test_unauthenticated_vision_recognize_rejected(session_factory) -> None:
    """Verify that requests without JWT tokens are rejected with 401 Unauthorized."""
    app = build_vision_test_app(session_factory, active_user=None)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        jpeg_bytes = create_minimal_jpeg(100, 100)
        files = {"image": ("meal.jpg", jpeg_bytes, "image/jpeg")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_401_UNAUTHORIZED


# ==============================================================================
# 2. Successful Recognition & Data Integrity Verification
# ==============================================================================


@pytest.mark.asyncio
async def test_valid_meal_photo_creates_pending_confirmation_draft(session_factory) -> None:
    """Verify valid meal photo creates unconfirmed multi-item draft without modifying daily calories."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    jpeg_bytes = create_minimal_jpeg(640, 480)
    files = {"image": ("healthy_lunch.jpg", jpeg_bytes, "image/jpeg")}
    data = {"meal_type": "lunch"}

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        response = await client.post(
            "/api/v1/nutrition/ai/recognize",
            files=files,
            data=data,
        )
        assert response.status_code == status.HTTP_201_CREATED, response.text
        body = response.json()

        # Check response structure
        assert body["status"] == "pending_confirmation"
        assert body["requires_confirmation"] is True
        assert body["source_type"] == "meal_photo"
        assert body["provider_name"] == "mock_vision"
        assert len(body["detected_items"]) == 3

        item_names = [i["food_name_en"] for i in body["detected_items"]]
        assert "Grilled Chicken Breast" in item_names
        assert "Cooked White Rice" in item_names
        assert "Mixed Green Salad" in item_names

        analysis_id = body["analysis_id"]

    # Verify Data Integrity in Database
    async with session_factory() as session:
        # 1. MealEntry count MUST be 0
        meal_entries = (await session.execute(select(MealEntry))).scalars().all()
        assert len(meal_entries) == 0, "No MealEntry should be created during recognition!"

        # 2. NutritionDay count MUST be 0
        nutrition_days = (await session.execute(select(NutritionDay))).scalars().all()
        assert len(nutrition_days) == 0, "No NutritionDay should be created or updated during recognition!"

        # 3. AIFoodAnalysis MUST exist in pending_confirmation with child items
        analysis = await session.get(AIFoodAnalysis, uuid.UUID(analysis_id))
        assert analysis is not None
        assert analysis.status == "pending_confirmation"
        assert analysis.source_type == "meal_photo"
        assert analysis.raw_response_json.get("meal_type_hint") == "lunch"
        # Zero fabricated macro values on unconfirmed parent draft
        assert analysis.estimated_calories_kcal is None
        assert analysis.estimated_protein_grams is None
        assert analysis.estimated_carbs_grams is None
        assert analysis.estimated_fat_grams is None

        items_stmt = select(AIFoodAnalysisItem).where(
            AIFoodAnalysisItem.ai_food_analysis_id == uuid.UUID(analysis_id)
        )
        items = (await session.execute(items_stmt)).scalars().all()
        assert len(items) == 3

        # Verify unknown portions remain strictly unknown in database
        salad = next(i for i in items if i.food_name_en == "Mixed Green Salad")
        assert salad.portion_unit == "unknown"
        assert salad.estimated_portion_quantity is None
        assert salad.estimated_grams is None
        assert salad.preparation_state == "raw"



@pytest.mark.asyncio
async def test_valid_png_and_webp_accepted(session_factory) -> None:
    """Verify PNG and WebP images are accepted and parsed successfully."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. PNG
        png_bytes = create_minimal_png(300, 300)
        resp_png = await client.post(
            "/api/v1/nutrition/ai/recognize",
            files={"image": ("plate.png", png_bytes, "image/png")},
        )
        assert resp_png.status_code == status.HTTP_201_CREATED

        # 2. WebP
        webp_bytes = create_minimal_webp(400, 400)
        resp_webp = await client.post(
            "/api/v1/nutrition/ai/recognize",
            files={"image": ("plate.webp", webp_bytes, "image/webp")},
        )
        assert resp_webp.status_code == status.HTTP_201_CREATED


# ==============================================================================
# 3. Input Validation and Security Guard Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_invalid_mime_type_rejected(session_factory) -> None:
    """Verify unsupported MIME type is rejected with 415."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        files = {"image": ("document.pdf", b"%PDF-1.4\nfake", "application/pdf")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_415_UNSUPPORTED_MEDIA_TYPE


@pytest.mark.asyncio
async def test_magic_byte_signature_mismatch_rejected(session_factory) -> None:
    """Verify payload claiming image/jpeg but containing plain text is rejected with 415."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    async with AsyncClient(transport=transport, base_url="http://test") as client:
        files = {"image": ("fake.jpg", b"NOT_A_REAL_JPEG", "image/jpeg")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_415_UNSUPPORTED_MEDIA_TYPE


@pytest.mark.asyncio
async def test_oversized_payload_rejected(session_factory) -> None:
    """Verify payload exceeding 5MB is rejected with 413 Payload Too Large."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    # 5MB + 100 bytes
    huge_payload = b"\xff\xd8" + b"\x00" * (5 * 1024 * 1024 + 100)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        files = {"image": ("huge.jpg", huge_payload, "image/jpeg")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_413_REQUEST_ENTITY_TOO_LARGE


@pytest.mark.asyncio
async def test_decompression_bomb_dimensions_rejected(session_factory) -> None:
    """Verify image with dimensions > 4096px is rejected with 422 Unprocessable Entity."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    bomb_jpeg = create_minimal_jpeg(5000, 5000)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        files = {"image": ("bomb.jpg", bomb_jpeg, "image/jpeg")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "dimension" in response.json()["detail"].lower()


@pytest.mark.asyncio
async def test_corrupted_image_rejected(session_factory) -> None:
    """Verify corrupted image stream with truncated header is rejected with 422."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    corrupted_jpeg = b"\xff\xd8\xff\xc0\x00\x11\x08"  # Truncated SOF0
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        files = {"image": ("corrupted.jpg", corrupted_jpeg, "image/jpeg")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY


# ==============================================================================
# 4. Rate Limiting Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_rate_limiting_enforcement(session_factory) -> None:
    """Verify that exceeding 10 requests per minute triggers 429 with Retry-After header."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    rate_limiter = PerUserSlidingWindowRateLimiter(max_requests=10, window_seconds=60)
    app = build_vision_test_app(
        session_factory,
        active_user=user,
        rate_limiter_override=rate_limiter,
    )
    transport = ASGITransport(app=app)

    jpeg_bytes = create_minimal_jpeg(100, 100)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # First 10 requests should succeed
        for i in range(10):
            files = {"image": (f"meal_{i}.jpg", jpeg_bytes, "image/jpeg")}
            res = await client.post("/api/v1/nutrition/ai/recognize", files=files)
            assert res.status_code == status.HTTP_201_CREATED, f"Request {i+1} failed"

        # 11th request must be rate limited
        files = {"image": ("meal_11.jpg", jpeg_bytes, "image/jpeg")}
        res_limit = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert res_limit.status_code == status.HTTP_429_TOO_MANY_REQUESTS
        assert "Retry-After" in res_limit.headers
        assert int(res_limit.headers["Retry-After"]) >= 1


# ==============================================================================
# 5. Resilience & Provider Error Handling Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_vision_provider_timeout_handled(session_factory) -> None:
    """Verify timeout in vision provider returns 504 Gateway Timeout."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    timeout_provider = MockVisionProvider(force_timeout=True)
    app = build_vision_test_app(
        session_factory,
        active_user=user,
        provider_override=timeout_provider,
    )
    transport = ASGITransport(app=app)

    jpeg_bytes = create_minimal_jpeg(100, 100)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        files = {"image": ("meal.jpg", jpeg_bytes, "image/jpeg")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_504_GATEWAY_TIMEOUT


@pytest.mark.asyncio
async def test_vision_provider_unavailable_handled(session_factory) -> None:
    """Verify service unavailability in vision provider returns 503 Service Unavailable."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    error_provider = MockVisionProvider(force_error=True)
    app = build_vision_test_app(
        session_factory,
        active_user=user,
        provider_override=error_provider,
    )
    transport = ASGITransport(app=app)

    jpeg_bytes = create_minimal_jpeg(100, 100)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        files = {"image": ("meal.jpg", jpeg_bytes, "image/jpeg")}
        response = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert response.status_code == status.HTTP_503_SERVICE_UNAVAILABLE


# ==============================================================================
# 6. Multi-Tenancy Isolation Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_cross_user_isolation(session_factory) -> None:
    """Verify User B cannot access or discard User A's unconfirmed vision draft."""
    user_a = AuthenticatedUser(user_id=USER_A_ID, email="user_a@calori.app")
    user_b = AuthenticatedUser(user_id=USER_B_ID, email="user_b@calori.app")

    app_a = build_vision_test_app(session_factory, active_user=user_a)
    app_b = build_vision_test_app(session_factory, active_user=user_b)

    transport_a = ASGITransport(app=app_a)
    transport_b = ASGITransport(app=app_b)

    jpeg_bytes = create_minimal_jpeg(100, 100)

    # 1. User A creates a draft
    async with AsyncClient(transport=transport_a, base_url="http://test") as client_a:
        files = {"image": ("user_a_meal.jpg", jpeg_bytes, "image/jpeg")}
        res = await client_a.post("/api/v1/nutrition/ai/recognize", files=files)
        assert res.status_code == status.HTTP_201_CREATED
        analysis_id = res.json()["analysis_id"]

    # 2. User B tries to read User A's draft -> 404
    async with AsyncClient(transport=transport_b, base_url="http://test") as client_b:
        get_res = await client_b.get(f"/api/v1/nutrition/ai-analyses/{analysis_id}")
        assert get_res.status_code == status.HTTP_404_NOT_FOUND

        discard_res = await client_b.post(f"/api/v1/nutrition/ai-analyses/{analysis_id}/discard")
        assert discard_res.status_code == status.HTTP_404_NOT_FOUND


@pytest.mark.asyncio
async def test_legacy_confirm_endpoint_rejects_multi_item_draft(session_factory) -> None:
    """Verify that calling the legacy single-item confirm endpoint on a multi-item draft fails with 422."""
    user = AuthenticatedUser(user_id=USER_A_ID, email="eater@calori.app")
    app = build_vision_test_app(session_factory, active_user=user)
    transport = ASGITransport(app=app)

    jpeg_bytes = create_minimal_jpeg(100, 100)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        # Create draft
        files = {"image": ("plate.jpg", jpeg_bytes, "image/jpeg")}
        res = await client.post("/api/v1/nutrition/ai/recognize", files=files)
        assert res.status_code == status.HTTP_201_CREATED
        analysis_id = res.json()["analysis_id"]

        # Attempt legacy single-item confirmation
        confirm_payload = {
            "meal_type": "lunch",
            "log_date": "2026-04-06",
            "portion_grams": 250.0,
        }
        confirm_res = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm",
            json=confirm_payload,
        )
        assert confirm_res.status_code == status.HTTP_422_UNPROCESSABLE_ENTITY
        assert "Multi-item meal photo analyses cannot be confirmed via the single-item endpoint" in confirm_res.json()["detail"]

