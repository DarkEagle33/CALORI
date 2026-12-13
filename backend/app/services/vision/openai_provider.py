"""OpenAI Vision Provider Adapter for CALORI.

Implements the VisionProvider protocol using OpenAI's chat/completions REST API.
Operates via in-memory image bytes (data URI), strict structured outputs (json_schema),
and domain error mapping.

SAFETY GUARANTEES:
- No persistent storage of raw image bytes.
- API keys are passed strictly in authorization headers and redacted in all representations.
- Never fabricates authoritative calories or macronutrients.
"""

from __future__ import annotations

import base64
import json
import time
from typing import Any

import httpx

from app.services.vision.interface import (
    VisionConfigurationError,
    VisionError,
    VisionInvalidImageError,
    VisionProvider,
    VisionProviderCapabilities,
    VisionProviderUnavailableError,
    VisionRateLimitExceededError,
    VisionRecognitionRequest,
    VisionRecognitionResult,
    VisionTimeoutError,
)
from app.services.vision.model_registry import (
    estimate_recognition_cost,
    validate_model_selection,
)
from app.services.vision.prompt_templates import (
    OPENAI_RESPONSE_SCHEMA,
    VISION_FOOD_DETECTION_PROMPT,
    VISION_SYSTEM_INSTRUCTION,
    parse_detected_items,
)
from app.services.vision.security import redact_secret, sanitize_error_message


