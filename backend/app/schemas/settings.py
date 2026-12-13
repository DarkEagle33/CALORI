"""Pydantic v2 schemas for User Settings."""

from __future__ import annotations

import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class UserSettingsResponse(BaseModel):
    """Response schema for user application, companion, and provider settings."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    theme_palette: str
    theme_mode: str
    language_code: str

    kibo_visible: bool
    kibo_contextual_tips_enabled: bool
    kibo_celebrations_enabled: bool
    kibo_prompt_style: str

    workout_rest_timer_sound_enabled: bool
    workout_default_rest_seconds: int
    hydration_reminders_enabled: bool
    meal_logging_reminders_enabled: bool

    ai_provider_mode: str
    ai_byok_key_configured: bool
    ai_vision_consent_granted: bool = False
    ai_vision_consent_at: datetime | None = None
    ai_vision_consent_version: str | None = None

    created_at: datetime
    updated_at: datetime


class UserSettingsUpdate(BaseModel):
    """Schema for updating user preferences. Never accepts or persists raw API keys."""

    model_config = ConfigDict(extra="forbid")

    theme_palette: str | None = None
    theme_mode: str | None = None
    language_code: str | None = Field(None, min_length=2, max_length=5)

    kibo_visible: bool | None = None
    kibo_contextual_tips_enabled: bool | None = None
    kibo_celebrations_enabled: bool | None = None
    kibo_prompt_style: str | None = None

    workout_rest_timer_sound_enabled: bool | None = None
    workout_default_rest_seconds: int | None = Field(None, ge=0, le=900)
    hydration_reminders_enabled: bool | None = None
    meal_logging_reminders_enabled: bool | None = None

    ai_provider_mode: str | None = None
    ai_vision_consent_granted: bool | None = None
    ai_vision_consent_version: str | None = Field(None, min_length=1, max_length=32)
