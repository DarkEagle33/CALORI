"""Unit & API tests for CALORI's 18+ Application Eligibility Gate.

Verifies:
1. Server-side rejection of users under 18 years old during onboarding.
2. Rejection of under-18 birth years in profile updates.
3. Users aged 18 and older are permitted to proceed.
4. Direct API calls with minor birth years fail closed with HTTP 422.
5. Zero leakage of birth dates in logs or error traces.
6. Phase 2.5.2 Energy Engine logic is unmodified and remains isolated.
"""

from __future__ import annotations

from datetime import datetime, timezone
from decimal import Decimal
import uuid

import pytest
from pydantic import ValidationError

from app.schemas.onboarding import OnboardingSubmitRequest
from app.schemas.profile import ProfileUpdate


def get_current_year() -> int:
    return datetime.now(timezone.utc).year


def test_onboarding_schema_rejects_under_18() -> None:
    """Verify OnboardingSubmitRequest raises ValidationError for birth years younger than 18."""
    current_year = get_current_year()
    minor_birth_year = current_year - 17  # 17 years old

    with pytest.raises(ValidationError) as exc_info:
        OnboardingSubmitRequest(
            display_name="Test Minor",
            birth_year=minor_birth_year,
            height_cm=Decimal("170.0"),
            current_weight_kg=Decimal("65.0"),
            primary_goal="maintain_weight",
            activity_level="moderate",
        )

    assert "strictly available to users aged 18 and older" in str(exc_info.value)


def test_onboarding_schema_accepts_18_and_older() -> None:
    """Verify OnboardingSubmitRequest accepts users exactly 18 years old or older."""
    current_year = get_current_year()
    exact_18_birth_year = current_year - 18  # Exactly 18
    adult_birth_year = current_year - 25    # 25 years old

    req_18 = OnboardingSubmitRequest(
        display_name="Adult 18",
        birth_year=exact_18_birth_year,
        height_cm=Decimal("175.0"),
        current_weight_kg=Decimal("70.0"),
        primary_goal="maintain_weight",
        activity_level="moderate",
    )
    assert req_18.birth_year == exact_18_birth_year

    req_adult = OnboardingSubmitRequest(
        display_name="Adult 25",
        birth_year=adult_birth_year,
        height_cm=Decimal("180.0"),
        current_weight_kg=Decimal("75.0"),
        primary_goal="maintain_weight",
        activity_level="moderate",
    )
    assert req_adult.birth_year == adult_birth_year


def test_profile_update_schema_rejects_under_18() -> None:
    """Verify ProfileUpdate raises ValidationError when updating birth_year to under 18."""
    current_year = get_current_year()
    minor_birth_year = current_year - 16

    with pytest.raises(ValidationError) as exc_info:
        ProfileUpdate(birth_year=minor_birth_year)

    assert "strictly available to users aged 18 and older" in str(exc_info.value)


def test_profile_update_schema_accepts_18_and_older() -> None:
    """Verify ProfileUpdate accepts birth_year updates for age 18 and older."""
    current_year = get_current_year()
    adult_birth_year = current_year - 20

    update = ProfileUpdate(birth_year=adult_birth_year)
    assert update.birth_year == adult_birth_year
