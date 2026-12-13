"""Vision Provider Factory with strict fail-closed production safety.

Ensures no mock provider can ever silently be selected in production,
and no external paid API is invoked without explicit configuration.
"""

from __future__ import annotations

from app.core.config import Settings, get_settings
from app.services.vision.interface import (
    VisionConfigurationError,
    VisionProvider,
)
from app.services.vision.mock_provider import MockVisionProvider


def get_vision_provider(settings: Settings | None = None) -> VisionProvider:
    """Resolve and return the configured VisionProvider implementation.

    Required invariant:
    A production environment must NEVER select or instantiate MockVisionProvider,
    regardless of ALLOW_MOCK_VISION or other environment variables.
    """
    if settings is None:
        settings = get_settings()

    provider_name = getattr(settings, "VISION_PROVIDER", "").lower().strip()
    is_production = settings.APP_ENV.lower() == "production"

    if provider_name in ("mock", "mock_vision"):
        if is_production:
            raise VisionConfigurationError(
                "MockVisionProvider cannot be selected in production environment under any circumstances. "
                "Configure a valid production vision provider adapter.",
                provider_name="mock_vision",
            )
        if not getattr(settings, "ALLOW_MOCK_VISION", True):
            raise VisionConfigurationError(
                "MockVisionProvider is disabled by configuration (ALLOW_MOCK_VISION=False).",
                provider_name="mock_vision",
            )
        return MockVisionProvider(settings=settings)

    if provider_name in ("gemini", "google", "google_gemini"):
        if not getattr(settings, "VISION_PROVIDER_ENABLED", False):
            raise VisionConfigurationError(
                "Gemini vision provider is disabled by configuration (VISION_PROVIDER_ENABLED=false).",
                provider_name="google_gemini",
            )
        api_key = getattr(settings, "GEMINI_API_KEY", "").strip()
        if not api_key:
            raise VisionConfigurationError(
                "Gemini vision provider selected, but GEMINI_API_KEY is not configured.",
                provider_name="google_gemini",
            )
        from app.services.vision.gemini_provider import GeminiVisionProvider

        return GeminiVisionProvider(
            api_key=api_key,
            model_name=getattr(settings, "GEMINI_MODEL", "gemini-3.5-flash-lite"),
            base_url=getattr(settings, "GEMINI_API_BASE_URL", "https://generativelanguage.googleapis.com/v1beta"),
            timeout_seconds=getattr(settings, "VISION_REQUEST_TIMEOUT_SECONDS", 15.0),
            max_output_tokens=getattr(settings, "VISION_MAX_OUTPUT_TOKENS", 1024),
            live_calls_enabled=getattr(settings, "VISION_LIVE_CALLS_ENABLED", False),
        )

    if provider_name in ("openai", "chatgpt"):
        if not getattr(settings, "VISION_PROVIDER_ENABLED", False):
            raise VisionConfigurationError(
                "OpenAI vision provider is disabled by configuration (VISION_PROVIDER_ENABLED=false).",
                provider_name="openai",
            )
        api_key = getattr(settings, "OPENAI_API_KEY", "").strip()
        if not api_key:
            raise VisionConfigurationError(
                "OpenAI vision provider selected, but OPENAI_API_KEY is not configured.",
                provider_name="openai",
            )
        from app.services.vision.openai_provider import OpenAIVisionProvider

        return OpenAIVisionProvider(
            api_key=api_key,
            model_name=getattr(settings, "OPENAI_MODEL", "gpt-6-luna"),
            base_url=getattr(settings, "OPENAI_API_BASE_URL", "https://api.openai.com/v1"),
            timeout_seconds=getattr(settings, "VISION_REQUEST_TIMEOUT_SECONDS", 15.0),
            max_output_tokens=getattr(settings, "VISION_MAX_OUTPUT_TOKENS", 1024),
            image_detail=getattr(settings, "OPENAI_IMAGE_DETAIL", "low"),
            live_calls_enabled=getattr(settings, "VISION_LIVE_CALLS_ENABLED", False),
        )

    raise VisionConfigurationError(
        f"Configured vision provider '{provider_name}' is not supported or not configured. "
        "Failing closed to prevent unauthorized or missing provider calls.",
        provider_name=provider_name or "unspecified",
    )

