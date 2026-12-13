"""Provider-independent Kibo AI Companion contracts and domain exceptions."""

from __future__ import annotations

import uuid
from dataclasses import dataclass, field
from typing import Any, Protocol, runtime_checkable


class KiboError(Exception):
    """Base error for Kibo AI Companion subsystem."""

    def __init__(self, message: str, *, provider_name: str = "kibo") -> None:
        super().__init__(message)
        self.message = message
        self.provider_name = provider_name


class KiboConfigurationError(KiboError):
    """Raised when Kibo provider is disabled, misconfigured, or barred in production."""


class KiboTimeoutError(KiboError):
    """Raised when Kibo provider exceeds its request timeout."""


class KiboRateLimitError(KiboError):
    """Raised when Kibo provider or user quota rate limit is exceeded."""


class KiboProviderUnavailableError(KiboError):
    """Raised when Kibo upstream provider is unavailable."""


class KiboSafetyViolationError(KiboError):
    """Raised when user input or model output violates Kibo safety boundaries."""


@dataclass(frozen=True)
class KiboContextSnapshot:
    """Authorized, minimal, PII-free user context assembled strictly from confirmed DB records.

    Missing records remain `None` and are never fabricated as zero or rest.
    """

    language_code: str = "en"
    primary_goal: str | None = None
    confirmed_calorie_target_kcal: int | None = None
    confirmed_protein_target_g: int | None = None
    today_confirmed_meals_count: int | None = None
    today_confirmed_calories_kcal: float | None = None
    today_confirmed_protein_g: float | None = None
    today_confirmed_carbs_g: float | None = None
    today_confirmed_fat_g: float | None = None
    today_water_ml: int | None = None
    today_activity_logs_count: int | None = None
    today_activity_minutes: int | None = None
    today_walking_minutes: int | None = None
    today_completed_workouts: int | None = None
    recent_completed_workouts_7d: int | None = None
    recent_activity_logs_7d: int | None = None
    latest_weight_kg: float | None = None
    previous_weight_kg: float | None = None
    weight_measurements_count: int | None = None


@dataclass(frozen=True)
class KiboChatRequest:
    """Structured chat request sent to a KiboProvider implementation."""

    user_id: uuid.UUID
    conversation_id: uuid.UUID
    user_message: str
    context: KiboContextSnapshot
    history: tuple[dict[str, str], ...] = ()
    context_type: str = "kibo_companion"


@dataclass(frozen=True)
class KiboChatResult:
    """Structured response returned by a KiboProvider implementation."""

    content: str
    provider_name: str
    model_name: str
    is_mock: bool = False
    token_count: int | None = None
    latency_ms: int | None = None
    metadata: dict[str, Any] = field(default_factory=dict)


@runtime_checkable
class KiboProvider(Protocol):
    """Provider-independent interface for Kibo AI Companion backends."""

    @property
    def provider_name(self) -> str: ...

    @property
    def model_name(self) -> str: ...

    async def generate_reply(self, request: KiboChatRequest) -> KiboChatResult: ...
