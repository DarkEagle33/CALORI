"""FastAPI router for Onboarding status and multi-step submission."""

from __future__ import annotations

import uuid

from fastapi import APIRouter, HTTPException, status

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.schemas.onboarding import (
    OnboardingStatusResponse,
    OnboardingSubmitRequest,
)
from app.schemas.profile import ProfileResponse
from app.services import get_onboarding_status, submit_onboarding

router = APIRouter(prefix="/onboarding", tags=["onboarding"])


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


@router.get("", response_model=OnboardingStatusResponse)
async def get_user_onboarding_status(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> OnboardingStatusResponse:
    """Check whether the authenticated user has completed onboarding and which steps exist.

    Pure read-only operation; avoids unnecessary transaction commits.
    """
    user_id = _parse_user_uuid(current_user)
    return await get_onboarding_status(session, user_id)


@router.put("", response_model=ProfileResponse)
async def submit_user_onboarding(
    payload: OnboardingSubmitRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> ProfileResponse:
    """Submit complete onboarding data, validate all steps, persist atomically, and complete onboarding."""
    user_id = _parse_user_uuid(current_user)
    profile_resp = await submit_onboarding(session, user_id, current_user.email, payload)
    await session.commit()
    return profile_resp
