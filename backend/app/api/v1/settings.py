"""FastAPI router for User Settings."""

from __future__ import annotations

import uuid

from fastapi import APIRouter, HTTPException, status

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.schemas.settings import UserSettingsResponse, UserSettingsUpdate
from app.services import (
    get_or_create_settings,
    get_settings,
    update_settings,
)

router = APIRouter(prefix="/settings", tags=["settings"])


def _parse_user_uuid(current_user: CurrentUserDep) -> uuid.UUID:
    """Parse authenticated subject claim into a canonical UUID."""
    try:
        return uuid.UUID(current_user.user_id)
    except (ValueError, TypeError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user token contains an invalid subject UUID.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc


@router.get("", response_model=UserSettingsResponse)
async def get_user_settings(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> UserSettingsResponse:
    """Retrieve application theme, language, Kibo companion, and AI mode preferences.

    Performs lazy record initialization only if no settings exist yet.
    Avoids unnecessary database writes and commits on repeated reads.
    """
    user_id = _parse_user_uuid(current_user)
    settings = await get_settings(session, user_id)
    if settings is None:
        settings = await get_or_create_settings(session, user_id)
        await session.commit()
    return UserSettingsResponse.model_validate(settings)


@router.patch("", response_model=UserSettingsResponse)
async def update_user_settings(
    payload: UserSettingsUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> UserSettingsResponse:
    """Update user preferences. Does not accept or persist raw AI secrets."""
    user_id = _parse_user_uuid(current_user)
    settings = await update_settings(session, user_id, payload)
    await session.commit()
    return UserSettingsResponse.model_validate(settings)
