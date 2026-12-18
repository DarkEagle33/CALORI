"""Pydantic v2 schemas for Daily Activity Logging."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.models.domain_values import (
    ACTIVITY_CATEGORIES,
    ACTIVITY_SOURCES,
    DEFAULT_ACTIVITY_SOURCE,
    DEFAULT_DEDUP_STATUS,
    SPORT_CODES,
)


class DailyActivityCreate(BaseModel):
    """Schema for creating a new daily activity log entry."""

    model_config = ConfigDict(extra="forbid")

    log_date: date = Field(..., description="Date of the physical activity (YYYY-MM-DD)")
    activity_category: str = Field(
        ...,
        description=f"One of: {list(ACTIVITY_CATEGORIES)}",
    )
    sport_code: str | None = Field(
        None,
        description=f"Optional sport code from canonical list: {list(SPORT_CODES)}",
    )
    activity_label: str = Field(
        ...,
        min_length=1,
        max_length=128,
        description="User-facing descriptive label for the activity.",
    )
    duration_minutes: int = Field(
        ...,
        gt=0,
        le=1440,
        description="Duration in minutes (must be > 0 and <= 1440).",
    )
    started_at: datetime | None = Field(None, description="Optional activity start timestamp.")
    ended_at: datetime | None = Field(None, description="Optional activity end timestamp.")
    gross_energy_kcal: Decimal | None = Field(
        None,
        ge=0,
        description="Optional gross energy expenditure in kcal.",
    )
    source: str = Field(
        DEFAULT_ACTIVITY_SOURCE,
        description=f"Activity source. One of: {list(ACTIVITY_SOURCES)}",
    )
    workout_session_id: uuid.UUID | None = Field(
        None,
        description="Optional link to a CALORI workout session if source is calori_workout.",
    )

    @model_validator(mode="after")
    def validate_activity(self) -> DailyActivityCreate:
        if self.activity_category not in ACTIVITY_CATEGORIES:
            raise ValueError(
                f"Invalid activity_category '{self.activity_category}'. "
                f"Must be one of: {list(ACTIVITY_CATEGORIES)}."
            )

        if self.sport_code is not None and self.sport_code not in SPORT_CODES:
            raise ValueError(
                f"Invalid sport_code '{self.sport_code}'. "
                f"Must be one of: {list(SPORT_CODES)}."
            )

        if not self.activity_label.strip():
            raise ValueError("activity_label must not be blank.")
        self.activity_label = self.activity_label.strip()

        if self.source not in ACTIVITY_SOURCES:
            raise ValueError(
                f"Invalid source '{self.source}'. Must be one of: {list(ACTIVITY_SOURCES)}."
            )

        if self.source == "calori_workout" and self.workout_session_id is None:
            raise ValueError("workout_session_id is required when source is 'calori_workout'.")
        if self.source != "calori_workout" and self.workout_session_id is not None:
            raise ValueError("workout_session_id must be null when source is not 'calori_workout'.")

        if (self.started_at is None) != (self.ended_at is None):
            raise ValueError("started_at and ended_at must both be set or both be null.")

        if self.started_at is not None and self.ended_at is not None:
            if self.ended_at <= self.started_at:
                raise ValueError("ended_at must be strictly greater than started_at.")

        return self


class DailyActivityUpdate(BaseModel):
    """Schema for updating an existing daily activity log entry."""

    model_config = ConfigDict(extra="forbid")

    log_date: date | None = None
    activity_category: str | None = None
    sport_code: str | None = None
    activity_label: str | None = Field(None, min_length=1, max_length=128)
    duration_minutes: int | None = Field(None, gt=0, le=1440)
    started_at: datetime | None = None
    ended_at: datetime | None = None
    gross_energy_kcal: Decimal | None = Field(None, ge=0)

    @model_validator(mode="after")
    def validate_update(self) -> DailyActivityUpdate:
        if self.activity_category is not None and self.activity_category not in ACTIVITY_CATEGORIES:
            raise ValueError(
                f"Invalid activity_category '{self.activity_category}'. "
                f"Must be one of: {list(ACTIVITY_CATEGORIES)}."
            )

        if self.sport_code is not None and self.sport_code not in SPORT_CODES:
            raise ValueError(
                f"Invalid sport_code '{self.sport_code}'. "
                f"Must be one of: {list(SPORT_CODES)}."
            )

        if self.activity_label is not None:
            if not self.activity_label.strip():
                raise ValueError("activity_label must not be blank.")
            self.activity_label = self.activity_label.strip()

        if (self.started_at is not None and self.ended_at is not None) and self.ended_at <= self.started_at:
            raise ValueError("ended_at must be strictly greater than started_at.")

        return self


SYNC_ACTIVITY_SOURCES: tuple[str, ...] = ("apple_health", "health_connect")


class DailyActivitySyncUpsert(BaseModel):
    """Schema for idempotent upsert of wearable/health-synced daily activity entries."""

    model_config = ConfigDict(extra="forbid")

    log_date: date = Field(..., description="Date of the synced physical activity (YYYY-MM-DD)")
    activity_category: str = Field(
        "walking",
        description=f"One of: {list(ACTIVITY_CATEGORIES)}",
    )
    sport_code: str | None = Field(
        None,
        description=f"Optional sport code from canonical list: {list(SPORT_CODES)}",
    )
    activity_label: str = Field(
        ...,
        min_length=1,
        max_length=128,
        description="User-facing descriptive label for the synced activity.",
    )
    duration_minutes: int = Field(
        ...,
        gt=0,
        le=1440,
        description="Duration in minutes (must be > 0 and <= 1440).",
    )
    started_at: datetime | None = Field(None, description="Optional activity start timestamp.")
    ended_at: datetime | None = Field(None, description="Optional activity end timestamp.")
    gross_energy_kcal: Decimal | None = Field(
        None,
        ge=0,
        description="Optional gross/active energy expenditure in kcal.",
    )
    source: str = Field(
        ...,
        description=f"Health sync source. One of: {list(SYNC_ACTIVITY_SOURCES)}",
    )
    external_sync_id: str = Field(
        ...,
        min_length=1,
        max_length=256,
        description="Deterministic external identifier for idempotent upsert per user and source.",
    )
    external_origin: str | None = Field(
        None,
        max_length=255,
        description="Optional bundle/package identifier of the originating health provider.",
    )

    @model_validator(mode="after")
    def validate_sync_activity(self) -> DailyActivitySyncUpsert:
        if self.activity_category not in ACTIVITY_CATEGORIES:
            raise ValueError(
                f"Invalid activity_category '{self.activity_category}'. "
                f"Must be one of: {list(ACTIVITY_CATEGORIES)}."
            )

        if self.sport_code is not None and self.sport_code not in SPORT_CODES:
            raise ValueError(
                f"Invalid sport_code '{self.sport_code}'. "
                f"Must be one of: {list(SPORT_CODES)}."
            )

        if not self.activity_label.strip():
            raise ValueError("activity_label must not be blank.")
        self.activity_label = self.activity_label.strip()

        if self.source not in SYNC_ACTIVITY_SOURCES:
            raise ValueError(
                f"Invalid sync source '{self.source}'. Must be one of: {list(SYNC_ACTIVITY_SOURCES)}."
            )

        if not self.external_sync_id.strip():
            raise ValueError("external_sync_id must not be blank.")
        self.external_sync_id = self.external_sync_id.strip()

        if (self.started_at is None) != (self.ended_at is None):
            raise ValueError("started_at and ended_at must both be set or both be null.")

        if self.started_at is not None and self.ended_at is not None:
            if self.ended_at <= self.started_at:
                raise ValueError("ended_at must be strictly greater than started_at.")

        return self


class DailyActivityResponse(BaseModel):
    """Response schema for a daily activity log entry."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    log_date: date
    activity_category: str
    sport_code: str | None = None
    activity_label: str
    duration_minutes: int
    started_at: datetime | None = None
    ended_at: datetime | None = None
    gross_energy_kcal: Decimal | None = None
    source: str
    external_sync_id: str | None = None
    external_origin: str | None = None
    workout_session_id: uuid.UUID | None = None
    dedup_status: str
    duplicate_of_id: uuid.UUID | None = None
    created_at: datetime
    updated_at: datetime


class DailyActivitySummaryResponse(BaseModel):
    """Aggregate summary response for activities on a given date."""

    model_config = ConfigDict(from_attributes=True)

    log_date: date
    total_duration_minutes: int
    activities_count: int
    activities: list[DailyActivityResponse] = Field(default_factory=list)
