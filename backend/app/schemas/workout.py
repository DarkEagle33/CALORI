"""Pydantic v2 schemas for the Workout domain: Exercises, Sessions, Session Exercises, Sets, and Records."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Any

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.models.domain_values import EXERCISE_CATEGORIES

VALID_MUSCLE_GROUPS = (
    "chest",
    "back",
    "shoulders",
    "biceps",
    "triceps",
    "legs",
    "glutes",
    "core",
    "full_body",
    "cardio",
)

VALID_EQUIPMENT = (
    "barbell",
    "dumbbell",
    "machine",
    "cable",
    "bodyweight",
    "kettlebell",
    "resistance_band",
    "cardio_machine",
    "other",
)

VALID_SET_TYPES = ("warmup", "working", "dropset", "failure")
VALID_SESSION_STATUSES = ("in_progress", "completed", "cancelled")


# ==============================================================================
# Exercise Catalog Schemas
# ==============================================================================


class ExerciseBase(BaseModel):
    """Base definition for an exercise catalog item."""

    name_en: str = Field(..., min_length=1, max_length=160)
    name_tr: str = Field(..., min_length=1, max_length=160)
    primary_muscle_group: str = Field(..., max_length=32)
    secondary_muscle_groups: list[str] | None = None
    equipment: str = Field(..., max_length=32)
    category: str = Field(..., max_length=32)
    instructions_en: str = Field(..., min_length=1)
    instructions_tr: str = Field(..., min_length=1)
    image_asset_path: str | None = Field(None, max_length=255)

    @field_validator("primary_muscle_group")
    @classmethod
    def validate_muscle_group(cls, val: str) -> str:
        if val not in VALID_MUSCLE_GROUPS:
            raise ValueError(f"Invalid primary_muscle_group '{val}'. Must be one of: {list(VALID_MUSCLE_GROUPS)}.")
        return val

    @field_validator("equipment")
    @classmethod
    def validate_equipment(cls, val: str) -> str:
        if val not in VALID_EQUIPMENT:
            raise ValueError(f"Invalid equipment '{val}'. Must be one of: {list(VALID_EQUIPMENT)}.")
        return val

    @field_validator("category")
    @classmethod
    def validate_category(cls, val: str) -> str:
        # Support both Flutter camelCase/short and DB enum values
        mapping = {
            "compound": "compound_strength",
            "isolation": "isolation_strength",
            "coreStability": "core_stability",
        }
        val = mapping.get(val, val)
        if val not in EXERCISE_CATEGORIES:
            raise ValueError(f"Invalid category '{val}'. Must be one of: {list(EXERCISE_CATEGORIES)}.")
        return val


class ExerciseCreate(ExerciseBase):
    """Schema for a user creating a custom exercise item."""

    model_config = ConfigDict(extra="forbid")
    code: str | None = Field(None, max_length=80)


class ExerciseUpdate(BaseModel):
    """Schema for partially updating an owned custom exercise item."""

    model_config = ConfigDict(extra="forbid")

    name_en: str | None = Field(None, min_length=1, max_length=160)
    name_tr: str | None = Field(None, min_length=1, max_length=160)
    primary_muscle_group: str | None = Field(None, max_length=32)
    secondary_muscle_groups: list[str] | None = None
    equipment: str | None = Field(None, max_length=32)
    category: str | None = Field(None, max_length=32)
    instructions_en: str | None = None
    instructions_tr: str | None = None
    image_asset_path: str | None = Field(None, max_length=255)

    @field_validator("primary_muscle_group")
    @classmethod
    def validate_muscle_group(cls, val: str | None) -> str | None:
        if val is not None and val not in VALID_MUSCLE_GROUPS:
            raise ValueError(f"Invalid primary_muscle_group '{val}'. Must be one of: {list(VALID_MUSCLE_GROUPS)}.")
        return val

    @field_validator("equipment")
    @classmethod
    def validate_equipment(cls, val: str | None) -> str | None:
        if val is not None and val not in VALID_EQUIPMENT:
            raise ValueError(f"Invalid equipment '{val}'. Must be one of: {list(VALID_EQUIPMENT)}.")
        return val

    @field_validator("category")
    @classmethod
    def validate_category(cls, val: str | None) -> str | None:
        if val is not None:
            mapping = {
                "compound": "compound_strength",
                "isolation": "isolation_strength",
                "coreStability": "core_stability",
            }
            val = mapping.get(val, val)
            if val not in EXERCISE_CATEGORIES:
                raise ValueError(f"Invalid category '{val}'. Must be one of: {list(EXERCISE_CATEGORIES)}.")
        return val


class ExerciseResponse(ExerciseBase):
    """Response schema for an exercise catalog item."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    code: str | None = None
    is_mock_catalog_item: bool = False
    created_by_user_id: uuid.UUID | None = None
    created_at: datetime
    updated_at: datetime


# ==============================================================================
# Workout Set Schemas
# ==============================================================================


class WorkoutSetCreate(BaseModel):
    """Schema for adding an individual set to a session exercise."""

    model_config = ConfigDict(extra="forbid")

    set_number: int | None = Field(None, ge=1, le=100)
    set_type: str = Field("working", max_length=20)
    weight_kg: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1500.0"))
    reps: int | None = Field(None, ge=0, le=1000)
    duration_seconds: int | None = Field(None, ge=0, le=86400)
    rpe: Decimal | None = Field(None, ge=Decimal("1.0"), le=Decimal("10.0"))
    rest_seconds_target: int | None = Field(None, ge=0, le=900)
    is_completed: bool = False
    notes: str | None = None

    @field_validator("set_type")
    @classmethod
    def validate_set_type(cls, val: str) -> str:
        if val not in VALID_SET_TYPES:
            raise ValueError(f"Invalid set_type '{val}'. Must be one of: {list(VALID_SET_TYPES)}.")
        return val


