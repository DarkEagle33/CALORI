"""Comprehensive unit tests for commercial Vision Provider Adapters (Gemini and OpenAI).

Verifies:
1. Provider adapter contract conformance (VisionProvider protocol).
2. Structured multimodal request generation (in-memory bytes, headers, prompt).
3. Structured output parsing (dual-language names, portions, preparation states).
4. Zero-Budget Safety: No external request when VISION_LIVE_CALLS_ENABLED=false (default).
5. Edge cases: missing food names, unknown portions, malformed JSON, missing arrays.
6. Upstream error mapping:
   - Timeout -> VisionTimeoutError
   - Rate limit (429) -> VisionRateLimitExceededError
   - Service unavailable (500/503/ConnectError) -> VisionProviderUnavailableError
   - Invalid image (400) -> VisionInvalidImageError
   - Auth failure (401/403) -> VisionConfigurationError
7. Secret redaction: API keys masked in repr, headers, and exception messages.
8. Provider factory resolution and strict fail-closed production safety.
9. Deterministic MockVisionProvider scenarios (single_item, unknown_portion, ambiguous_prep, rate_limit).
"""

from __future__ import annotations

import json
from decimal import Decimal
import uuid

import httpx
import pytest

from app.core.config import Settings
from app.services.vision.gemini_provider import GeminiVisionProvider
from app.services.vision.interface import (
    DetectedFoodItem,
    VisionConfigurationError,
    VisionError,
    VisionInvalidImageError,
    VisionProvider,
    VisionProviderUnavailableError,
    VisionRateLimitExceededError,
    VisionRecognitionRequest,
    VisionTimeoutError,
)
from app.services.vision.mock_provider import MockVisionProvider
from app.services.vision.openai_provider import OpenAIVisionProvider
from app.services.vision.prompt_templates import parse_detected_items
from app.services.vision.provider_factory import get_vision_provider
from app.services.vision.security import (
    redact_secret,
    sanitize_error_message,
    sanitize_headers,
)

DUMMY_JPEG = (
    b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00"
    b"\xff\xdb\x00C\x00\xff\xc0\x00\x0b\x08\x00\x0a\x00\x0a\x01\x01\x11\x00\xff\xd9"
)
SAMPLE_USER_ID = uuid.UUID("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")


def make_request(meal_hint: str | None = None) -> VisionRecognitionRequest:
    return VisionRecognitionRequest(
        image_bytes=DUMMY_JPEG,
        mime_type="image/jpeg",
        user_id=SAMPLE_USER_ID,
        meal_type_hint=meal_hint,
    )


# ==============================================================================
# 1. Security & Redaction Unit Tests
# ==============================================================================


def test_secret_redaction_utilities() -> None:
    """Verify redact_secret, sanitize_headers, and sanitize_error_message mask secrets."""
    assert redact_secret("sk-proj-1234567890abcdef") == "***cdef"
    assert redact_secret("AIzaSyD1234567890", unmasked_prefix=4, unmasked_suffix=4) == "AIza***7890"
    assert redact_secret("short") == "***"
    assert redact_secret(None) == "[EMPTY]"
    assert redact_secret("") == "[EMPTY]"

    headers = {
        "Content-Type": "application/json",
        "x-goog-api-key": "AIzaSySecretApiKey1234567890",
        "Authorization": "Bearer sk-proj-supersecrettoken9999",
        "User-Agent": "CALORI/1.0",
    }
    sanitized = sanitize_headers(headers)
    assert sanitized["Content-Type"] == "application/json"
    assert sanitized["User-Agent"] == "CALORI/1.0"
    assert "AIzaSySecretApiKey1234567890" not in sanitized["x-goog-api-key"]
    assert "sk-proj-supersecrettoken9999" not in sanitized["Authorization"]

    err_msg = "Upstream error with key sk-abcdef123456789012345678 and AIzaSyD987654321012345678901234567890123"
    sanitized_err = sanitize_error_message(err_msg)
    assert "sk-abcdef123456789012345678" not in sanitized_err
    assert "AIzaSyD987654321012345678901234567890123" not in sanitized_err
    assert "[REDACTED_API_KEY]" in sanitized_err


