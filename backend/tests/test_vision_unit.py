"""Comprehensive unit tests for CALORI Vision provider interface, MockVisionProvider, image validator, and rate limiter.

Verifies:
1. Provider interface behavior and domain types (preparation states, unknown portions, confidence bounds).
2. MockVisionProvider deterministic outputs, multiple detected items, empty results, timeout, errors.
3. Strict production safeguards: MockVisionProvider and provider factory fail closed when APP_ENV == 'production'.
4. In-memory image validator: magic bytes verification, header dimension extraction, oversized rejection, decompression bomb guard.
5. Per-user sliding window rate limiter: token acquisition, sliding eviction, retry_after calculation, cross-user isolation.
"""

from __future__ import annotations

import struct
import uuid
from decimal import Decimal

import pytest

from app.core.config import Settings
from app.services.vision.image_validator import (
    CorruptedImageError,
    DecompressionBombError,
    ImageDimensionError,
    ImageSizeExceededError,
    InvalidImageSignatureError,
    validate_image_bytes,
)
from app.services.vision.interface import (
    DetectedFoodItem,
    VisionConfigurationError,
    VisionInvalidImageError,
    VisionProviderCapabilities,
    VisionProviderUnavailableError,
    VisionRecognitionRequest,
    VisionTimeoutError,
)
from app.services.vision.mock_provider import (
    DEFAULT_MOCK_DETECTED_ITEMS,
    MockVisionProvider,
)
from app.services.vision.provider_factory import get_vision_provider
from app.services.vision.rate_limiter import PerUserSlidingWindowRateLimiter


def create_minimal_jpeg(width: int = 100, height: int = 100) -> bytes:
    """Construct a minimal valid JPEG byte stream with SOF0 header."""
    soi = b"\xff\xd8"
    app0 = b"\xff\xe0\x00\x10JFIF\x00\x01\x01\x01\x00`\x00`\x00\x00"
    # SOF0: marker (2B), length (2B), precision (1B), height (2B), width (2B), components (1B) + 3*3B
    sof0_payload = struct.pack(">BHHB", 8, height, width, 3) + b"\x01\x11\x00\x02\x11\x01\x03\x11\x01"
    sof0_len = struct.pack(">H", len(sof0_payload) + 2)
    sof0 = b"\xff\xc0" + sof0_len + sof0_payload
    eoi = b"\xff\xd9"
    return soi + app0 + sof0 + eoi


def create_minimal_png(width: int = 100, height: int = 100) -> bytes:
    """Construct a minimal valid PNG byte stream with IHDR chunk."""
    sig = b"\x89PNG\r\n\x1a\n"
    # IHDR chunk: length (4B), type (4B), width (4B), height (4B), bit depth (1B), color (1B), comp (1B), filter (1B), interlace (1B), CRC (4B)
    ihdr_data = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    ihdr = struct.pack(">I", len(ihdr_data)) + b"IHDR" + ihdr_data + b"\x00\x00\x00\x00"
    return sig + ihdr


# ==============================================================================
# 1. Domain Types and Protocol Tests
# ==============================================================================


def test_detected_food_item_domain_integrity() -> None:
    """Verify DetectedFoodItem enforces non-empty names, portion uncertainty, and valid confidence."""
    # Valid item with unknown portion
    item_unknown = DetectedFoodItem(
        food_name_en="Green Salad",
        food_name_tr="Yeşil Salata",
        estimated_portion_quantity=None,
        portion_unit="unknown",
        estimated_grams=None,
        preparation_state="raw",
        confidence_score=Decimal("0.85"),
        uncertainty_notes="Container depth unknown",
    )
    assert item_unknown.portion_unit == "unknown"
    assert item_unknown.estimated_grams is None
    assert item_unknown.preparation_state == "raw"

    # Invalid empty name raises ValueError
    with pytest.raises(ValueError, match="required and cannot be empty"):
        DetectedFoodItem(food_name_en="", food_name_tr="Elma")

    # Invalid confidence score (> 1.0) raises ValueError
    with pytest.raises(ValueError, match="confidence_score must be between 0.0 and 1.0"):
        DetectedFoodItem(
            food_name_en="Apple",
            food_name_tr="Elma",
            confidence_score=Decimal("1.50"),
        )

    # Unknown preparation states gracefully normalize to 'unknown'
    item_norm = DetectedFoodItem(
        food_name_en="Soup",
        food_name_tr="Çorba",
        preparation_state="microwaved_special",
    )
    assert item_norm.preparation_state == "unknown"


