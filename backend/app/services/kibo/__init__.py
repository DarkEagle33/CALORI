"""Kibo AI Companion service package."""

from app.services.kibo.context_builder import build_kibo_user_context
from app.services.kibo.interface import (
    KiboChatRequest,
    KiboChatResult,
    KiboConfigurationError,
    KiboContextSnapshot,
    KiboError,
    KiboProvider,
    KiboProviderUnavailableError,
    KiboRateLimitError,
    KiboSafetyViolationError,
    KiboTimeoutError,
)
from app.services.kibo.kibo_service import (
    create_kibo_conversation,
    delete_kibo_conversation,
    get_kibo_conversation,
    list_kibo_conversations,
    send_kibo_message,
)
from app.services.kibo.gemini_provider import GeminiKiboProvider
from app.services.kibo.mock_provider import DeterministicMockKiboProvider, get_kibo_provider
from app.services.kibo.safety import validate_assistant_output, validate_user_message

__all__ = [
    "DeterministicMockKiboProvider",
    "GeminiKiboProvider",
    "KiboChatRequest",
    "KiboChatResult",
    "KiboConfigurationError",
    "KiboContextSnapshot",
    "KiboError",
    "KiboProvider",
    "KiboProviderUnavailableError",
    "KiboRateLimitError",
    "KiboSafetyViolationError",
    "KiboTimeoutError",
    "build_kibo_user_context",
    "create_kibo_conversation",
    "delete_kibo_conversation",
    "get_kibo_conversation",
    "get_kibo_provider",
    "list_kibo_conversations",
    "send_kibo_message",
    "validate_assistant_output",
    "validate_user_message",
]