def test_settings_repr_masks_commercial_api_keys() -> None:
    """Verify Settings repr hides GEMINI_API_KEY and OPENAI_API_KEY via repr=False."""
    settings = Settings(
        GEMINI_API_KEY="AIzaSySecretGeminiKey123",
        OPENAI_API_KEY="sk-proj-secretOpenAIKey456",
    )
    dumped = repr(settings)
    assert "AIzaSySecretGeminiKey123" not in dumped
    assert "sk-proj-secretOpenAIKey456" not in dumped


def test_provider_repr_masks_api_key() -> None:
    """Verify Gemini and OpenAI provider repr methods mask keys."""
    gemini = GeminiVisionProvider(api_key="AIzaSy1234567890abcdef")
    openai = OpenAIVisionProvider(api_key="sk-proj-9876543210zyxwvu")
    assert "AIzaSy1234567890abcdef" not in repr(gemini)
    assert "***cdef" in repr(gemini)
    assert "sk-proj-9876543210zyxwvu" not in repr(openai)
    assert "***xwvu" in repr(openai)


# ==============================================================================
# 2. Zero-Budget Safety: Live Calls Disabled Fails Closed
# ==============================================================================


@pytest.mark.asyncio
async def test_gemini_live_calls_disabled_fails_closed_without_network() -> None:
    """Verify Gemini provider fails closed immediately when live_calls_enabled=False (zero network call)."""
    network_called = False

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal network_called
        network_called = True
        return httpx.Response(200, json={})

    mock_client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    provider = GeminiVisionProvider(
        api_key="fake-key",
        live_calls_enabled=False,  # Enforces 0 USD zero budget
        http_client=mock_client,
    )

    with pytest.raises(VisionConfigurationError, match="Live vision provider calls are disabled"):
        await provider.recognize_meal(make_request())

    assert network_called is False, "Network request was made while live calls were disabled!"
    await mock_client.aclose()


@pytest.mark.asyncio
async def test_openai_live_calls_disabled_fails_closed_without_network() -> None:
    """Verify OpenAI provider fails closed immediately when live_calls_enabled=False (zero network call)."""
    network_called = False

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal network_called
        network_called = True
        return httpx.Response(200, json={})

    mock_client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    provider = OpenAIVisionProvider(
        api_key="fake-key",
        live_calls_enabled=False,  # Enforces 0 USD zero budget
        http_client=mock_client,
    )

    with pytest.raises(VisionConfigurationError, match="Live vision provider calls are disabled"):
        await provider.recognize_meal(make_request())

    assert network_called is False, "Network request was made while live calls were disabled!"
    await mock_client.aclose()


# ==============================================================================
# 3. Parsing & Normalization Unit Tests
# ==============================================================================


def test_parse_detected_items_bilingual_and_portions() -> None:
    """Verify parse_detected_items handles valid items, portions, and preparation states."""
    raw = [
        {
            "food_name_en": "Grilled Salmon",
            "food_name_tr": "Izgara Somon",
            "description": "Wild caught grilled salmon fillet",
            "estimated_portion_quantity": 200,
            "portion_unit": "g",
            "estimated_grams": 200,
            "preparation_state": "grilled",
            "confidence_score": 0.95,
            "uncertainty_notes": "Clean visual boundary",
        },
        {
            "food_name_en": "Steamed Broccoli",
            "food_name_tr": "Buharda Brokoli",
            "description": "Green florets",
            "estimated_portion_quantity": None,
            "portion_unit": "unknown",
            "estimated_grams": None,
            "preparation_state": "steamed",
            "confidence_score": 0.88,
            "uncertainty_notes": "Portion depth unknown",
        },
    ]
    parsed = parse_detected_items(raw)
    assert len(parsed) == 2
    salmon = parsed[0]
    assert salmon.food_name_en == "Grilled Salmon"
    assert salmon.food_name_tr == "Izgara Somon"
    assert salmon.estimated_portion_quantity == Decimal("200")
    assert salmon.portion_unit == "g"
    assert salmon.preparation_state == "grilled"
    assert salmon.confidence_score == Decimal("0.95")

    broccoli = parsed[1]
    assert broccoli.estimated_portion_quantity is None
    assert broccoli.portion_unit == "unknown"
    assert broccoli.estimated_grams is None
    assert broccoli.preparation_state == "steamed"


