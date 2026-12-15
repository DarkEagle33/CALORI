"""Provider-independent Vision recognition interfaces, request/result types, and error definitions.

CALORI Vision Architecture:
- Provider-agnostic Protocol for image food recognition.
- Multi-item analysis representation with preparation state and portion uncertainty.
- Strict nutrition safety: does not fabricate missing calories, macros, or exact weights.
"""

from __future__ import annotations

import uuid
from dataclasses import dataclass, field
from datetime import datetime
from decimal import Decimal
from typing import Any, Protocol, runtime_checkable


# ==============================================================================
# Domain Error Types
# ==============================================================================


class VisionError(Exception):
    """Base exception for all vision provider errors."""

    def __init__(self, message: str, provider_name: str = "unknown") -> None:
        super().__init__(message)
        self.message = message
        self.provider_name = provider_name


class VisionInvalidImageError(VisionError):
    """Raised when an image is malformed, unsupported, or rejected by the vision engine."""


class VisionTimeoutError(VisionError):
    """Raised when the vision provider times out processing an image."""


class VisionProviderUnavailableError(VisionError):
    """Raised when the vision provider service is offline or unreachable."""


class VisionConfigurationError(VisionError):
    """Raised when a vision provider is misconfigured or a mock is invoked in production."""


class VisionRateLimitExceededError(VisionError):
    """Raised when the vision provider's upstream rate limit has been exceeded."""


# ==============================================================================
# Domain Request / Result Types
# ==============================================================================


VALID_PREPARATION_STATES: tuple[str, ...] = (
    "raw",
    "cooked",
    "grilled",
    "fried",
    "steamed",
    "baked",
    "boiled",
    "roasted",
    "unknown",
)

VALID_PORTION_UNITS: tuple[str, ...] = (
    "g",
    "piece",
    "slice",
    "cup",
    "bowl",
    "serving",
    "tbsp",
    "tsp",
    "oz",
    "unknown",
)


@dataclass(frozen=True)
class DetectedFoodItem:
    """A single candidate food item detected in an image.

    Domain Principles:
    - Confidence is an assessment of visual identification, not proof of truth.
    - An image model cannot determine exact gram weights from appearance alone;
      estimated_grams is optional and approximate.
    - Unknown portions must explicitly remain unknown (portion_unit='unknown', quantity=None).
    - Authoritative calories and macros are NEVER fabricated by the vision model.
    """

    food_name_en: str
    food_name_tr: str
    description: str | None = None
    estimated_portion_quantity: Decimal | None = None
    portion_unit: str = "unknown"
    estimated_grams: Decimal | None = None
    preparation_state: str = "unknown"
    confidence_score: Decimal | None = None
    uncertainty_notes: str | None = None
    candidate_food_catalog_item_id: uuid.UUID | None = None
    estimated_calories_per_100g: Decimal | None = None
    estimated_protein_per_100g: Decimal | None = None
    estimated_carbs_per_100g: Decimal | None = None
    estimated_fat_per_100g: Decimal | None = None

    def __post_init__(self) -> None:
        if not self.food_name_en or not self.food_name_tr:
            raise ValueError("food_name_en and food_name_tr are required and cannot be empty.")
        if self.preparation_state not in VALID_PREPARATION_STATES:
            object.__setattr__(self, "preparation_state", "unknown")
        if self.portion_unit not in VALID_PORTION_UNITS:
            object.__setattr__(self, "portion_unit", "unknown")
        if self.confidence_score is not None:
            if not (Decimal("0.0") <= self.confidence_score <= Decimal("1.0")):
                raise ValueError(f"confidence_score must be between 0.0 and 1.0, got {self.confidence_score}")


@dataclass(frozen=True)
class VisionRecognitionRequest:
    """Input payload passed to a VisionProvider implementation.

    Carries image bytes in-memory without persistent disk retention or public URLs.
    """

    image_bytes: bytes
    mime_type: str
    user_id: uuid.UUID
    client_timestamp: datetime | None = None
    meal_type_hint: str | None = None

    def __post_init__(self) -> None:
        if not self.image_bytes:
            raise ValueError("image_bytes cannot be empty.")


@dataclass(frozen=True)
class VisionRecognitionResult:
    """Output returned by a VisionProvider implementation."""

    provider_name: str
    model_name: str | None
    detected_items: list[DetectedFoodItem] = field(default_factory=list)
    raw_metadata: dict[str, Any] = field(default_factory=dict)

    @property
    def item_count(self) -> int:
        return len(self.detected_items)


@dataclass(frozen=True)
class VisionProviderCapabilities:
    """Capabilities and limits declared by a VisionProvider."""

    provider_name: str
    supports_multi_item: bool = True
    supports_portion_estimation: bool = True
    supports_preparation_state: bool = True
    max_image_bytes: int = 5 * 1024 * 1024
    supported_mime_types: tuple[str, ...] = ("image/jpeg", "image/png", "image/webp")


# ==============================================================================
# Vision Provider Protocol
# ==============================================================================


@runtime_checkable
class VisionProvider(Protocol):
    """Protocol for provider-independent food recognition engines."""

    @property
    def provider_name(self) -> str:
        """Name identifying the provider (e.g. 'mock_vision', 'google_vertex')."""
        ...

    @property
    def model_name(self) -> str | None:
        """Underlying model or version string."""
        ...

    @property
    def capabilities(self) -> VisionProviderCapabilities:
        """Provider capabilities and operational limits."""
        ...

    async def recognize_meal(
        self,
        request: VisionRecognitionRequest,
    ) -> VisionRecognitionResult:
        """Analyze a sanitized meal image and return candidate food items."""
        ...
