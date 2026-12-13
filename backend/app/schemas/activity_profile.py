"""Pydantic v2 schemas for Structured User Activity Profiles."""

from __future__ import annotations

import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.models.domain_values import (
    DEFAULT_LIFESTYLE_ACTIVITY_LEVEL,
    DEFAULT_SPORTS_EXPERIENCE_LEVEL,
    LIFESTYLE_ACTIVITY_LEVELS,
    MAX_OTHER_SPORTS_PER_USER,
    SPORTS_EXPERIENCE_LEVELS,
    SPORT_CODES,
)


class ActivityProfileSportRequest(BaseModel):
    """Schema for an individual sport entry in a user's structured activity profile."""

    model_config = ConfigDict(extra="forbid")

    id: uuid.UUID | None = None
    sport_code: str = Field(..., description=f"One of: {list(SPORT_CODES)}")
    custom_label: str | None = Field(
        None,
        max_length=60,
        description="Required when sport_code == 'other'; must be null otherwise.",
    )
    sessions_per_week: int = Field(..., ge=1, le=14)
    minutes_per_session: int = Field(..., ge=5, le=240)

    @model_validator(mode="after")
    def validate_sport_entry(self) -> ActivityProfileSportRequest:
        if self.sport_code not in SPORT_CODES:
            raise ValueError(
                f"Invalid sport_code '{self.sport_code}'. Must be one of: {list(SPORT_CODES)}."
            )
        if self.sport_code == "other":
            if self.custom_label is None or not self.custom_label.strip():
                raise ValueError(
                    "custom_label is required and must be non-empty when sport_code is 'other'."
                )
            trimmed = self.custom_label.strip()
            if len(trimmed) > 60:
                raise ValueError("custom_label must be at most 60 characters.")
            self.custom_label = trimmed
        else:
            if self.custom_label is not None:
                raise ValueError(
                    "custom_label must be null when sport_code is not 'other'."
                )
        return self


class ActivityProfileSportResponse(BaseModel):
    """Response schema for an individual sport entry."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    sport_code: str
    custom_label: str | None = None
    sessions_per_week: int
    minutes_per_session: int


class ActivityProfileRequest(BaseModel):
    """Schema for submitting or updating a user's structured weekly activity profile."""

    model_config = ConfigDict(extra="forbid")

    lifestyle_activity_level: str = Field(DEFAULT_LIFESTYLE_ACTIVITY_LEVEL)
    sports_experience_level: str = Field(DEFAULT_SPORTS_EXPERIENCE_LEVEL)

    resistance_days_per_week: int = Field(0, ge=0, le=7)
    resistance_minutes_per_session: int | None = Field(None)

    cardio_sessions_per_week: int = Field(0, ge=0, le=14)
    cardio_minutes_per_session: int | None = Field(None)

    walking_days_per_week: int = Field(0, ge=0, le=7)
    walking_minutes_per_walking_day: int | None = Field(None)

    other_sports: list[ActivityProfileSportRequest] = Field(default_factory=list)

    @model_validator(mode="after")
    def validate_activity_profile(self) -> ActivityProfileRequest:
        if self.lifestyle_activity_level not in LIFESTYLE_ACTIVITY_LEVELS:
            raise ValueError(
                f"Invalid lifestyle_activity_level '{self.lifestyle_activity_level}'. "
                f"Must be one of: {list(LIFESTYLE_ACTIVITY_LEVELS)}."
            )
        if self.sports_experience_level not in SPORTS_EXPERIENCE_LEVELS:
            raise ValueError(
                f"Invalid sports_experience_level '{self.sports_experience_level}'. "
                f"Must be one of: {list(SPORTS_EXPERIENCE_LEVELS)}."
            )

        # A8 & D5: Resistance training (0 days -> None; >0 days -> 15..240 min)
        if self.resistance_days_per_week == 0:
            if self.resistance_minutes_per_session is not None:
                raise ValueError(
                    "resistance_minutes_per_session must be null when resistance_days_per_week is 0."
                )
        else:
            if (
                self.resistance_minutes_per_session is None
                or not (15 <= self.resistance_minutes_per_session <= 240)
            ):
                raise ValueError(
                    "resistance_minutes_per_session must be between 15 and 240 when resistance_days_per_week > 0."
                )

        # A8 & D5: Cardio (0 sessions -> None; >0 sessions -> 5..240 min)
        if self.cardio_sessions_per_week == 0:
            if self.cardio_minutes_per_session is not None:
                raise ValueError(
                    "cardio_minutes_per_session must be null when cardio_sessions_per_week is 0."
                )
        else:
            if (
                self.cardio_minutes_per_session is None
                or not (5 <= self.cardio_minutes_per_session <= 240)
            ):
                raise ValueError(
                    "cardio_minutes_per_session must be between 5 and 240 when cardio_sessions_per_week > 0."
                )

        # A8 & D5: Walking (0 days -> None; >0 days -> 5..240 min per walking day)
        if self.walking_days_per_week == 0:
            if self.walking_minutes_per_walking_day is not None:
                raise ValueError(
                    "walking_minutes_per_walking_day must be null when walking_days_per_week is 0."
                )
        else:
            if (
                self.walking_minutes_per_walking_day is None
                or not (5 <= self.walking_minutes_per_walking_day <= 240)
            ):
                raise ValueError(
                    "walking_minutes_per_walking_day must be between 5 and 240 when walking_days_per_week > 0."
                )

        # A7: Max 10 other_sports rows
        if len(self.other_sports) > MAX_OTHER_SPORTS_PER_USER:
            raise ValueError(
                f"Maximum of {MAX_OTHER_SPORTS_PER_USER} other_sports items allowed per user."
            )

        # Uniqueness of catalog sport_code and case-insensitive custom_label (A9)
        seen_catalog_codes: set[str] = set()
        seen_other_labels: set[str] = set()
        seen_ids: set[uuid.UUID] = set()

        for item in self.other_sports:
            if item.id is not None:
                if item.id in seen_ids:
                    raise ValueError(f"Duplicate other_sports item id '{item.id}'.")
                seen_ids.add(item.id)

            if item.sport_code == "other":
                label_key = (item.custom_label or "").strip().lower()
                if label_key in seen_other_labels:
                    raise ValueError(
                        f"Duplicate custom sport label '{item.custom_label}' (case-insensitive)."
                    )
                seen_other_labels.add(label_key)
            else:
                if item.sport_code in seen_catalog_codes:
                    raise ValueError(
                        f"Duplicate sport_code '{item.sport_code}' in other_sports."
                    )
                seen_catalog_codes.add(item.sport_code)

        return self


class ActivityProfileResponse(BaseModel):
    """Response schema for a user's structured weekly activity profile."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    lifestyle_activity_level: str
    sports_experience_level: str
    resistance_days_per_week: int
    resistance_minutes_per_session: int | None
    cardio_sessions_per_week: int
    cardio_minutes_per_session: int | None
    walking_days_per_week: int
    walking_minutes_per_walking_day: int | None
    other_sports: list[ActivityProfileSportResponse] = Field(default_factory=list)
    created_at: datetime
    updated_at: datetime