def test_vision_recognition_request_integrity() -> None:
    """Verify VisionRecognitionRequest requires non-empty bytes."""
    with pytest.raises(ValueError, match="image_bytes cannot be empty"):
        VisionRecognitionRequest(
            image_bytes=b"",
            mime_type="image/jpeg",
            user_id=uuid.uuid4(),
        )


# ==============================================================================
# 2. Mock Provider Tests
# ==============================================================================


@pytest.mark.asyncio
async def test_mock_vision_provider_deterministic_multi_item_output() -> None:
    """Verify MockVisionProvider returns deterministic multiple detected items."""
    provider = MockVisionProvider()
    assert provider.provider_name == "mock_vision"
    assert provider.model_name == "mock-plate-detector-v1"
    assert provider.capabilities.supports_multi_item is True

    req = VisionRecognitionRequest(
        image_bytes=create_minimal_jpeg(200, 200),
        mime_type="image/jpeg",
        user_id=uuid.uuid4(),
        meal_type_hint="lunch",
    )
    result = await provider.recognize_meal(req)
    assert result.provider_name == "mock_vision"
    assert result.item_count == len(DEFAULT_MOCK_DETECTED_ITEMS)
    assert result.item_count >= 3

    # Check detected item attributes
    chicken = result.detected_items[0]
    assert chicken.food_name_en == "Grilled Chicken Breast"
    assert chicken.preparation_state == "grilled"
    assert chicken.estimated_grams == Decimal("160.0")

    salad = result.detected_items[2]
    assert salad.food_name_en == "Mixed Green Salad"
    assert salad.portion_unit == "unknown"
    assert salad.estimated_grams is None


@pytest.mark.asyncio
async def test_mock_vision_provider_scenarios() -> None:
    """Verify mock provider configurable scenarios: empty, timeout, error, invalid image."""
    req = VisionRecognitionRequest(
        image_bytes=create_minimal_jpeg(100, 100),
        mime_type="image/jpeg",
        user_id=uuid.uuid4(),
    )

    # 1. Force Empty
    empty_provider = MockVisionProvider(force_empty=True)
    res_empty = await empty_provider.recognize_meal(req)
    assert res_empty.item_count == 0
    assert res_empty.raw_metadata["reason"] == "no_food_detected"

    # 2. Force Timeout
    timeout_provider = MockVisionProvider(force_timeout=True)
    with pytest.raises(VisionTimeoutError):
        await timeout_provider.recognize_meal(req)

    # 3. Force Error (service unavailable)
    error_provider = MockVisionProvider(force_error=True)
    with pytest.raises(VisionProviderUnavailableError):
        await error_provider.recognize_meal(req)

    # 4. Force Invalid Image
    invalid_provider = MockVisionProvider(force_invalid_image=True)
    with pytest.raises(VisionInvalidImageError):
        await invalid_provider.recognize_meal(req)

    # 5. Force Malformed Result
    malformed_provider = MockVisionProvider(force_malformed_result=True)
    res_malformed = await malformed_provider.recognize_meal(req)
    assert res_malformed.raw_metadata["malformed_flag"] is True


# ==============================================================================
# 3. Production Configuration Safeguard Tests
# ==============================================================================