def test_parse_detected_items_edge_cases() -> None:
    """Verify parse_detected_items tolerates missing names, out-of-bounds confidence, and bad units."""
    raw = [
        # Missing food names completely -> skipped
        {"food_name_en": "", "food_name_tr": "", "portion_unit": "g"},
        # Only English -> Turkish copied from English
        {"food_name_en": "Apple", "food_name_tr": "", "portion_unit": "piece"},
        # Unrecognized preparation state -> normalized to unknown
        {"food_name_en": "Soup", "food_name_tr": "Çorba", "preparation_state": "microwaved_deep"},
        # Confidence score > 1.0 -> clamped to 1.0
        {"food_name_en": "Bread", "food_name_tr": "Ekmek", "confidence_score": 1.75},
        # Invalid numeric strings -> set to None
        {"food_name_en": "Rice", "food_name_tr": "Pirinç", "estimated_portion_quantity": "invalid_number"},
    ]
    parsed = parse_detected_items(raw)
    assert len(parsed) == 4

    apple = parsed[0]
    assert apple.food_name_en == "Apple"
    assert apple.food_name_tr == "Apple"
    assert apple.portion_unit == "piece"

    soup = parsed[1]
    assert soup.preparation_state == "unknown"

    bread = parsed[2]
    assert bread.confidence_score == Decimal("1.0")

    rice = parsed[3]
    assert rice.estimated_portion_quantity is None


# ==============================================================================
# 4. Gemini Provider Adapter Tests (with Fake HTTP Transport)
# ==============================================================================


@pytest.mark.asyncio
async def test_gemini_provider_successful_recognition() -> None:
    """Verify GeminiVisionProvider parses valid response and captures usage metadata."""
    gemini_resp_payload = {
        "candidates": [
            {
                "content": {
                    "parts": [
                        {
                            "text": json.dumps({
                                "items": [
                                    {
                                        "food_name_en": "Menemen",
                                        "food_name_tr": "Menemen",
                                        "description": "Turkish egg and tomato dish",
                                        "estimated_portion_quantity": 250.0,
                                        "portion_unit": "g",
                                        "estimated_grams": 250.0,
                                        "preparation_state": "cooked",
                                        "confidence_score": 0.93,
                                        "uncertainty_notes": "Served in skillet",
                                    }
                                ]
                            })
                        }
                    ]
                },
                "finishReason": "STOP",
            }
        ],
        "usageMetadata": {
            "promptTokenCount": 280,
            "candidatesTokenCount": 95,
            "totalTokenCount": 375,
        },
    }

    def handler(request: httpx.Request) -> httpx.Response:
        assert request.headers.get("x-goog-api-key") == "fake-gemini-key"
        assert "models/gemini-3.5-flash-lite:generateContent" in str(request.url)
        body = json.loads(request.read())
        assert "contents" in body
        assert "generationConfig" in body
        return httpx.Response(200, json=gemini_resp_payload)

    mock_client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    provider = GeminiVisionProvider(
        api_key="fake-gemini-key",
        model_name="gemini-3.5-flash-lite",
        live_calls_enabled=True,
        http_client=mock_client,
    )

    assert isinstance(provider, VisionProvider)
    assert provider.provider_name == "google_gemini"
    assert provider.model_name == "gemini-3.5-flash-lite"

    result = await provider.recognize_meal(make_request(meal_hint="breakfast"))
    assert result.provider_name == "google_gemini"
    assert result.model_name == "gemini-3.5-flash-lite"
    assert result.item_count == 1
    item = result.detected_items[0]
    assert item.food_name_en == "Menemen"
    assert item.food_name_tr == "Menemen"
    assert item.preparation_state == "cooked"
    assert item.confidence_score == Decimal("0.93")
    assert result.raw_metadata["usage"]["total_tokens"] == 375
    assert result.raw_metadata["estimated_cost"] is not None
    await mock_client.aclose()


