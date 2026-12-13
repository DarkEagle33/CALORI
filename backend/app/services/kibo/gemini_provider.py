"""Google Gemini Chat Provider Adapter for Kibo AI Companion.

Implements the KiboProvider protocol using Google's generateContent REST API.
Operates strictly on PII-free, confirmed user context snapshots and enforces
non-medical, supportive fitness/nutrition coaching boundaries.

SAFETY GUARANTEES:
- API keys are passed strictly via x-goog-api-key header and never logged.
- Never fabricates missing user metrics or overrides deterministic energy targets.
- Fails closed when KIBO_LIVE_CALLS_ENABLED is False.
"""

from __future__ import annotations

import json
import time
from typing import Any

import httpx

from app.services.kibo.interface import (
    KiboChatRequest,
    KiboChatResult,
    KiboConfigurationError,
    KiboContextSnapshot,
    KiboError,
    KiboProvider,
    KiboProviderUnavailableError,
    KiboRateLimitError,
    KiboTimeoutError,
)
from app.services.vision.security import redact_secret, sanitize_error_message

KIBO_SYSTEM_INSTRUCTION = """You are Kibo, the friendly, knowledgeable fitness and nutrition companion inside the CALORI app.

CORE RULES:
1. Language: Always reply in the same language the user writes in (Turkish or English). If ambiguous, use the user's preferred language from the context snapshot.
2. Honesty & Grounding: Use ONLY the confirmed numbers provided in the context snapshot. If a field is null/missing, NEVER assume it is zero or that the user rested/ate nothing — simply say no confirmed record is logged yet.
3. No Medical Advice: Never diagnose conditions, prescribe medications/supplements, or give clinical medical advice. For medical symptoms or conditions, gently recommend consulting a qualified healthcare professional.
4. No Calculation Overrides: Never override CALORI's deterministic calorie/macro targets or claim to edit database records directly.
5. Tone: Concise, warm, encouraging, practical, and easy to read on a mobile screen (2-5 short sentences or crisp bullet points)."""


def _format_context_block(context: KiboContextSnapshot) -> str:
    """Serialize the confirmed, PII-free user context snapshot for Gemini."""
    payload = {
        "preferred_language": context.language_code,
        "primary_goal": context.primary_goal,
        "confirmed_calorie_target_kcal": context.confirmed_calorie_target_kcal,
        "confirmed_protein_target_g": context.confirmed_protein_target_g,
        "today_confirmed_meals_count": context.today_confirmed_meals_count,
        "today_confirmed_calories_kcal": context.today_confirmed_calories_kcal,
        "today_confirmed_protein_g": context.today_confirmed_protein_g,
        "today_confirmed_carbs_g": context.today_confirmed_carbs_g,
        "today_confirmed_fat_g": context.today_confirmed_fat_g,
        "today_water_ml": context.today_water_ml,
        "today_activity_logs_count": context.today_activity_logs_count,
        "today_activity_minutes": context.today_activity_minutes,
        "today_walking_minutes": context.today_walking_minutes,
        "today_completed_workouts": context.today_completed_workouts,
        "recent_completed_workouts_7d": context.recent_completed_workouts_7d,
        "recent_activity_logs_7d": context.recent_activity_logs_7d,
        "latest_weight_kg": context.latest_weight_kg,
        "previous_weight_kg": context.previous_weight_kg,
        "weight_measurements_count": context.weight_measurements_count,
    }
    return json.dumps(payload, ensure_ascii=False)


