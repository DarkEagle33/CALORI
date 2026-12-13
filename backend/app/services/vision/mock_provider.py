"""Deterministic Mock Vision Provider for Development and Testing.

SAFETY CONSTRAINTS:
- No external network requests.
- No paid AI API calls.
- Strictly prohibited in production environments (fails closed).
"""

from __future__ import annotations

import asyncio
from decimal import Decimal
from typing import Any

from app.core import config
from app.core.config import Settings, get_settings
from app.services.vision.interface import (
    DetectedFoodItem,
    VisionConfigurationError,
    VisionInvalidImageError,
    VisionProvider,
    VisionProviderCapabilities,
    VisionProviderUnavailableError,
    VisionRecognitionRequest,
    VisionRecognitionResult,
    VisionRateLimitExceededError,
    VisionTimeoutError,
)

# Standard deterministic test items matching healthy meals
DEFAULT_MOCK_DETECTED_ITEMS: list[DetectedFoodItem] = [
    DetectedFoodItem(
        food_name_en="Grilled Chicken Breast",
        food_name_tr="Izgara Tavuk Göğsü",
        description="Lean grilled chicken breast pieces",
        estimated_portion_quantity=Decimal("160.0"),
        portion_unit="g",
        estimated_grams=Decimal("160.0"),
        preparation_state="grilled",
        confidence_score=Decimal("0.94"),
        uncertainty_notes="Visual portion estimated based on plate ratio; gram weight is approximate.",
    ),
    DetectedFoodItem(
        food_name_en="Cooked White Rice",
        food_name_tr="Pişmiş Beyaz Pirinç",
        description="Steamed white rice side",
        estimated_portion_quantity=Decimal("1.0"),
        portion_unit="cup",
        estimated_grams=Decimal("150.0"),
        preparation_state="steamed",
        confidence_score=Decimal("0.88"),
        uncertainty_notes="Density variation possible.",
    ),
    DetectedFoodItem(
        food_name_en="Mixed Green Salad",
        food_name_tr="Karışık Yeşil Salata",
        description="Fresh lettuce, cucumber, and olive oil dressing",
        estimated_portion_quantity=None,
        portion_unit="unknown",
        estimated_grams=None,
        preparation_state="raw",
        confidence_score=Decimal("0.82"),
        uncertainty_notes="Portion size undetermined due to irregular container depth.",
    ),
]

MOCK_SCENARIO_SINGLE_ITEM: list[DetectedFoodItem] = [
    DetectedFoodItem(
        food_name_en="Red Lentil Soup",
        food_name_tr="Kırmızı Mercimek Çorbası",
        description="Traditional blended red lentil soup",
        estimated_portion_quantity=Decimal("1.0"),
        portion_unit="bowl",
        estimated_grams=Decimal("250.0"),
        preparation_state="boiled",
        confidence_score=Decimal("0.97"),
        uncertainty_notes="Standard restaurant ceramic bowl portion.",
    ),
]

MOCK_SCENARIO_UNKNOWN_PORTION: list[DetectedFoodItem] = [
    DetectedFoodItem(
        food_name_en="Bulgur Pilaf",
        food_name_tr="Bulgur Pilavı",
        description="Cooked coarse bulgur with tomatoes",
        estimated_portion_quantity=None,
        portion_unit="unknown",
        estimated_grams=None,
        preparation_state="cooked",
        confidence_score=Decimal("0.89"),
        uncertainty_notes="Plate container depth undetermined; portion remains unknown.",
    ),
]

MOCK_SCENARIO_AMBIGUOUS_PREP: list[DetectedFoodItem] = [
    DetectedFoodItem(
        food_name_en="Egg Dish",
        food_name_tr="Yumurta Yemeği",
        description="Egg mixture with visual ambiguity between fried and baked",
        estimated_portion_quantity=Decimal("2.0"),
        portion_unit="piece",
        estimated_grams=Decimal("100.0"),
        preparation_state="unknown",
        confidence_score=Decimal("0.70"),
        uncertainty_notes="Thermal preparation state is visually ambiguous (could be fried or baked).",
    ),
]