class OpenAIVisionProvider(VisionProvider):
    """Adapter for OpenAI Vision API (e.g. gpt-4o-mini, gpt-4o)."""

    def __init__(
        self,
        api_key: str,
        model_name: str = "gpt-6-luna",
        base_url: str = "https://api.openai.com/v1",
        timeout_seconds: float = 15.0,
        max_output_tokens: int = 1024,
        image_detail: str = "low",
        live_calls_enabled: bool = False,
        allow_unverified_model: bool = False,
        http_client: httpx.AsyncClient | None = None,
    ) -> None:
        if not api_key or not api_key.strip():
            raise VisionConfigurationError(
                "OpenAIVisionProvider requires a valid non-empty API key.",
                provider_name="openai",
            )

        self._api_key = api_key.strip()
        self._model_name = model_name.strip()
        self._base_url = base_url.rstrip("/")
        self._timeout_seconds = timeout_seconds
        self._max_output_tokens = max_output_tokens
        self._image_detail = image_detail if image_detail in ("low", "high", "auto") else "low"
        self._live_calls_enabled = live_calls_enabled
        self._injected_client = http_client

        # Verify model against official lifecycle registry
        self._model_metadata = validate_model_selection(
            provider_name="openai",
            model_id=self._model_name,
            allow_unverified=allow_unverified_model,
        )

    @property
    def provider_name(self) -> str:
        return "openai"

    @property
    def model_name(self) -> str | None:
        return self._model_name

    @property
    def capabilities(self) -> VisionProviderCapabilities:
        return VisionProviderCapabilities(
            provider_name=self.provider_name,
            supports_multi_item=True,
            supports_portion_estimation=True,
            supports_preparation_state=True,
            max_image_bytes=5 * 1024 * 1024,
            supported_mime_types=("image/jpeg", "image/png", "image/webp"),
        )

    def __repr__(self) -> str:
        masked = redact_secret(self._api_key)
        return f"<OpenAIVisionProvider model='{self._model_name}' api_key='{masked}'>"

    async def recognize_meal(
        self,
        request: VisionRecognitionRequest,
    ) -> VisionRecognitionResult:
        """Submit sanitized image bytes to OpenAI and parse structured candidate items."""
        if not self._live_calls_enabled:
            raise VisionConfigurationError(
                "Live vision provider calls are disabled by safety gate "
                "(VISION_LIVE_CALLS_ENABLED=false, monthly budget $0.00). "
                f"No external network request was sent to {self.provider_name}.",
                provider_name=self.provider_name,
            )

        b64_image = base64.b64encode(request.image_bytes).decode("ascii")
        data_uri = f"data:{request.mime_type};base64,{b64_image}"

        endpoint_url = f"{self._base_url}/chat/completions"
        headers = {
            "Content-Type": "application/json",
            "Authorization": f"Bearer {self._api_key}",
        }

        # Build prompt
        prompt_text = VISION_FOOD_DETECTION_PROMPT
        if request.meal_type_hint:
            prompt_text += f"\nUser meal category hint: {request.meal_type_hint}."

        payload: dict[str, Any] = {
            "model": self._model_name,
            "messages": [
                {
                    "role": "system",
                    "content": VISION_SYSTEM_INSTRUCTION,
                },
                {
                    "role": "user",
                    "content": [
                        {
                            "type": "text",
                            "text": prompt_text,
                        },
                        {
                            "type": "image_url",
                            "image_url": {
                                "url": data_uri,
                                "detail": self._image_detail,
                            },
                        },
                    ],
                },
            ],
            "response_format": {
                "type": "json_schema",
                "json_schema": OPENAI_RESPONSE_SCHEMA,
            },
            "temperature": 0.2,
            "max_tokens": self._max_output_tokens,
        }

        start_time = time.monotonic()
        client = self._injected_client or httpx.AsyncClient(timeout=self._timeout_seconds)
        close_client = self._injected_client is None

        try:
            response = await client.post(
                endpoint_url,
                headers=headers,
                json=payload,
            )
        except httpx.TimeoutException as exc:
            raise VisionTimeoutError(
                f"OpenAI API request timed out after {self._timeout_seconds}s.",
                provider_name=self.provider_name,
            ) from exc
        except (httpx.ConnectError, httpx.NetworkError) as exc:
            raise VisionProviderUnavailableError(
                f"Unable to reach OpenAI API endpoint: {sanitize_error_message(str(exc))}",
                provider_name=self.provider_name,
            ) from exc
        finally:
            if close_client:
                await client.aclose()

        elapsed_ms = int((time.monotonic() - start_time) * 1000)

        # Handle HTTP error statuses
        if response.status_code != 200:
            self._handle_http_error(response)

        # Parse OpenAI response
        try:
            resp_data = response.json()
        except Exception as exc:
            raise VisionError(
                "OpenAI returned invalid or non-JSON HTTP response.",
                provider_name=self.provider_name,
            ) from exc

        choices = resp_data.get("choices") or []
        if not choices:
            return VisionRecognitionResult(
                provider_name=self.provider_name,
                model_name=self._model_name,
                detected_items=[],
                raw_metadata={
                    "latency_ms": elapsed_ms,
                    "reason": "no_choices_returned",
                },
            )

        first_choice = choices[0]
        message = first_choice.get("message", {})
        raw_text = message.get("content") or ""

        if not raw_text.strip():
            return VisionRecognitionResult(
                provider_name=self.provider_name,
                model_name=self._model_name,
                detected_items=[],
                raw_metadata={
                    "latency_ms": elapsed_ms,
                    "reason": "empty_content",
                },
            )

        try:
            structured_data = json.loads(raw_text)
        except json.JSONDecodeError as exc:
            raise VisionError(
                "Failed to parse structured JSON text from OpenAI choice output.",
                provider_name=self.provider_name,
            ) from exc

        raw_items = structured_data.get("items")
        if not isinstance(raw_items, list):
            raise VisionError(
                "OpenAI response did not contain an 'items' array.",
                provider_name=self.provider_name,
            )

        detected_items = parse_detected_items(raw_items)

        # Collect sanitized usage metadata and cost governance
        usage_data = resp_data.get("usage", {})
        prompt_tokens = usage_data.get("prompt_tokens")
        completion_tokens = usage_data.get("completion_tokens")
        cost_estimate = estimate_recognition_cost(
            model_id=self._model_name,
            prompt_tokens=prompt_tokens,
            completion_tokens=completion_tokens,
            image_count=1,
        )

        metadata: dict[str, Any] = {
            "provider": self.provider_name,
            "model": self._model_name,
            "latency_ms": elapsed_ms,
            "usage": {
                "prompt_tokens": prompt_tokens,
                "completion_tokens": completion_tokens,
                "total_tokens": usage_data.get("total_tokens"),
            },
            "estimated_cost": (
                {
                    "input_usd": str(cost_estimate.estimated_input_cost_usd),
                    "output_usd": str(cost_estimate.estimated_output_cost_usd),
                    "total_usd": str(cost_estimate.estimated_total_cost_usd),
                    "currency": cost_estimate.currency,
                    "pricing_catalog_version": cost_estimate.pricing_catalog_version,
                }
                if cost_estimate
                else None
            ),
            "finish_reason": first_choice.get("finish_reason"),
        }

        return VisionRecognitionResult(
            provider_name=self.provider_name,
            model_name=self._model_name,
            detected_items=detected_items,
            raw_metadata=metadata,
        )

    def _handle_http_error(self, response: httpx.Response) -> None:
        """Map upstream OpenAI HTTP errors to domain VisionError types."""
        status_code = response.status_code
        err_body = sanitize_error_message(response.text)

        if status_code in (401, 403):
            raise VisionConfigurationError(
                f"OpenAI API authentication failed (HTTP {status_code}): {err_body}",
                provider_name=self.provider_name,
            )

        if status_code == 429:
            raise VisionRateLimitExceededError(
                f"OpenAI API rate limit or quota exceeded: {err_body}",
                provider_name=self.provider_name,
            )

        if status_code == 400:
            if "image" in err_body.lower() or "invalid_image" in err_body.lower():
                raise VisionInvalidImageError(
                    f"OpenAI rejected image payload: {err_body}",
                    provider_name=self.provider_name,
                )
            raise VisionError(
                f"OpenAI bad request (HTTP 400): {err_body}",
                provider_name=self.provider_name,
            )

        if status_code in (500, 502, 503, 504):
            raise VisionProviderUnavailableError(
                f"OpenAI API service unavailable (HTTP {status_code}): {err_body}",
                provider_name=self.provider_name,
            )

        raise VisionError(
            f"OpenAI API returned unhandled HTTP {status_code}: {err_body}",
            provider_name=self.provider_name,
        )