class WorkoutSetUpdate(BaseModel):
    """Schema for updating an existing workout set."""

    model_config = ConfigDict(extra="forbid")

    set_number: int | None = Field(None, ge=1, le=100)
    set_type: str | None = Field(None, max_length=20)
    weight_kg: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1500.0"))
    reps: int | None = Field(None, ge=0, le=1000)
    duration_seconds: int | None = Field(None, ge=0, le=86400)
    rpe: Decimal | None = Field(None, ge=Decimal("1.0"), le=Decimal("10.0"))
    rest_seconds_target: int | None = Field(None, ge=0, le=900)
    is_completed: bool | None = None
    notes: str | None = None

    @field_validator("set_type")
    @classmethod
    def validate_set_type(cls, val: str | None) -> str | None:
        if val is not None and val not in VALID_SET_TYPES:
            raise ValueError(f"Invalid set_type '{val}'. Must be one of: {list(VALID_SET_TYPES)}.")
        return val


class WorkoutSetResponse(BaseModel):
    """Response schema for a workout set with calculated volume and 1RM metrics."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    workout_session_exercise_id: uuid.UUID
    user_id: uuid.UUID
    set_number: int
    set_type: str
    weight_kg: Decimal | None = None
    reps: int | None = None
    duration_seconds: int | None = None
    rpe: Decimal | None = None
    rest_seconds_target: int | None = None
    is_completed: bool
    completed_at: datetime | None = None
    volume_kg: Decimal = Decimal("0.0")
    estimated_1rm_kg: Decimal | None = None
    created_at: datetime
    updated_at: datetime


# ==============================================================================
# Workout Session Exercise Schemas
# ==============================================================================


class WorkoutSessionExerciseCreate(BaseModel):
    """Schema for adding an exercise to an in-progress workout session."""

    model_config = ConfigDict(extra="forbid")

    exercise_id: uuid.UUID
    order_index: int | None = Field(None, ge=0, le=200)
    rest_timer_seconds: int = Field(90, ge=0, le=900)
    notes: str | None = None


class WorkoutSessionExerciseUpdate(BaseModel):
    """Schema for updating an exercise block inside a workout session."""

    model_config = ConfigDict(extra="forbid")

    order_index: int | None = Field(None, ge=0, le=200)
    rest_timer_seconds: int | None = Field(None, ge=0, le=900)
    notes: str | None = None


class WorkoutSessionExerciseResponse(BaseModel):
    """Response schema for an exercise block with historical snapshots and ordered sets."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    workout_session_id: uuid.UUID
    user_id: uuid.UUID
    exercise_id: uuid.UUID | None = None
    exercise_name_en_snapshot: str
    exercise_name_tr_snapshot: str
    primary_muscle_group_snapshot: str
    equipment_snapshot: str
    order_index: int
    rest_timer_seconds: int
    notes: str | None = None
    sets: list[WorkoutSetResponse] = []
    completed_sets_count: int = 0
    total_volume_kg: Decimal = Decimal("0.0")
    created_at: datetime
    updated_at: datetime


# ==============================================================================
# Workout Session & Personal Record Schemas
# ==============================================================================


class PersonalRecordResponse(BaseModel):
    """Personal record for an exercise distinguishing max weight from estimated 1RM."""

    model_config = ConfigDict(from_attributes=True)

    exercise_id: uuid.UUID
    exercise_name_en: str
    exercise_name_tr: str
    max_weight_kg: Decimal
    reps_at_max_weight: int
    max_set_volume_kg: Decimal
    estimated_one_rep_max_kg: Decimal
    achieved_date: date


class WorkoutSessionCreate(BaseModel):
    """Schema for initiating a new active workout session."""

    model_config = ConfigDict(extra="forbid")

    title: str = Field(..., min_length=1, max_length=120)
    started_at: datetime | None = None
    notes: str | None = None


class WorkoutSessionUpdate(BaseModel):
    """Schema for updating an active workout session."""

    model_config = ConfigDict(extra="forbid")

    title: str | None = Field(None, min_length=1, max_length=120)
    active_duration_seconds: int | None = Field(None, ge=0, le=86400)
    notes: str | None = None


class WorkoutSessionCompleteRequest(BaseModel):
    """Payload for completing an active workout session."""

    model_config = ConfigDict(extra="forbid")

    completed_at: datetime | None = None
    active_duration_seconds: int | None = Field(None, ge=0, le=86400)
    notes: str | None = None


class WorkoutSessionListItemResponse(BaseModel):
    """Summary item for browsing workout sessions."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    title: str
    status: str
    started_at: datetime
    completed_at: datetime | None = None
    cancelled_at: datetime | None = None
    active_duration_seconds: int
    estimated_calories_burned_kcal: int | None = None
    exercise_count: int = 0
    completed_set_count: int = 0
    total_volume_kg: Decimal = Decimal("0.0")
    created_at: datetime
    updated_at: datetime


class WorkoutSessionDetailResponse(BaseModel):
    """Complete detail response for a workout session with nested exercises and sets."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    title: str
    status: str
    started_at: datetime
    completed_at: datetime | None = None
    cancelled_at: datetime | None = None
    active_duration_seconds: int
    estimated_calories_burned_kcal: int | None = None
    notes: str | None = None
    exercises: list[WorkoutSessionExerciseResponse] = []
    completed_exercise_count: int = 0
    completed_set_count: int = 0
    total_volume_kg: Decimal = Decimal("0.0")
    personal_records: list[PersonalRecordResponse] = []
    created_at: datetime
    updated_at: datetime
