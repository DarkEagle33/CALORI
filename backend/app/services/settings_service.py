"""Service layer for User Settings (Theme, Language, Kibo Companion, Reminders, AI Provider)."""

from __future__ import annotations

import uuid

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.base import utc_now
from app.models.domain_values import (
    AI_PROVIDERS,
    KIBO_PERSONALITIES,
    LANGUAGE_CODES,
    THEME_MODES,
    THEME_PALETTES,
)
from app.models.settings import UserSettings
from app.models.user_profile import UserProfile
from app.schemas.settings import UserSettingsUpdate
from app.services.profile_service import get_or_create_profile


CURRENT_AI_VISION_CONSENT_VERSION = "kvkk-vision-v1.0"
WITHDRAWN_AI_VISION_CONSENT_MARKER = "withdrawn"


async def get_or_create_settings(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> UserSettings:
    """Retrieve existing UserSettings or create default settings for the authenticated user."""
    await get_or_create_profile(session, user_id)
    stmt = select(UserSettings).where(UserSettings.user_id == user_id)
    settings = await session.scalar(stmt)
    if settings is None:
        settings = UserSettings(user_id=user_id)
        session.add(settings)
        await session.flush()
    return settings


async def get_settings(
    session: AsyncSession,
    user_id: uuid.UUID,
) -> UserSettings | None:
    """Retrieve existing UserSettings for the authenticated user."""
    stmt = select(UserSettings).where(UserSettings.user_id == user_id)
    return await session.scalar(stmt)


async def update_settings(
    session: AsyncSession,
    user_id: uuid.UUID,
    data: UserSettingsUpdate,
) -> UserSettings:
    """Update user settings. Never stores or accepts plaintext secrets."""
    settings = await get_or_create_settings(session, user_id)

    updates = data.model_dump(exclude_unset=True)

    if "theme_palette" in updates:
        val = updates["theme_palette"]
        if val not in THEME_PALETTES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid theme_palette '{val}'. Must be one of: {list(THEME_PALETTES)}.",
            )
        settings.theme_palette = val

    if "theme_mode" in updates:
        val = updates["theme_mode"]
        if val not in THEME_MODES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid theme_mode '{val}'. Must be one of: {list(THEME_MODES)}.",
            )
        settings.theme_mode = val

    if "language_code" in updates:
        val = updates["language_code"]
        if val not in LANGUAGE_CODES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid language_code '{val}'. Must be one of: {list(LANGUAGE_CODES)}.",
            )
        settings.language_code = val

    if "kibo_visible" in updates:
        settings.kibo_visible = bool(updates["kibo_visible"])

    if "kibo_contextual_tips_enabled" in updates:
        settings.kibo_contextual_tips_enabled = bool(updates["kibo_contextual_tips_enabled"])

    if "kibo_celebrations_enabled" in updates:
        settings.kibo_celebrations_enabled = bool(updates["kibo_celebrations_enabled"])

    if "kibo_prompt_style" in updates:
        val = updates["kibo_prompt_style"]
        if val not in KIBO_PERSONALITIES:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid kibo_prompt_style '{val}'. Must be one of: {list(KIBO_PERSONALITIES)}.",
            )
        settings.kibo_prompt_style = val

    if "workout_rest_timer_sound_enabled" in updates:
        settings.workout_rest_timer_sound_enabled = bool(updates["workout_rest_timer_sound_enabled"])

    if "workout_default_rest_seconds" in updates:
        settings.workout_default_rest_seconds = updates["workout_default_rest_seconds"]

    if "hydration_reminders_enabled" in updates:
        settings.hydration_reminders_enabled = bool(updates["hydration_reminders_enabled"])

    if "meal_logging_reminders_enabled" in updates:
        settings.meal_logging_reminders_enabled = bool(updates["meal_logging_reminders_enabled"])

    if "ai_provider_mode" in updates:
        val = updates["ai_provider_mode"]
        if val not in AI_PROVIDERS:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Invalid ai_provider_mode '{val}'. Must be one of: {list(AI_PROVIDERS)}.",
            )
        settings.ai_provider_mode = val

    if "ai_vision_consent_granted" in updates:
        granted = bool(updates["ai_vision_consent_granted"])
        requested_version = updates.get("ai_vision_consent_version")
        if granted:
            if not settings.ai_vision_consent_granted or settings.ai_vision_consent_at is None:
                settings.ai_vision_consent_at = utc_now()
            settings.ai_vision_consent_version = (
                requested_version.strip()
                if isinstance(requested_version, str) and requested_version.strip()
                else CURRENT_AI_VISION_CONSENT_VERSION
            )
        else:
            settings.ai_vision_consent_at = None
            settings.ai_vision_consent_version = WITHDRAWN_AI_VISION_CONSENT_MARKER
        settings.ai_vision_consent_granted = granted

    await session.flush()
    return settings