@pytest.mark.asyncio
async def test_gemini_provider_error_mappings() -> None:
    """Verify GeminiVisionProvider maps HTTP 400, 401, 429, 503, and timeouts to domain exceptions."""
    # 1. Timeout
    def timeout_handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ReadTimeout("Simulated read timeout")

    client_timeout = httpx.AsyncClient(transport=httpx.MockTransport(timeout_handler))
    provider = GeminiVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_timeout)
    with pytest.raises(VisionTimeoutError, match="timed out"):
        await provider.recognize_meal(make_request())
    await client_timeout.aclose()

    # 2. Rate limit (429)
    def rlimit_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(429, text="Resource exhausted quota")

    client_rlimit = httpx.AsyncClient(transport=httpx.MockTransport(rlimit_handler))
    provider = GeminiVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_rlimit)
    with pytest.raises(VisionRateLimitExceededError, match="rate limit"):
        await provider.recognize_meal(make_request())
    await client_rlimit.aclose()

    # 3. Auth error (401/403)
    def auth_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(403, text="API key not valid. Please pass a valid API key.")

    client_auth = httpx.AsyncClient(transport=httpx.MockTransport(auth_handler))
    provider = GeminiVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_auth)
    with pytest.raises(VisionConfigurationError, match="authentication failed"):
        await provider.recognize_meal(make_request())
    await client_auth.aclose()

    # 4. Service unavailable (503)
    def unavail_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(503, text="The model is overloaded. Please try again.")

    client_unavail = httpx.AsyncClient(transport=httpx.MockTransport(unavail_handler))
    provider = GeminiVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_unavail)
    with pytest.raises(VisionProviderUnavailableError, match="service unavailable"):
        await provider.recognize_meal(make_request())
    await client_unavail.aclose()

    # 5. Invalid image (400)
    def bad_img_handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(400, text="Invalid argument: image bytes could not be decoded.")

    client_bad_img = httpx.AsyncClient(transport=httpx.MockTransport(bad_img_handler))
    provider = GeminiVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_bad_img)
    with pytest.raises(VisionInvalidImageError, match="rejected image payload"):
        await provider.recognize_meal(make_request())
    await client_bad_img.aclose()


@pytest.mark.asyncio
async def test_gemini_provider_malformed_json_response() -> None:
    """Verify GeminiVisionProvider raises VisionError when response is not valid JSON."""
    gemini_resp = {
        "candidates": [
            {
                "content": {
                    "parts": [{"text": "NOT_JSON_CONTENT"}]
                }
            }
        ]
    }
    client = httpx.AsyncClient(transport=httpx.MockTransport(lambda req: httpx.Response(200, json=gemini_resp)))
    provider = GeminiVisionProvider(api_key="k", live_calls_enabled=True, http_client=client)
    with pytest.raises(VisionError, match="Failed to parse structured JSON"):
        await provider.recognize_meal(make_request())
    await client.aclose()


# ==============================================================================
# 5. OpenAI Provider Adapter Tests (with Fake HTTP Transport)
# ==============================================================================


@pytest.mark.asyncio
async def test_openai_provider_successful_recognition() -> None:
    """Verify OpenAIVisionProvider parses structured output and captures usage metadata."""
    openai_resp_payload = {
        "id": "chatcmpl-test-123",
        "choices": [
            {
                "finish_reason": "stop",
                "message": {
                    "role": "assistant",
                    "content": json.dumps({
                        "items": [
                            {
                                "food_name_en": "Lentil Soup",
                                "food_name_tr": "Mercimek Çorbası",
                                "description": "Traditional red lentil soup in a bowl",
                                "estimated_portion_quantity": 1.0,
                                "portion_unit": "bowl",
                                "estimated_grams": 300.0,
                                "preparation_state": "boiled",
                                "confidence_score": 0.96,
                                "uncertainty_notes": "Standard restaurant bowl serving",
                            }
                        ]
                    }),
                },
            }
        ],
        "usage": {
            "prompt_tokens": 310,
            "completion_tokens": 85,
            "total_tokens": 395,
        },
    }

    def handler(request: httpx.Request) -> httpx.Response:
        assert request.headers.get("Authorization") == "Bearer fake-openai-key"
        assert "/chat/completions" in str(request.url)
        body = json.loads(request.read())
        assert body["model"] == "gpt-6-luna"
        assert "response_format" in body
        return httpx.Response(200, json=openai_resp_payload)

    mock_client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    provider = OpenAIVisionProvider(
        api_key="fake-openai-key",
        model_name="gpt-6-luna",
        live_calls_enabled=True,
        http_client=mock_client,
    )

    assert isinstance(provider, VisionProvider)
    assert provider.provider_name == "openai"
    assert provider.model_name == "gpt-6-luna"

    result = await provider.recognize_meal(make_request(meal_hint="dinner"))
    assert result.provider_name == "openai"
    assert result.model_name == "gpt-6-luna"
    assert result.item_count == 1
    item = result.detected_items[0]
    assert item.food_name_en == "Lentil Soup"
    assert item.food_name_tr == "Mercimek Çorbası"
    assert item.portion_unit == "bowl"
    assert item.preparation_state == "boiled"
    assert item.confidence_score == Decimal("0.96")
    assert result.raw_metadata["usage"]["total_tokens"] == 395
    assert result.raw_metadata["estimated_cost"] is not None
    await mock_client.aclose()


