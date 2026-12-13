"""Pydantic v2 schemas for User Profiles."""

from __future__ import annotations

import uuid
from datetime import date, datetime, timezone
from typing import Self

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.schemas.activity_profile import ActivityProfileResponse
from app.schemas.body_measurement import BodyMeasurementResponse
from app.schemas.fitness_goal import FitnessGoalResponse


def validate_exact_adult_dob(dob: date, *, reference_date: date | None = None) -> date:
    """Validate exact 18+ eligibility using server UTC date (or explicit reference date in tests)."""
    today = reference_date or datetime.now(timezone.utc).date()
    age = today.year - dob.year - ((today.month, today.day) < (dob.month, dob.day))
    if dob > today:
        raise ValueError("Date of birth cannot be in the future.")
    if age < 18:
        raise ValueError("CALORI is strictly available to users aged 18 and older.")
    if age > 100 or dob.year < 1920:
        raise ValueError("Invalid date of birth.")
    return dob


class ProfileResponse(BaseModel):
    """Response schema for a user profile, including latest measurement and active goal."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    email: str | None
    display_name: str | None
    birth_year: int | None
    date_of_birth: date | None = None
    biological_sex: str | None
    preferred_language: str
    preferred_theme_palette: str
    preferred_theme_mode: str
    initial_measurement_id: uuid.UUID | None = None
    onboarding_completed_at: datetime | None
    created_at: datetime
    updated_at: datetime

    latest_measurement: BodyMeasurementResponse | None = None
    fitness_goal: FitnessGoalResponse | None = None
    activity_profile: ActivityProfileResponse | None = None


class ProfileUpdate(BaseModel):
    """Schema for updating basic user profile information."""

    model_config = ConfigDict(extra="forbid")

    display_name: str | None = Field(None, min_length=2, max_length=80)
    birth_year: int | None = Field(None, description="Year of birth (18+ only)")
    date_of_birth: date | None = Field(None, description="Exact date of birth (YYYY-MM-DD, 18+ only)")
    biological_sex: str | None = None
    preferred_language: str | None = Field(None, min_length=2, max_length=5)
    preferred_theme_palette: str | None = None
    preferred_theme_mode: str | None = None

    @field_validator("birth_year")
    @classmethod
    def validate_minimum_adult_age(cls, v: int | None) -> int | None:
        if v is None:
            return None
        current_year = datetime.now(timezone.utc).year
        age = current_year - v
        if age < 18:
            raise ValueError("CALORI is strictly available to users aged 18 and older.")
        if age > 100 or v < 1920:
            raise ValueError("Invalid birth year.")
        return v

    @field_validator("date_of_birth")
    @classmethod
    def validate_minimum_adult_dob(cls, v: date | None) -> date | None:
        if v is None:
            return None
        return validate_exact_adult_dob(v)

    @model_validator(mode="after")
    def sync_birth_year_and_dob(self) -> Self:
        if self.date_of_birth is not None and self.birth_year is not None:
            if self.date_of_birth.year != self.birth_year:
                raise ValueError("birth_year must match the year of date_of_birth.")
        return self


class AccountDeleteRequest(BaseModel):
    """Explicit confirmation payload for permanent account and data deletion (KVKK/Store compliance)."""

    model_config = ConfigDict(extra="forbid")

    confirm_deletion: bool = Field(
        ...,
        description="Must be explicitly true to permanently delete the user's profile and all owned data.",
    )


class AccountDeleteResponse(BaseModel):
    """Response returned after user profile deletion, distinguishing app data vs Auth identity."""

    deleted: bool
    app_data_deleted: bool = True
    auth_identity_deleted: bool = False
    auth_deletion_status: str = "skipped_not_configured"
    storage_cleanup_status: str = "not_applicable_zero_image_persistence"
    user_id: uuid.UUID
    deleted_at: datetime
