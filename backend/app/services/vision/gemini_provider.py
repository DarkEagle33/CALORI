"""Google Gemini Multimodal Vision Provider Adapter for CALORI.

Implements the VisionProvider protocol using Google's generateContent REST API.
Operates via in-memory image bytes, structured JSON output schemas, and strict error classification.

SAFETY GUARANTEES:
- No persistent storage of raw image bytes.
- API keys are passed strictly in request headers (x-goog-api-key) and never logged.
- Never fabricates authoritative calories or macronutrients.
"""

from __future__ import annotations

import asyncio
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
    GEMINI_RESPONSE_SCHEMA,
    VISION_FOOD_DETECTION_PROMPT,
    VISION_SYSTEM_INSTRUCTION,
    parse_detected_items,
)
from app.services.vision.security import redact_secret, sanitize_error_message


class GeminiVisionProvider(VisionProvider):
    """Adapter for Google Gemini Vision API (e.g. gemini-1.5-flash)."""

    def __init__(
        self,
        api_key: str,
        model_name: str = "gemini-3.5-flash-lite",
        base_url: str = "https://generativelanguage.googleapis.com/v1beta",
        timeout_seconds: float = 15.0,
        max_output_tokens: int = 1024,
        live_calls_enabled: bool = False,
        allow_unverified_model: bool = False,
        http_client: httpx.AsyncClient | None = None,
    ) -> None:
        if not api_key or not api_key.strip():
            raise VisionConfigurationError(
                "GeminiVisionProvider requires a valid non-empty API key.",
                provider_name="google_gemini",
            )

        self._api_key = api_key.strip()
        self._model_name = model_name.strip()
        self._base_url = base_url.rstrip("/")
        self._timeout_seconds = timeout_seconds
        self._max_output_tokens = max_output_tokens
        self._live_calls_enabled = live_calls_enabled
        self._injected_client = http_client

        # Verify model against official lifecycle registry
        self._model_metadata = validate_model_selection(
            provider_name="google_gemini",
            model_id=self._model_name,
            allow_unverified=allow_unverified_model,
        )

    @property
    def provider_name(self) -> str:
        return "google_gemini"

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
        return f"<GeminiVisionProvider model='{self._model_name}' api_key='{masked}'>"

    _FALLBACK_MODELS: tuple[str, ...] = (
        "gemini-3.5-flash-lite",
        "gemini-3.8-flash",
    )

    def _candidate_models(self) -> list[str]:
        """Return primary model followed by verified stable fallback models (deduplicated)."""
        models = [self._model_name]
        for fallback in self._FALLBACK_MODELS:
            if fallback != self._model_name and fallback not in models:
                models.append(fallback)
        return models

    async def recognize_meal(
        self,
        request: VisionRecognitionRequest,
    ) -> VisionRecognitionResult:
        """Submit sanitized image bytes to Gemini with automatic fallback on transient 503/5xx/429."""
        if not self._live_calls_enabled:
            raise VisionConfigurationError(
                "Live vision provider calls are disabled by safety gate "
                "(VISION_LIVE_CALLS_ENABLED=false, monthly budget $0.00). "
                f"No external network request was sent to {self.provider_name}.",
                provider_name=self.provider_name,
            )

        b64_image = base64.b64encode(request.image_bytes).decode("ascii")

        headers = {
            "Content-Type": "application/json",
            "x-goog-api-key": self._api_key,
        }

        # Build multimodal prompt
        prompt_text = VISION_FOOD_DETECTION_PROMPT
        if request.meal_type_hint:
            prompt_text += f"\nUser meal category hint: {request.meal_type_hint}."

        payload: dict[str, Any] = {
            "contents": [
                {
                    "parts": [
                        {
                            "inline_data": {
                                "mime_type": request.mime_type,
                                "data": b64_image,
                            }
                        },
                        {
                            "text": prompt_text,
                        },
                    ]
                }
            ],
            "systemInstruction": {
                "parts": [{"text": VISION_SYSTEM_INSTRUCTION}]
            },
            "generationConfig": {
                "responseMimeType": "application/json",
                "responseSchema": GEMINI_RESPONSE_SCHEMA,
                "temperature": 0.2,
                "maxOutputTokens": max(self._max_output_tokens, 2048),
            },
        }

        start_time = time.monotonic()
        client = self._injected_client or httpx.AsyncClient(timeout=self._timeout_seconds)
        close_client = self._injected_client is None
        candidate_models = self._candidate_models()
        response: httpx.Response | None = None
        active_model = self._model_name

        try:
            for idx, model_name in enumerate(candidate_models):
                active_model = model_name
                endpoint_url = f"{self._base_url}/models/{model_name}:generateContent"
                request_payload = dict(payload)
                gen_cfg = dict(payload["generationConfig"])
                if model_name.startswith("gemini-2.5-"):
                    # Prevent thinking tokens from exhausting maxOutputTokens and truncating JSON
                    gen_cfg["thinkingConfig"] = {"thinkingBudget": 0}
                request_payload["generationConfig"] = gen_cfg
                has_more_fallbacks = idx < len(candidate_models) - 1
                per_attempt_timeout = (
                    min(self._timeout_seconds, 12.0)
                    if has_more_fallbacks
                    else max(self._timeout_seconds, 20.0)
                )
                try:
                    response = await client.post(
                        endpoint_url,
                        headers=headers,
                        json=request_payload,
                        timeout=per_attempt_timeout,
                    )
                except httpx.TimeoutException as exc:
                    if has_more_fallbacks:
                        continue
                    raise VisionTimeoutError(
                        f"Gemini API request timed out after {self._timeout_seconds}s.",
                        provider_name=self.provider_name,
                    ) from exc
                except (httpx.ConnectError, httpx.NetworkError) as exc:
                    raise VisionProviderUnavailableError(
                        f"Unable to reach Google Gemini API endpoint: {sanitize_error_message(str(exc))}",
                        provider_name=self.provider_name,
                    ) from exc

                if response.status_code == 200:
                    break

                # Transient overload / unavailable / rate-limit / missing model: fall back to next verified model
                if response.status_code in (404, 429, 500, 502, 503, 504) and idx < len(candidate_models) - 1:
                    if self._injected_client is None:
                        await asyncio.sleep(0.4)
                    continue

                # Non-retryable error (400, 401, 403) or exhausted all fallbacks
                break
        finally:
            if close_client:
                await client.aclose()

        elapsed_ms = int((time.monotonic() - start_time) * 1000)

        assert response is not None
        # Handle HTTP error statuses
        if response.status_code != 200:
            self._handle_http_error(response)

        # Parse Gemini response
        try:
            resp_data = response.json()
        except Exception as exc:
            raise VisionError(
                "Gemini returned invalid or non-JSON HTTP response.",
                provider_name=self.provider_name,
            ) from exc

        candidates = resp_data.get("candidates") or []
        if not candidates:
            # Check for safety ratings blocks or empty candidate list
            prompt_feedback = resp_data.get("promptFeedback", {})
            block_reason = prompt_feedback.get("blockReason")
            if block_reason:
                raise VisionInvalidImageError(
                    f"Gemini blocked image analysis due to policy: {block_reason}.",
                    provider_name=self.provider_name,
                )
            return VisionRecognitionResult(
                provider_name=self.provider_name,
                model_name=active_model,
                detected_items=[],
                raw_metadata={
                    "latency_ms": elapsed_ms,
                    "reason": "no_candidates_returned",
                    "model": active_model,
                },
            )

        first_candidate = candidates[0]
        content_parts = first_candidate.get("content", {}).get("parts", [])
        text_parts = [
            part["text"]
            for part in content_parts
            if isinstance(part, dict) and isinstance(part.get("text"), str) and not part.get("thought")
        ]
        if not text_parts:
            return VisionRecognitionResult(
                provider_name=self.provider_name,
                model_name=active_model,
                detected_items=[],
                raw_metadata={
                    "latency_ms": elapsed_ms,
                    "reason": "empty_content_parts",
                    "model": active_model,
                },
            )

        raw_text = "\n".join(text_parts).strip()
        if raw_text.startswith("```"):
            raw_text = raw_text.strip("`").strip()
            if raw_text.lower().startswith("json"):
                raw_text = raw_text[4:].strip()
        try:
            structured_data = json.loads(raw_text)
        except json.JSONDecodeError as exc:
            finish_reason = first_candidate.get("finishReason")
            raise VisionError(
                f"Failed to parse structured JSON text from Gemini ({active_model}, finishReason={finish_reason}).",
                provider_name=self.provider_name,
            ) from exc

        raw_items = structured_data.get("items")
        if not isinstance(raw_items, list):
            raise VisionError(
                "Gemini response did not contain an 'items' array.",
                provider_name=self.provider_name,
            )

        detected_items = parse_detected_items(raw_items)

        # Collect sanitized usage metadata and cost governance
        usage_meta = resp_data.get("usageMetadata", {})
        prompt_tokens = usage_meta.get("promptTokenCount")
        candidates_tokens = usage_meta.get("candidatesTokenCount")
        cost_estimate = estimate_recognition_cost(
            model_id=active_model,
            prompt_tokens=prompt_tokens,
            completion_tokens=candidates_tokens,
            image_count=1,
        )

        metadata: dict[str, Any] = {
            "provider": self.provider_name,
            "model": active_model,
            "configured_model": self._model_name,
            "fallback_used": active_model != self._model_name,
            "latency_ms": elapsed_ms,
            "usage": {
                "prompt_tokens": prompt_tokens,
                "candidates_tokens": candidates_tokens,
                "total_tokens": usage_meta.get("totalTokenCount"),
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
            "finish_reason": first_candidate.get("finishReason"),
        }

        return VisionRecognitionResult(
            provider_name=self.provider_name,
            model_name=active_model,
            detected_items=detected_items,
            raw_metadata=metadata,
        )

    def _handle_http_error(self, response: httpx.Response) -> None:
        """Map upstream Google Gemini HTTP errors to domain VisionError types."""
        status_code = response.status_code
        err_body = sanitize_error_message(response.text)

        if status_code in (401, 403):
            raise VisionConfigurationError(
                f"Gemini API authentication failed (HTTP {status_code}): {err_body}",
                provider_name=self.provider_name,
            )

        if status_code == 429:
            raise VisionRateLimitExceededError(
                f"Gemini API rate limit exceeded: {err_body}",
                provider_name=self.provider_name,
            )

        if status_code == 400:
            if "image" in err_body.lower() or "invalid_argument" in err_body.lower():
                raise VisionInvalidImageError(
                    f"Gemini rejected image payload as invalid: {err_body}",
                    provider_name=self.provider_name,
                )
            raise VisionError(
                f"Gemini bad request (HTTP 400): {err_body}",
                provider_name=self.provider_name,
            )

        if status_code in (500, 502, 503, 504):
            raise VisionProviderUnavailableError(
                f"Gemini API service unavailable (HTTP {status_code}): {err_body}",
                provider_name=self.provider_name,
            )

        raise VisionError(
            f"Gemini API returned unhandled HTTP {status_code}: {err_body}",
            provider_name=self.provider_name,
        )