@pytest.mark.asyncio
async def test_openai_provider_error_mappings() -> None:
    """Verify OpenAIVisionProvider maps HTTP 400, 401, 429, 500, and timeouts to domain exceptions."""
    # 1. Timeout
    client_timeout = httpx.AsyncClient(
        transport=httpx.MockTransport(lambda req: (_ for _ in ()).throw(httpx.ReadTimeout("Timeout")))
    )
    provider = OpenAIVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_timeout)
    with pytest.raises(VisionTimeoutError, match="timed out"):
        await provider.recognize_meal(make_request())
    await client_timeout.aclose()

    # 2. Rate limit / Quota (429)
    client_rlimit = httpx.AsyncClient(
        transport=httpx.MockTransport(lambda req: httpx.Response(429, text="You exceeded your current quota"))
    )
    provider = OpenAIVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_rlimit)
    with pytest.raises(VisionRateLimitExceededError, match="quota exceeded"):
        await provider.recognize_meal(make_request())
    await client_rlimit.aclose()

    # 3. Auth failure (401)
    client_auth = httpx.AsyncClient(
        transport=httpx.MockTransport(lambda req: httpx.Response(401, text="Incorrect API key provided"))
    )
    provider = OpenAIVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_auth)
    with pytest.raises(VisionConfigurationError, match="authentication failed"):
        await provider.recognize_meal(make_request())
    await client_auth.aclose()

    # 4. Service unavailable (500)
    client_unavail = httpx.AsyncClient(
        transport=httpx.MockTransport(lambda req: httpx.Response(500, text="Internal server error"))
    )
    provider = OpenAIVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_unavail)
    with pytest.raises(VisionProviderUnavailableError, match="service unavailable"):
        await provider.recognize_meal(make_request())
    await client_unavail.aclose()

    # 5. Invalid image (400)
    client_bad_img = httpx.AsyncClient(
        transport=httpx.MockTransport(lambda req: httpx.Response(400, text="Invalid image data in request"))
    )
    provider = OpenAIVisionProvider(api_key="k", live_calls_enabled=True, http_client=client_bad_img)
    with pytest.raises(VisionInvalidImageError, match="rejected image payload"):
        await provider.recognize_meal(make_request())
    await client_bad_img.aclose()


# ==============================================================================
# 6. Provider Factory & Strict Fail-Closed Safeguards
# ==============================================================================


