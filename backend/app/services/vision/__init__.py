"""Vision package export."""

from app.services.vision.gemini_provider import GeminiVisionProvider
from app.services.vision.image_validator import (
    CorruptedImageError,
    DecompressionBombError,
    ImageDimensionError,
    ImageSizeExceededError,
    ImageValidationError,
    ImageValidationResult,
    InvalidImageSignatureError,
    validate_image_bytes,
)
from app.services.vision.interface import (
    DetectedFoodItem,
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
from app.services.vision.mock_provider import DEFAULT_MOCK_DETECTED_ITEMS, MockVisionProvider
from app.services.vision.model_registry import (
    PRICING_CATALOG_VERSION,
    VERIFIED_VISION_MODELS,
    RecognitionCostEstimate,
    VisionModelMetadata,
    estimate_recognition_cost,
    get_model_metadata,
    validate_model_selection,
)
from app.services.vision.openai_provider import OpenAIVisionProvider
from app.services.vision.prompt_templates import (
    GEMINI_RESPONSE_SCHEMA,
    OPENAI_RESPONSE_SCHEMA,
    VISION_FOOD_DETECTION_PROMPT,
    VISION_SYSTEM_INSTRUCTION,
    parse_detected_items,
)
from app.services.vision.provider_factory import get_vision_provider
from app.services.vision.rate_limiter import (
    PerUserSlidingWindowRateLimiter,
    get_vision_rate_limiter,
)
from app.services.vision.security import (
    redact_secret,
    sanitize_error_message,
    sanitize_headers,
)

__all__ = [
    "CorruptedImageError",
    "DecompressionBombError",
    "DEFAULT_MOCK_DETECTED_ITEMS",
    "DetectedFoodItem",
    "GEMINI_RESPONSE_SCHEMA",
    "GeminiVisionProvider",
    "ImageDimensionError",
    "ImageSizeExceededError",
    "ImageValidationError",
    "ImageValidationResult",
    "InvalidImageSignatureError",
    "MockVisionProvider",
    "OPENAI_RESPONSE_SCHEMA",
    "OpenAIVisionProvider",
    "PRICING_CATALOG_VERSION",
    "PerUserSlidingWindowRateLimiter",
    "RecognitionCostEstimate",
    "VERIFIED_VISION_MODELS",
    "VISION_FOOD_DETECTION_PROMPT",
    "VISION_SYSTEM_INSTRUCTION",
    "VisionConfigurationError",
    "VisionError",
    "VisionInvalidImageError",
    "VisionModelMetadata",
    "VisionProvider",
    "VisionProviderCapabilities",
    "VisionProviderUnavailableError",
    "VisionRateLimitExceededError",
    "VisionRecognitionRequest",
    "VisionRecognitionResult",
    "VisionTimeoutError",
    "estimate_recognition_cost",
    "get_model_metadata",
    "get_vision_provider",
    "get_vision_rate_limiter",
    "parse_detected_items",
    "redact_secret",
    "sanitize_error_message",
    "sanitize_headers",
    "validate_image_bytes",
    "validate_model_selection",
]
