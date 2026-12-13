"""Unit tests for GeminiKiboProvider and Kibo provider factory."""

from __future__ import annotations

import uuid

import httpx
import pytest

from app.core.config import Settings
from app.services.kibo import (
    GeminiKiboProvider,
    KiboChatRequest,
    KiboConfigurationError,
    KiboContextSnapshot,
    KiboProviderUnavailableError,
    KiboRateLimitError,
    get_kibo_provider,
)


def _sample_request() -> KiboChatRequest:
    return KiboChatRequest(
        user_id=uuid.uuid4(),
        conversation_id=uuid.uuid4(),
        user_message="Bugün kaç kalori aldım?",
        context=KiboContextSnapshot(
            language_code="tr",
            primary_goal="lose_weight",
            confirmed_calorie_target_kcal=2000,
            today_confirmed_meals_count=2,
            today_confirmed_calories_kcal=1150.0,
            today_confirmed_protein_g=82.0,
        ),
        history=({"role": "user", "content": "Merhaba"}, {"role": "assistant", "content": "Merhaba!"}),
    )


def test_get_kibo_provider_selects_gemini_when_enabled() -> None:
    cfg = Settings(
        APP_ENV="production",
        KIBO_PROVIDER="gemini",
        KIBO_PROVIDER_ENABLED=True,
        KIBO_LIVE_CALLS_ENABLED=True,
        GEMINI_API_KEY="AIzaTestDummyKey12345",
        KIBO_GEMINI_MODEL="gemini-2.5-flash-lite",
    )
    provider = get_kibo_provider(cfg)
    assert isinstance(provider, GeminiKiboProvider)
    assert provider.provider_name == "google_gemini"
    assert provider.model_name == "gemini-2.5-flash-lite"


def test_get_kibo_provider_fails_closed_without_api_key() -> None:
    cfg = Settings(
        APP_ENV="production",
        KIBO_PROVIDER="gemini",
        KIBO_PROVIDER_ENABLED=True,
        KIBO_LIVE_CALLS_ENABLED=True,
        GEMINI_API_KEY="",
    )
    with pytest.raises(KiboConfigurationError):
        get_kibo_provider(cfg)


@pytest.mark.asyncio
async def test_gemini_kibo_provider_blocks_when_live_calls_disabled() -> None:
    provider = GeminiKiboProvider(
        api_key="AIzaTestDummyKey12345",
        live_calls_enabled=False,
    )
    with pytest.raises(KiboConfigurationError):
        await provider.generate_reply(_sample_request())


@pytest.mark.asyncio
async def test_gemini_kibo_provider_parses_success_response() -> None:
    def handler(request: httpx.Request) -> httpx.Response:
        assert request.headers["x-goog-api-key"] == "AIzaTestDummyKey12345"
        assert request.url.path.endswith("/models/gemini-2.5-flash-lite:generateContent")
        return httpx.Response(
            200,
            json={
                "candidates": [
                    {
                        "content": {
                            "parts": [
                                {"text": "Bugün onaylı 2 öğünde toplam 1150 kcal ve 82 g protein aldın."}
                            ]
                        },
                        "finishReason": "STOP",
                    }
                ],
                "usageMetadata": {"totalTokenCount": 42},
            },
        )

    transport = httpx.MockTransport(handler)
    async with httpx.AsyncClient(transport=transport) as client:
        provider = GeminiKiboProvider(
            api_key="AIzaTestDummyKey12345",
            live_calls_enabled=True,
            http_client=client,
        )
        result = await provider.generate_reply(_sample_request())

    assert "1150 kcal" in result.content
    assert result.is_mock is False
    assert result.provider_name == "google_gemini"
    assert result.token_count == 42


@pytest.mark.asyncio
async def test_gemini_kibo_provider_maps_rate_limit_and_5xx() -> None:
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(lambda req: httpx.Response(429, json={"error": "quota"}))
    ) as client_429:
        provider = GeminiKiboProvider(
            api_key="AIzaTestDummyKey12345",
            live_calls_enabled=True,
            http_client=client_429,
        )
        with pytest.raises(KiboRateLimitError):
            await provider.generate_reply(_sample_request())

    async with httpx.AsyncClient(
        transport=httpx.MockTransport(lambda req: httpx.Response(503, json={"error": "down"}))
    ) as client_503:
        provider = GeminiKiboProvider(
            api_key="AIzaTestDummyKey12345",
            live_calls_enabled=True,
            http_client=client_503,
        )
        with pytest.raises(KiboProviderUnavailableError):
            await provider.generate_reply(_sample_request())
