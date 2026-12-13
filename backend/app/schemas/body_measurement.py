"""Pydantic v2 schemas for Body Measurements."""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field


class BodyMeasurementBase(BaseModel):
    """Base fields for body composition and circumference metrics."""

    height_cm: Decimal = Field(..., ge=Decimal("100.0"), le=Decimal("250.0"), description="Height in centimeters")
    weight_kg: Decimal = Field(..., ge=Decimal("25.0"), le=Decimal("350.0"), description="Weight in kilograms")
    body_fat_percentage: Decimal | None = Field(None, ge=Decimal("2.0"), le=Decimal("70.0"))
    waist_cm: Decimal | None = Field(None, ge=Decimal("35.0"), le=Decimal("250.0"))
    hip_cm: Decimal | None = Field(None, ge=Decimal("40.0"), le=Decimal("250.0"))
    chest_cm: Decimal | None = Field(None, ge=Decimal("40.0"), le=Decimal("250.0"))
    neck_cm: Decimal | None = Field(None, ge=Decimal("20.0"), le=Decimal("70.0"))
    arm_cm: Decimal | None = Field(None, ge=Decimal("15.0"), le=Decimal("100.0"))
    thigh_cm: Decimal | None = Field(None, ge=Decimal("25.0"), le=Decimal("130.0"))


class BodyMeasurementCreate(BodyMeasurementBase):
    """Schema for recording a new body measurement entry."""

    model_config = ConfigDict(extra="forbid")

    measured_at: datetime | None = Field(
        None,
        description="Timestamp of measurement in UTC; defaults to current time if omitted",
    )


class BodyMeasurementUpdate(BaseModel):
    """Schema for updating an existing body measurement entry."""

    model_config = ConfigDict(extra="forbid")

    measured_at: datetime | None = None
    height_cm: Decimal | None = Field(None, ge=Decimal("100.0"), le=Decimal("250.0"))
    weight_kg: Decimal | None = Field(None, ge=Decimal("25.0"), le=Decimal("350.0"))
    body_fat_percentage: Decimal | None = Field(None, ge=Decimal("2.0"), le=Decimal("70.0"))
    waist_cm: Decimal | None = Field(None, ge=Decimal("35.0"), le=Decimal("250.0"))
    hip_cm: Decimal | None = Field(None, ge=Decimal("40.0"), le=Decimal("250.0"))
    chest_cm: Decimal | None = Field(None, ge=Decimal("40.0"), le=Decimal("250.0"))
    neck_cm: Decimal | None = Field(None, ge=Decimal("20.0"), le=Decimal("70.0"))
    arm_cm: Decimal | None = Field(None, ge=Decimal("15.0"), le=Decimal("100.0"))
    thigh_cm: Decimal | None = Field(None, ge=Decimal("25.0"), le=Decimal("130.0"))


class BodyMeasurementResponse(BodyMeasurementBase):
    """Response schema for a single body measurement."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    origin: str = "manual"
    measured_at: datetime
    created_at: datetime
