"""Official Model Lifecycle Registry, Metadata, and Cost Governance for Multimodal Vision Providers.

Tracks verified models, lifecycle states, token limits, and versioned pricing tables.
Enforces that unverified, experimental, or deprecated models are never silently selected in production.
"""

from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal
from typing import Literal

from app.services.vision.interface import VisionConfigurationError

ModelLifecycleStatus = Literal["stable", "preview", "deprecated", "unverified"]
ProviderName = Literal["google_gemini", "openai", "mock_vision"]


@dataclass(frozen=True)
class VisionModelMetadata:
    """Immutable metadata and operational limits for a verified vision-capable model."""

    model_id: str
    provider: ProviderName
    lifecycle_status: ModelLifecycleStatus
    vision_capable: bool
    structured_output_capable: bool
    context_window_tokens: int
    max_output_tokens: int
    supported_image_formats: tuple[str, ...]
    input_cost_per_million_usd: Decimal
    output_cost_per_million_usd: Decimal
    cost_per_standard_image_usd: Decimal
    official_reference_url: str
    notes: str = ""

    @property
    def is_production_candidate(self) -> bool:
        """Only stable, vision-capable, structured-output capable models may serve production traffic."""
        return (
            self.lifecycle_status == "stable"
            and self.vision_capable
            and self.structured_output_capable
        )


# ==============================================================================
# Versioned Pricing Table & Model Catalog (Version 2026.11)
# ==============================================================================

PRICING_CATALOG_VERSION = "2026.11"