def test_mock_provider_fails_closed_in_production(monkeypatch: pytest.MonkeyPatch) -> None:
    """Security test: MockVisionProvider MUST fail closed in production environment."""
    from app.core import config

    # Branch 1: Production + mock provider configuration fails closed
    prod_settings_default = Settings(APP_ENV="production", VISION_PROVIDER="mock", ALLOW_MOCK_VISION=False)
    monkeypatch.setattr(config, "get_settings", lambda: prod_settings_default)
    with pytest.raises(VisionConfigurationError, match="strictly forbidden in production"):
        MockVisionProvider()
    with pytest.raises(VisionConfigurationError, match="cannot be selected in production"):
        get_vision_provider(prod_settings_default)

    # Branch 2: Production + ALLOW_MOCK_VISION=True STILL fails closed (invariant)
    prod_settings_with_bypass = Settings(APP_ENV="production", VISION_PROVIDER="mock", ALLOW_MOCK_VISION=True)
    with pytest.raises(VisionConfigurationError, match="strictly forbidden in production"):
        MockVisionProvider(settings=prod_settings_with_bypass)
    with pytest.raises(VisionConfigurationError, match="cannot be selected in production"):
        get_vision_provider(prod_settings_with_bypass)

    # Branch 3: Production + missing/unsupported real provider fails closed
    prod_settings_missing_provider = Settings(APP_ENV="production", VISION_PROVIDER="vertex_ai_v2")
    with pytest.raises(VisionConfigurationError, match="not supported or not configured"):
        get_vision_provider(prod_settings_missing_provider)

    # Branch 4: Development/test environments can explicitly use MockVisionProvider
    dev_settings = Settings(APP_ENV="development", VISION_PROVIDER="mock", ALLOW_MOCK_VISION=True)
    provider = get_vision_provider(dev_settings)
    assert isinstance(provider, MockVisionProvider)
    direct_mock = MockVisionProvider(settings=dev_settings)
    assert direct_mock.provider_name == "mock_vision"

    # Branch 5: No implicit mock fallback in production (empty provider string fails closed)
    prod_empty_provider = Settings(APP_ENV="production", VISION_PROVIDER="")
    with pytest.raises(VisionConfigurationError, match="not supported or not configured"):
        get_vision_provider(prod_empty_provider)

    # Branch 6: Development environment with ALLOW_MOCK_VISION=False fails closed on mock
    dev_no_mock = Settings(APP_ENV="development", VISION_PROVIDER="mock", ALLOW_MOCK_VISION=False)
    with pytest.raises(VisionConfigurationError, match="disabled by configuration"):
        get_vision_provider(dev_no_mock)



# ==============================================================================
# 4. Image Validator Tests
# ==============================================================================


def test_image_validator_valid_jpeg() -> None:
    """Verify valid JPEG passes validation and returns dimensions without decompression."""
    jpeg_bytes = create_minimal_jpeg(640, 480)
    result = validate_image_bytes(jpeg_bytes, claimed_mime_type="image/jpeg")
    assert result.format == "jpeg"
    assert result.mime_type == "image/jpeg"
    assert result.width == 640
    assert result.height == 480
    assert result.size_bytes == len(jpeg_bytes)


def test_image_validator_valid_png() -> None:
    """Verify valid PNG passes validation."""
    png_bytes = create_minimal_png(320, 240)
    result = validate_image_bytes(png_bytes, claimed_mime_type="image/png")
    assert result.format == "png"
    assert result.width == 320
    assert result.height == 240


def test_image_validator_rejects_invalid_magic_bytes() -> None:
    """Verify file with invalid signature is rejected with InvalidImageSignatureError."""
    fake_jpeg = b"NOT_A_REAL_IMAGE_JUST_TEXT"
    with pytest.raises(InvalidImageSignatureError, match="Unsupported or invalid image file signature"):
        validate_image_bytes(fake_jpeg, claimed_mime_type="image/jpeg")


def test_image_validator_rejects_mime_mismatch() -> None:
    """Verify claimed MIME mismatch with actual signature is rejected."""
    jpeg_bytes = create_minimal_jpeg(100, 100)
    with pytest.raises(InvalidImageSignatureError, match="does not match actual signature"):
        validate_image_bytes(jpeg_bytes, claimed_mime_type="image/png")


def test_image_validator_rejects_oversized_payload() -> None:
    """Verify payload exceeding max_bytes raises ImageSizeExceededError."""
    large_payload = b"\xff\xd8" + b"\x00" * 1000
    with pytest.raises(ImageSizeExceededError, match="exceeds maximum limit"):
        validate_image_bytes(large_payload, max_bytes=500)


