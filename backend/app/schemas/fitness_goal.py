"""Pydantic v2 schemas for Fitness Goals and Nutritional Targets."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models.domain_values import (
    ACTIVITY_LEVELS,
    GOAL_PACES,
    PRIMARY_GOALS,
    TARGET_STATUSES,
)


class FitnessGoalResponse(BaseModel):
    """Response schema for a user's active fitness goal and target preferences."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    primary_goal: str
    activity_level: str | None = None
    goal_pace: str
    weight_loss_strategy: str = "standard"
    target_weight_kg: Decimal | None
    target_date: date | None

    daily_calorie_target_kcal: int | None
    daily_protein_target_grams: int | None
    daily_carbs_target_grams: int | None
    daily_fat_target_grams: int | None
    daily_water_target_ml: int | None
    targets_status: str
    targets_confirmed_at: datetime | None

    use_adaptive_energy_model: bool
    include_logged_workouts_in_expenditure: bool
    created_at: datetime
    updated_at: datetime


class FitnessGoalUpdate(BaseModel):
    """Schema for updating fitness goal, macro targets, and expenditure options."""

    model_config = ConfigDict(extra="forbid")

    primary_goal: str | None = Field(None)
    activity_level: str | None = Field(None)
    goal_pace: str | None = Field(None)
    weight_loss_strategy: str | None = Field(None)
    target_weight_kg: Decimal | None = Field(None, ge=Decimal("25.0"), le=Decimal("350.0"))
    target_date: date | None = None

    # Optional confirmed target updates
    daily_calorie_target_kcal: int | None = Field(None, ge=800, le=10000)
    daily_protein_target_grams: int | None = Field(None, ge=0, le=600)
    daily_carbs_target_grams: int | None = Field(None, ge=0, le=1500)
    daily_fat_target_grams: int | None = Field(None, ge=0, le=500)
    daily_water_target_ml: int | None = Field(None, ge=500, le=12000)

    use_adaptive_energy_model: bool | None = None
    include_logged_workouts_in_expenditure: bool | None = None