VERIFIED_VISION_MODELS: dict[str, VisionModelMetadata] = {
    # --------------------------------------------------------------------------
    # Google Gemini Models (Official Docs: https://ai.google.dev/gemini-api/docs/models)
    # --------------------------------------------------------------------------
    "gemini-2.5-flash-lite": VisionModelMetadata(
        model_id="gemini-2.5-flash-lite",
        provider="google_gemini",
        lifecycle_status="stable",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=1_048_576,
        max_output_tokens=8_192,
        supported_image_formats=("image/jpeg", "image/png", "image/webp"),
        input_cost_per_million_usd=Decimal("0.10"),
        output_cost_per_million_usd=Decimal("0.40"),
        cost_per_standard_image_usd=Decimal("0.0000258"),
        official_reference_url="https://ai.google.dev/gemini-api/docs/models/gemini",
        notes="Production-ready low-cost Google Gemini 2.5 Flash-Lite multimodal model.",
    ),
    "gemini-2.5-flash": VisionModelMetadata(
        model_id="gemini-2.5-flash",
        provider="google_gemini",
        lifecycle_status="stable",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=1_048_576,
        max_output_tokens=8_192,
        supported_image_formats=("image/jpeg", "image/png", "image/webp"),
        input_cost_per_million_usd=Decimal("0.30"),
        output_cost_per_million_usd=Decimal("2.50"),
        cost_per_standard_image_usd=Decimal("0.0000774"),
        official_reference_url="https://ai.google.dev/gemini-api/docs/models/gemini",
        notes="Production-ready Google Gemini 2.5 Flash multimodal model with structured outputs.",
    ),
    "gemini-3.5-flash-lite": VisionModelMetadata(
        model_id="gemini-3.5-flash-lite",
        provider="google_gemini",
        lifecycle_status="stable",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=1_048_576,
        max_output_tokens=8_192,
        supported_image_formats=("image/jpeg", "image/png", "image/webp"),
        input_cost_per_million_usd=Decimal("0.30"),
        output_cost_per_million_usd=Decimal("2.50"),
        cost_per_standard_image_usd=Decimal("0.0000774"),  # 258 image tokens @ $0.30/1M
        official_reference_url="https://ai.google.dev/gemini-api/docs/models/gemini",
        notes="Active high-efficiency multimodal model; recommended current production candidate.",
    ),
    "gemini-3.8-flash": VisionModelMetadata(
        model_id="gemini-3.8-flash",
        provider="google_gemini",
        lifecycle_status="stable",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=1_048_576,
        max_output_tokens=8_192,
        supported_image_formats=("image/jpeg", "image/png", "image/webp"),
        input_cost_per_million_usd=Decimal("0.75"),
        output_cost_per_million_usd=Decimal("3.75"),
        cost_per_standard_image_usd=Decimal("0.0001935"),  # 258 image tokens @ $0.75/1M
        official_reference_url="https://ai.google.dev/gemini-api/docs/models/gemini",
        notes="High-performance, complex workflow model with structured outputs.",
    ),
    "gemini-1.5-flash": VisionModelMetadata(
        model_id="gemini-1.5-flash",
        provider="google_gemini",
        lifecycle_status="deprecated",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=1_048_576,
        max_output_tokens=8_192,
        supported_image_formats=("image/jpeg", "image/png", "image/webp"),
        input_cost_per_million_usd=Decimal("0.075"),
        output_cost_per_million_usd=Decimal("0.30"),
        cost_per_standard_image_usd=Decimal("0.00013"),
        official_reference_url="https://ai.google.dev/gemini-api/docs/deprecations",
        notes="DEPRECATED / SHUT DOWN (Sept 24, 2025). Retained for historical test & migration tracking.",
    ),
    "gemini-2.0-flash": VisionModelMetadata(
        model_id="gemini-2.0-flash",
        provider="google_gemini",
        lifecycle_status="deprecated",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=1_048_576,
        max_output_tokens=8_192,
        supported_image_formats=("image/jpeg", "image/png", "image/webp"),
        input_cost_per_million_usd=Decimal("0.10"),
        output_cost_per_million_usd=Decimal("0.40"),
        cost_per_standard_image_usd=Decimal("0.00015"),
        official_reference_url="https://ai.google.dev/gemini-api/docs/deprecations",
        notes="DEPRECATED / SHUT DOWN (June 1, 2026). Retained for historical test & migration tracking.",
    ),
    "gemini-1.5-pro": VisionModelMetadata(
        model_id="gemini-1.5-pro",
        provider="google_gemini",
        lifecycle_status="deprecated",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=2_097_152,
        max_output_tokens=8_192,
        supported_image_formats=("image/jpeg", "image/png", "image/webp"),
        input_cost_per_million_usd=Decimal("1.25"),
        output_cost_per_million_usd=Decimal("5.00"),
        cost_per_standard_image_usd=Decimal("0.00130"),
        official_reference_url="https://ai.google.dev/gemini-api/docs/deprecations",
        notes="DEPRECATED / SHUT DOWN. Retained for historical test & migration tracking.",
    ),
    # --------------------------------------------------------------------------
    # OpenAI Models (Official Docs: https://platform.openai.com/docs/models)
    # --------------------------------------------------------------------------
    "gpt-6-luna": VisionModelMetadata(
        model_id="gpt-6-luna",
        provider="openai",
        lifecycle_status="stable",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=128_000,
        max_output_tokens=16_384,
        supported_image_formats=("image/jpeg", "image/png", "image/webp", "image/gif"),
        input_cost_per_million_usd=Decimal("0.10"),
        output_cost_per_million_usd=Decimal("0.50"),
        cost_per_standard_image_usd=Decimal("0.0000085"),  # 85 tokens @ $0.10/1M
        official_reference_url="https://platform.openai.com/docs/models",
        notes="Active high-efficiency multimodal model; recommended long-term OpenAI production candidate.",
    ),
    "gpt-4o-mini": VisionModelMetadata(
        model_id="gpt-4o-mini",
        provider="openai",
        lifecycle_status="deprecated",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=128_000,
        max_output_tokens=16_384,
        supported_image_formats=("image/jpeg", "image/png", "image/webp", "image/gif"),
        input_cost_per_million_usd=Decimal("0.15"),
        output_cost_per_million_usd=Decimal("0.60"),
        cost_per_standard_image_usd=Decimal("0.00001275"),  # Low detail 85 tokens @ $0.15/1M
        official_reference_url="https://platform.openai.com/docs/deprecations",
        notes="DEPRECATED (Notice: Oct 14, 2026; Shutdown: Jan 14, 2027). Replaced by gpt-6-luna.",
    ),
    "gpt-4o": VisionModelMetadata(
        model_id="gpt-4o",
        provider="openai",
        lifecycle_status="deprecated",
        vision_capable=True,
        structured_output_capable=True,
        context_window_tokens=128_000,
        max_output_tokens=16_384,
        supported_image_formats=("image/jpeg", "image/png", "image/webp", "image/gif"),
        input_cost_per_million_usd=Decimal("2.50"),
        output_cost_per_million_usd=Decimal("10.00"),
        cost_per_standard_image_usd=Decimal("0.0002125"),  # Low detail 85 tokens @ $2.50/1M
        official_reference_url="https://platform.openai.com/docs/deprecations",
        notes="DEPRECATED (Notice: Oct 14, 2026; Shutdown: Jan 14, 2027). Replaced by newer generation.",
    ),
}