def test_image_validator_rejects_extreme_dimensions_and_decompression_bombs() -> None:
    """Verify decompression bomb protection rejects excessive pixel counts."""
    # 1. Under minimum dimension
    tiny_jpeg = create_minimal_jpeg(5, 5)
    with pytest.raises(ImageDimensionError, match="smaller than minimum allowed"):
        validate_image_bytes(tiny_jpeg, min_dimension=10)

    # 2. Over max dimension
    huge_dim_jpeg = create_minimal_jpeg(5000, 100)
    with pytest.raises(ImageDimensionError, match="exceed maximum allowed"):
        validate_image_bytes(huge_dim_jpeg, max_dimension=4096)

    # 3. Decompression bomb pixel threshold
    bomb_jpeg = create_minimal_jpeg(4000, 4000)  # 16,000,000 pixels
    with pytest.raises(DecompressionBombError, match="exceeds safe processing threshold"):
        validate_image_bytes(bomb_jpeg, max_pixels=10_000_000)


def test_image_validator_rejects_truncated_stream() -> None:
    """Verify truncated JPEG header raises CorruptedImageError."""
    truncated = b"\xff\xd8\xff\xc0\x00\x05\x08"
    with pytest.raises(CorruptedImageError):
        validate_image_bytes(truncated)


# ==============================================================================
# 5. Per-User Sliding Window Rate Limiter Tests
# ==============================================================================


def test_rate_limiter_sliding_window_and_isolation() -> None:
    """Verify per-user rate limiting enforces limits and isolates users."""
    limiter = PerUserSlidingWindowRateLimiter(max_requests=3, window_seconds=60.0)
    user_a = uuid.uuid4()
    user_b = uuid.uuid4()

    # User A: 3 requests allowed
    assert limiter.acquire(user_a)[0] is True
    assert limiter.acquire(user_a)[0] is True
    assert limiter.acquire(user_a)[0] is True

    # User A: 4th request blocked with retry_after
    allowed, retry_after = limiter.acquire(user_a)
    assert allowed is False
    assert retry_after > 0

    # User B is NOT blocked by User A's exhaustion
    assert limiter.acquire(user_b)[0] is True
    assert limiter.acquire(user_b)[0] is True

    # Reset User A allows immediate requests
    limiter.reset(user_a)
    assert limiter.acquire(user_a)[0] is True


def test_rate_limiter_concurrent_threads_and_boundary_conditions() -> None:
    """Stress test rate limiter under multi-threaded concurrency and verify boundary behavior."""
    import concurrent.futures

    max_reqs = 5
    limiter = PerUserSlidingWindowRateLimiter(max_requests=max_reqs, window_seconds=60.0)
    target_user = uuid.uuid4()

    results: list[tuple[bool, int]] = []

    def _worker():
        return limiter.acquire(target_user)

    # 20 concurrent threads attempting to acquire simultaneously
    with concurrent.futures.ThreadPoolExecutor(max_workers=10) as executor:
        futures = [executor.submit(_worker) for _ in range(20)]
        for f in concurrent.futures.as_completed(futures):
            results.append(f.result())

    allowed_count = sum(1 for allowed, _ in results if allowed)
    blocked_count = sum(1 for allowed, _ in results if not allowed)

    assert allowed_count == max_reqs, f"Expected exactly {max_reqs} allowed, got {allowed_count}"
    assert blocked_count == 20 - max_reqs, f"Expected exactly {20 - max_reqs} blocked, got {blocked_count}"
    for allowed, retry_after in results:
        if not allowed:
            assert retry_after >= 1


def test_rate_limiter_configurable_from_settings(monkeypatch: pytest.MonkeyPatch) -> None:
    """Verify get_vision_rate_limiter initializes with configurable limit from settings."""
    from app.core import config
    from app.services.vision import rate_limiter

    custom_settings = Settings(VISION_RATE_LIMIT_PER_MINUTE=25)
    monkeypatch.setattr(config, "get_settings", lambda: custom_settings)
    # Reset singleton to test initialization
    monkeypatch.setattr(rate_limiter, "_global_rate_limiter", None)

    configured_limiter = rate_limiter.get_vision_rate_limiter()
    assert configured_limiter.max_requests == 25
    assert configured_limiter.window_seconds == 60.0

