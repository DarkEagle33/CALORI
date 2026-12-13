"""Pydantic v2 schemas for Onboarding status and multi-step submission."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Self

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from app.schemas.activity_profile import (
    ActivityProfileRequest,
    ActivityProfileResponse,
)
from app.schemas.profile import validate_exact_adult_dob


class OnboardingStatusResponse(BaseModel):
    """Response schema summarizing a user's onboarding completion status."""

    is_completed: bool
    completed_at: datetime | None
    has_profile: bool
    has_measurements: bool
    has_fitness_goals: bool
    has_activity_profile: bool = False
    initial_measurement_id: uuid.UUID | None = None
    weight_loss_strategy: str | None = None
    activity_profile: ActivityProfileResponse | None = None


class OnboardingSubmitRequest(BaseModel):
    """Schema for submitting full or updated onboarding data in a single transactional operation."""

    model_config = ConfigDict(extra="forbid")

    # Step 1: Personal info
    display_name: str = Field(..., min_length=2, max_length=60)
    birth_year: int = Field(..., description="Year of birth (user must be 18+ years old)")
    date_of_birth: date | None = Field(None, description="Exact date of birth (YYYY-MM-DD, 18+ only)")
    height_cm: Decimal = Field(..., ge=Decimal("100.0"), le=Decimal("250.0"))
    biological_sex: str | None = Field(None, description="'female' or 'male' if required for weight-based estimation")
    energy_estimation_method: str = Field("weight_based", description="'weight_based' or 'lean_mass_based'")

    @field_validator("birth_year")
    @classmethod
    def validate_minimum_adult_age(cls, v: int) -> int:
        from datetime import datetime, timezone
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
    def validate_dob_matches_birth_year(self) -> Self:
        if self.date_of_birth is not None and self.date_of_birth.year != self.birth_year:
            raise ValueError("birth_year must match the year of date_of_birth.")
        return self

    # Step 2: Body measurements
    current_weight_kg: Decimal = Field(..., ge=Decimal("25.0"), le=Decimal("350.0"))
    waist_cm: Decimal | None = Field(None, ge=Decimal("35.0"), le=Decimal("250.0"))
    hip_cm: Decimal | None = Field(None, ge=Decimal("40.0"), le=Decimal("250.0"))
    neck_cm: Decimal | None = Field(None, ge=Decimal("20.0"), le=Decimal("70.0"))
    body_fat_percentage: Decimal | None = Field(None, ge=Decimal("2.0"), le=Decimal("70.0"))

    # Step 3 & 5: Goals & pace
    primary_goal: str = Field(..., description="E.g. 'lose_weight', 'maintain_weight', 'gain_weight', 'build_muscle', 'improve_general_fitness'")
    preferred_pace: str = Field("steady", description="'gradual', 'steady', or 'focused'")
    weight_loss_strategy: str = Field(
        "standard",
        description="'standard' or 'muscle_preservation' (normalized to 'standard' unless primary_goal == 'lose_weight')",
    )
    target_weight_kg: Decimal | None = Field(None, ge=Decimal("25.0"), le=Decimal("350.0"))
    target_date: date | None = None

    # Step 4: Baseline activity level (legacy/optional) + structured activity profile
    activity_level: str | None = Field(
        None,
        description="Legacy baseline activity level. Optional if activity_profile is provided.",
    )
    activity_profile: ActivityProfileRequest | None = Field(
        None,
        description="Structured weekly activity profile. Mandatory if activity_level is omitted.",
    )

    @model_validator(mode="after")
    def validate_activity_data(self) -> Self:
        if self.activity_level is None and self.activity_profile is None:
            raise ValueError(
                "Either 'activity_profile' or 'activity_level' must be provided."
            )
        return self

    # Acknowledgement & Preferences
    confirmed_personalization_notice: bool = Field(True)
    preferred_language: str = Field("en", min_length=2, max_length=5)
    preferred_theme_palette: str = Field("amber_warm")
    preferred_theme_mode: str = Field("light")