def get_model_metadata(model_id: str) -> VisionModelMetadata | None:
    """Look up a model in the verified registry."""
    return VERIFIED_VISION_MODELS.get(model_id.strip().lower())


def validate_model_selection(
    provider_name: str,
    model_id: str,
    allow_unverified: bool = False,
) -> VisionModelMetadata:
    """Verify that a chosen model identifier is known, supported, and production-eligible.

    Fails closed if the model is unverified, deprecated, or mismatched to the provider.
    """
    clean_id = model_id.strip().lower()
    meta = get_model_metadata(clean_id)

    if meta is None:
        if not allow_unverified:
            raise VisionConfigurationError(
                f"Model '{model_id}' is UNVERIFIED in CALORI's model registry. "
                "Only officially verified stable models may be configured.",
                provider_name=provider_name,
            )
        # Create unverified fallback metadata if explicitly allowed
        return VisionModelMetadata(
            model_id=clean_id,
            provider="openai" if "gpt" in clean_id else "google_gemini",
            lifecycle_status="unverified",
            vision_capable=True,
            structured_output_capable=True,
            context_window_tokens=128_000,
            max_output_tokens=4_096,
            supported_image_formats=("image/jpeg", "image/png", "image/webp"),
            input_cost_per_million_usd=Decimal("0.00"),
            output_cost_per_million_usd=Decimal("0.00"),
            cost_per_standard_image_usd=Decimal("0.00"),
            official_reference_url="unknown",
            notes="Unverified custom model identifier.",
        )

    # Provider mismatch check
    normalized_provider = provider_name.strip().lower()
    if normalized_provider in ("gemini", "google", "google_gemini") and meta.provider != "google_gemini":
        raise VisionConfigurationError(
            f"Configured model '{model_id}' belongs to '{meta.provider}', not Google Gemini.",
            provider_name=provider_name,
        )
    if normalized_provider in ("openai", "chatgpt") and meta.provider != "openai":
        raise VisionConfigurationError(
            f"Configured model '{model_id}' belongs to '{meta.provider}', not OpenAI.",
            provider_name=provider_name,
        )

    if meta.lifecycle_status == "deprecated":
        raise VisionConfigurationError(
            f"Model '{model_id}' is DEPRECATED and prohibited in CALORI.",
            provider_name=provider_name,
        )

    return meta


@dataclass(frozen=True)
class RecognitionCostEstimate:
    """Calculated cost estimate for a single meal recognition request."""

    provider: str
    model_id: str
    pricing_catalog_version: str
    estimated_input_cost_usd: Decimal
    estimated_output_cost_usd: Decimal
    estimated_total_cost_usd: Decimal
    prompt_tokens: int | None
    completion_tokens: int | None
    currency: str = "USD"


def estimate_recognition_cost(
    model_id: str,
    prompt_tokens: int | None = None,
    completion_tokens: int | None = None,
    image_count: int = 1,
) -> RecognitionCostEstimate | None:
    """Calculate the estimated USD cost of an inference call using catalog pricing.

    Does not fabricate missing data if tokens are not reported.
    """
    meta = get_model_metadata(model_id)
    if not meta:
        return None

    one_million = Decimal("1000000.0")

    # Image input baseline
    image_cost = meta.cost_per_standard_image_usd * Decimal(image_count)

    # Text prompt tokens cost
    prompt_cost = Decimal("0.0")
    if prompt_tokens is not None:
        prompt_cost = (Decimal(prompt_tokens) / one_million) * meta.input_cost_per_million_usd

    # Output tokens cost
    output_cost = Decimal("0.0")
    if completion_tokens is not None:
        output_cost = (Decimal(completion_tokens) / one_million) * meta.output_cost_per_million_usd

    total_input = image_cost + prompt_cost
    total_cost = total_input + output_cost

    return RecognitionCostEstimate(
        provider=meta.provider,
        model_id=meta.model_id,
        pricing_catalog_version=PRICING_CATALOG_VERSION,
        estimated_input_cost_usd=total_input.quantize(Decimal("0.000001")),
        estimated_output_cost_usd=output_cost.quantize(Decimal("0.000001")),
        estimated_total_cost_usd=total_cost.quantize(Decimal("0.000001")),
        prompt_tokens=prompt_tokens,
        completion_tokens=completion_tokens,
        currency="USD",
    )