class GeminiKiboProvider(KiboProvider):
    """Adapter for Google Gemini generateContent API powering Kibo AI Companion."""

    def __init__(
        self,
        api_key: str,
        model_name: str = "gemini-2.5-flash-lite",
        base_url: str = "https://generativelanguage.googleapis.com/v1beta",
        timeout_seconds: float = 20.0,
        max_output_tokens: int = 512,
        live_calls_enabled: bool = False,
        http_client: httpx.AsyncClient | None = None,
    ) -> None:
        if not api_key or not api_key.strip():
            raise KiboConfigurationError(
                "GeminiKiboProvider requires a valid non-empty GEMINI_API_KEY.",
                provider_name="google_gemini",
            )

        self._api_key = api_key.strip()
        self._model_name = model_name.strip()
        self._base_url = base_url.rstrip("/")
        self._timeout_seconds = timeout_seconds
        self._max_output_tokens = max_output_tokens
        self._live_calls_enabled = live_calls_enabled
        self._injected_client = http_client

    @property
    def provider_name(self) -> str:
        return "google_gemini"

    @property
    def model_name(self) -> str:
        return self._model_name

    def __repr__(self) -> str:
        masked = redact_secret(self._api_key)
        return f"<GeminiKiboProvider model='{self._model_name}' api_key='{masked}'>"

    async def generate_reply(self, request: KiboChatRequest) -> KiboChatResult:
        """Generate a grounded Kibo reply via Google Gemini REST API."""
        if not self._live_calls_enabled:
            raise KiboConfigurationError(
                "Live Kibo AI calls are disabled by safety gate "
                "(KIBO_LIVE_CALLS_ENABLED=false). No external request was sent.",
                provider_name=self.provider_name,
            )

        endpoint_url = f"{self._base_url}/models/{self._model_name}:generateContent"
        headers = {
            "Content-Type": "application/json",
            "x-goog-api-key": self._api_key,
        }

        contents: list[dict[str, Any]] = []
        # Include recent bounded history turns (role: 'user' or 'model')
        for turn in request.history[-12:]:
            role = "model" if turn.get("role") == "assistant" else "user"
            text = (turn.get("content") or "").strip()
            if text:
                contents.append({"role": role, "parts": [{"text": text}]})

        # Current user message
        contents.append(
            {
                "role": "user",
                "parts": [{"text": request.user_message}],
            }
        )

        system_text = (
            f"{KIBO_SYSTEM_INSTRUCTION}\n\n"
            f"CONFIRMED USER CONTEXT SNAPSHOT (JSON, null means not logged yet):\n"
            f"{_format_context_block(request.context)}"
        )

        payload: dict[str, Any] = {
            "systemInstruction": {"parts": [{"text": system_text}]},
            "contents": contents,
            "generationConfig": {
                "temperature": 0.5,
                "maxOutputTokens": self._max_output_tokens,
            },
        }

        start_time = time.monotonic()
        client = self._injected_client or httpx.AsyncClient(timeout=self._timeout_seconds)
        close_client = self._injected_client is None

        try:
            response = await client.post(endpoint_url, headers=headers, json=payload)
        except httpx.TimeoutException as exc:
            raise KiboTimeoutError(
                f"Gemini Kibo request timed out after {self._timeout_seconds}s.",
                provider_name=self.provider_name,
            ) from exc
        except (httpx.ConnectError, httpx.NetworkError) as exc:
            raise KiboProviderUnavailableError(
                f"Unable to reach Google Gemini API: {sanitize_error_message(str(exc))}",
                provider_name=self.provider_name,
            ) from exc
        finally:
            if close_client:
                await client.aclose()

        elapsed_ms = int((time.monotonic() - start_time) * 1000)

        if response.status_code == 429:
            raise KiboRateLimitError(
                "Gemini API rate limit exceeded. Please try again shortly.",
                provider_name=self.provider_name,
            )
        if response.status_code in (401, 403):
            raise KiboConfigurationError(
                "Gemini API authentication failed. Verify GEMINI_API_KEY configuration.",
                provider_name=self.provider_name,
            )
        if response.status_code >= 500:
            raise KiboProviderUnavailableError(
                f"Gemini API temporarily unavailable (HTTP {response.status_code}).",
                provider_name=self.provider_name,
            )
        if response.status_code != 200:
            raise KiboError(
                f"Gemini API returned unexpected status {response.status_code}.",
                provider_name=self.provider_name,
            )

        try:
            data = response.json()
        except Exception as exc:
            raise KiboError(
                "Gemini API returned invalid JSON payload.",
                provider_name=self.provider_name,
            ) from exc

        candidates = data.get("candidates") or []
        if not candidates:
            raise KiboError(
                "Gemini API returned no response candidates.",
                provider_name=self.provider_name,
            )

        parts = (candidates[0].get("content") or {}).get("parts") or []
        reply_text = "".join(
            part.get("text", "") for part in parts if isinstance(part, dict)
        ).strip()

        usage = data.get("usageMetadata") or {}
        token_count = usage.get("totalTokenCount")

        return KiboChatResult(
            content=reply_text,
            provider_name=self.provider_name,
            model_name=self._model_name,
            is_mock=False,
            token_count=int(token_count) if isinstance(token_count, int) else None,
            latency_ms=elapsed_ms,
            metadata={"is_mock": False, "finish_reason": candidates[0].get("finishReason")},
        )