def test_provider_factory_resolution_and_safeguards() -> None:
    """Verify get_vision_provider resolves gemini and openai and fails closed without keys or in production."""
    # 1. Disabled provider fails closed
    settings_disabled_gemini = Settings(
        APP_ENV="development",
        VISION_PROVIDER="gemini",
        VISION_PROVIDER_ENABLED=False,
        GEMINI_API_KEY="valid-key",
    )
    with pytest.raises(VisionConfigurationError, match="is disabled by configuration"):
        get_vision_provider(settings_disabled_gemini)

    # 2. Gemini without key fails closed
    settings_no_gemini_key = Settings(
        APP_ENV="development",
        VISION_PROVIDER="gemini",
        VISION_PROVIDER_ENABLED=True,
        GEMINI_API_KEY="",
    )
    with pytest.raises(VisionConfigurationError, match="GEMINI_API_KEY is not configured"):
        get_vision_provider(settings_no_gemini_key)

    # 3. Gemini with key resolves
    settings_gemini = Settings(
        APP_ENV="development",
        VISION_PROVIDER="gemini",
        VISION_PROVIDER_ENABLED=True,
        GEMINI_API_KEY="AIzaSyValidKey",
        GEMINI_MODEL="gemini-3.5-flash-lite",
    )
    p_gemini = get_vision_provider(settings_gemini)
    assert isinstance(p_gemini, GeminiVisionProvider)
    assert p_gemini.provider_name == "google_gemini"

    # 4. OpenAI without key fails closed
    settings_no_openai_key = Settings(
        APP_ENV="development",
        VISION_PROVIDER="openai",
        VISION_PROVIDER_ENABLED=True,
        OPENAI_API_KEY="",
    )
    with pytest.raises(VisionConfigurationError, match="OPENAI_API_KEY is not configured"):
        get_vision_provider(settings_no_openai_key)

    # 5. OpenAI with key resolves
    settings_openai = Settings(
        APP_ENV="development",
        VISION_PROVIDER="openai",
        VISION_PROVIDER_ENABLED=True,
        OPENAI_API_KEY="sk-proj-validKey",
        OPENAI_MODEL="gpt-6-luna",
    )
    p_openai = get_vision_provider(settings_openai)
    assert isinstance(p_openai, OpenAIVisionProvider)
    assert p_openai.provider_name == "openai"

    # 6. Mock in production fails closed ALWAYS
    settings_prod_mock = Settings(
        APP_ENV="production",
        VISION_PROVIDER="mock",
        ALLOW_MOCK_VISION=True,
    )
    with pytest.raises(VisionConfigurationError, match="cannot be selected in production"):
        get_vision_provider(settings_prod_mock)

    # 7. Unknown provider fails closed
    settings_unknown = Settings(
        APP_ENV="development",
        VISION_PROVIDER="anthropic_claude",
    )
    with pytest.raises(VisionConfigurationError, match="not supported"):
        get_vision_provider(settings_unknown)


# ==============================================================================
# 7. MockVisionProvider Scenarios (Part 8)
# ==============================================================================


@pytest.mark.asyncio
async def test_mock_provider_deterministic_scenarios() -> None:
    """Verify MockVisionProvider handles all required deterministic scenarios."""
    req = make_request()

    # 1. Single item
    p_single = MockVisionProvider(scenario="single_item")
    res_single = await p_single.recognize_meal(req)
    assert res_single.item_count == 1
    assert res_single.detected_items[0].food_name_en == "Red Lentil Soup"

    # 2. Unknown portion
    p_unknown = MockVisionProvider(scenario="unknown_portion")
    res_unknown = await p_unknown.recognize_meal(req)
    assert res_unknown.item_count == 1
    assert res_unknown.detected_items[0].portion_unit == "unknown"
    assert res_unknown.detected_items[0].estimated_portion_quantity is None

    # 3. Ambiguous prep
    p_ambiguous = MockVisionProvider(scenario="ambiguous_prep")
    res_ambiguous = await p_ambiguous.recognize_meal(req)
    assert res_ambiguous.item_count == 1
    assert res_ambiguous.detected_items[0].preparation_state == "unknown"

    # 4. Empty
    p_empty = MockVisionProvider(scenario="empty")
    res_empty = await p_empty.recognize_meal(req)
    assert res_empty.item_count == 0

    # 5. Timeout
    p_timeout = MockVisionProvider(scenario="timeout")
    with pytest.raises(VisionTimeoutError):
        await p_timeout.recognize_meal(req)

    # 6. Unavailable
    p_unavail = MockVisionProvider(scenario="unavailable")
    with pytest.raises(VisionProviderUnavailableError):
        await p_unavail.recognize_meal(req)

    # 7. Invalid image
    p_inv = MockVisionProvider(scenario="invalid_image")
    with pytest.raises(VisionInvalidImageError):
        await p_inv.recognize_meal(req)

    # 8. Malformed
    p_malformed = MockVisionProvider(scenario="malformed")
    res_malformed = await p_malformed.recognize_meal(req)
    assert res_malformed.raw_metadata.get("malformed_flag") is True

    # 9. Rate limit
    p_rl = MockVisionProvider(scenario="rate_limit")
    with pytest.raises(VisionRateLimitExceededError):
        await p_rl.recognize_meal(req)