class MockVisionProvider(VisionProvider):
    """Deterministic development/test-only mock vision provider.

    Configurable with preset results, error simulation, delays, or timeouts.
    Fails closed if created or invoked in an environment where APP_ENV == 'production'.
    """

    def __init__(
        self,
        preset_items: list[DetectedFoodItem] | None = None,
        scenario: str | None = None,
        simulated_delay_seconds: float = 0.0,
        force_empty: bool = False,
        force_timeout: bool = False,
        force_error: bool = False,
        force_invalid_image: bool = False,
        force_malformed_result: bool = False,
        force_rate_limit: bool = False,
        settings: Settings | None = None,
    ) -> None:
        resolved_settings = settings or config.get_settings()
        if resolved_settings.APP_ENV.lower() == "production":
            raise VisionConfigurationError(
                "MockVisionProvider is strictly forbidden in production environments under any circumstances. "
                "Configure a valid production VisionProvider.",
                provider_name="mock_vision",
            )

        # Resolve preset scenario
        items = preset_items
        if scenario == "single_item":
            items = list(MOCK_SCENARIO_SINGLE_ITEM)
        elif scenario == "unknown_portion":
            items = list(MOCK_SCENARIO_UNKNOWN_PORTION)
        elif scenario == "ambiguous_prep":
            items = list(MOCK_SCENARIO_AMBIGUOUS_PREP)
        elif scenario == "multi_item":
            items = list(DEFAULT_MOCK_DETECTED_ITEMS)
        elif scenario == "empty":
            force_empty = True
        elif scenario == "timeout":
            force_timeout = True
        elif scenario == "unavailable":
            force_error = True
        elif scenario == "invalid_image":
            force_invalid_image = True
        elif scenario == "malformed":
            force_malformed_result = True
        elif scenario == "rate_limit":
            force_rate_limit = True

        self._preset_items = (
            items if items is not None else list(DEFAULT_MOCK_DETECTED_ITEMS)
        )
        self.scenario = scenario
        self.simulated_delay_seconds = simulated_delay_seconds
        self.force_empty = force_empty
        self.force_timeout = force_timeout
        self.force_error = force_error
        self.force_invalid_image = force_invalid_image
        self.force_malformed_result = force_malformed_result
        self.force_rate_limit = force_rate_limit
        self._settings = settings

    @property
    def provider_name(self) -> str:
        return "mock_vision"

    @property
    def model_name(self) -> str | None:
        return "mock-plate-detector-v1"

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

    async def recognize_meal(
        self,
        request: VisionRecognitionRequest,
    ) -> VisionRecognitionResult:
        """Execute deterministic mock meal recognition."""
        settings = self._settings or config.get_settings()
        if settings.APP_ENV.lower() == "production":
            raise VisionConfigurationError(
                "MockVisionProvider execution rejected: running in production.",
                provider_name=self.provider_name,
            )

        if self.simulated_delay_seconds > 0:
            await asyncio.sleep(self.simulated_delay_seconds)

        if self.force_timeout:
            raise VisionTimeoutError(
                "Mock vision provider timed out after simulated wait.",
                provider_name=self.provider_name,
            )

        if self.force_rate_limit:
            raise VisionRateLimitExceededError(
                "Mock vision provider upstream rate limit exceeded.",
                provider_name=self.provider_name,
            )

        if self.force_error:
            raise VisionProviderUnavailableError(
                "Mock vision provider simulated external service unavailability.",
                provider_name=self.provider_name,
            )

        if self.force_invalid_image:
            raise VisionInvalidImageError(
                "Mock vision provider rejected image as unparseable.",
                provider_name=self.provider_name,
            )

        if self.force_malformed_result:
            # Returns an empty/malformed result structure to test downstream resilience
            return VisionRecognitionResult(
                provider_name=self.provider_name,
                model_name=self.model_name,
                detected_items=[],
                raw_metadata={"malformed_flag": True, "error": "upstream_schema_mismatch"},
            )

        if self.force_empty:
            return VisionRecognitionResult(
                provider_name=self.provider_name,
                model_name=self.model_name,
                detected_items=[],
                raw_metadata={
                    "mock": True,
                    "item_count": 0,
                    "reason": "no_food_detected",
                },
            )

        metadata: dict[str, Any] = {
            "mock": True,
            "simulated_plate_id": "plate_mock_001",
            "item_count": len(self._preset_items),
            "source_type": "meal_photo",
            "meal_type_hint": request.meal_type_hint,
        }

        return VisionRecognitionResult(
            provider_name=self.provider_name,
            model_name=self.model_name,
            detected_items=list(self._preset_items),
            raw_metadata=metadata,
        )
