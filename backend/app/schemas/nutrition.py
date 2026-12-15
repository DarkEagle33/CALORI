"""Pydantic v2 schemas for Nutrition: Food Catalog, Meal Logging, Summaries, Hydration, and AI Food Analysis."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import Any

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.models.domain_values import DEFAULT_NUTRITION_LOGGING_STATUS, NUTRITION_LOGGING_STATUSES


# ==============================================================================
# Food Catalog Schemas
# ==============================================================================


class FoodCatalogItemBase(BaseModel):
    """Base schema for food catalog items."""

    name_en: str = Field(..., min_length=1, max_length=160)
    name_tr: str = Field(..., min_length=1, max_length=160)
    category: str = Field(..., min_length=1, max_length=40)
    default_portion_grams: Decimal = Field(..., gt=Decimal("0.0"), le=Decimal("5000.0"))
    calories_per_100g: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("950.0"))
    protein_per_100g: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("100.0"))
    carbs_per_100g: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("100.0"))
    fat_per_100g: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("100.0"))
    fiber_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("100.0"))


class FoodCatalogItemCreate(FoodCatalogItemBase):
    """Schema for a user creating a custom catalog food item.

    Clients cannot supply created_by_user_id, is_verified, or is_mock_catalog_item.
    """

    model_config = ConfigDict(extra="forbid")

    code: str | None = Field(None, max_length=80)


class FoodCatalogItemUpdate(BaseModel):
    """Schema for partially updating an owned custom food item."""

    model_config = ConfigDict(extra="forbid")

    name_en: str | None = Field(None, min_length=1, max_length=160)
    name_tr: str | None = Field(None, min_length=1, max_length=160)
    category: str | None = Field(None, min_length=1, max_length=40)
    default_portion_grams: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))
    calories_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("10000.0"))
    protein_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1000.0"))
    carbs_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1000.0"))
    fat_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1000.0"))
    fiber_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("100.0"))


class FoodCatalogItemResponse(FoodCatalogItemBase):
    """Response schema for a food catalog item."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    code: str | None
    is_verified: bool
    is_mock_catalog_item: bool
    created_by_user_id: uuid.UUID | None
    created_at: datetime
    updated_at: datetime


# ==============================================================================
# Meal Logging Schemas
# ==============================================================================


class MealEntryCreate(BaseModel):
    """Schema for logging a meal item (catalog-based or manual/quick-add)."""

    model_config = ConfigDict(extra="forbid")

    log_date: date
    meal_type: str = Field(..., description="'breakfast', 'lunch', 'dinner', or 'snacks'")
    source: str = Field("catalog", description="'catalog', 'manual', 'ai_assisted', or 'quick_add'")
    portion_grams: Decimal = Field(..., gt=Decimal("0.0"), le=Decimal("5000.0"))

    # Reference to existing catalog item (global or user-owned)
    food_catalog_item_id: uuid.UUID | None = None

    # Manual or custom entry fields (used when food_catalog_item_id is omitted)
    food_name_en: str | None = Field(None, min_length=1, max_length=160)
    food_name_tr: str | None = Field(None, min_length=1, max_length=160)
    calories_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("10000.0"))
    protein_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1000.0"))
    carbs_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1000.0"))
    fat_per_100g: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1000.0"))

    logged_at: datetime | None = None
    notes: str | None = None


class MealEntryUpdate(BaseModel):
    """Schema for updating an existing meal entry portion, type, or notes."""

    model_config = ConfigDict(extra="forbid")

    portion_grams: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))
    meal_type: str | None = Field(None, description="'breakfast', 'lunch', 'dinner', or 'snacks'")
    logged_at: datetime | None = None
    notes: str | None = None


class MealEntryMoveRequest(BaseModel):
    """Schema for moving a meal entry to a different log date and/or meal category."""

    model_config = ConfigDict(extra="forbid")

    destination_date: date
    destination_meal_type: str | None = Field(None, description="'breakfast', 'lunch', 'dinner', or 'snacks'")


class MealEntryResponse(BaseModel):
    """Response schema for a persisted meal entry with historical nutrition snapshots."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    nutrition_day_id: uuid.UUID
    user_id: uuid.UUID
    meal_type: str
    source: str
    food_catalog_item_id: uuid.UUID | None
    ai_food_analysis_id: uuid.UUID | None

    food_name_en_snapshot: str
    food_name_tr_snapshot: str
    portion_grams: Decimal
    calories_kcal_snapshot: Decimal
    protein_grams_snapshot: Decimal
    carbs_grams_snapshot: Decimal
    fat_grams_snapshot: Decimal

    logged_at: datetime
    notes: str | None
    created_at: datetime
    updated_at: datetime


# ==============================================================================
# Hydration Schemas
# ==============================================================================


class HydrationResponse(BaseModel):
    """Response schema for a user's daily water intake and target."""

    log_date: date
    water_ml: int
    target_water_ml: int | None


class HydrationUpdateRequest(BaseModel):
    """Schema for updating a day's water intake."""

    model_config = ConfigDict(extra="forbid")

    water_ml: int = Field(..., ge=0, le=20000)


# ==============================================================================
# Daily Nutrition Summary Schemas
# ==============================================================================


class MealTypeSummary(BaseModel):
    """Summary of items and nutrition totals for a specific meal type."""

    meal_type: str
    item_count: int
    calories_kcal: Decimal
    protein_grams: Decimal
    carbs_grams: Decimal
    fat_grams: Decimal
    items: list[MealEntryResponse]


class DailyNutritionSummaryResponse(BaseModel):
    """Aggregated daily nutrition totals, meal type breakdowns, and target comparisons."""

    log_date: date
    logging_status: str = DEFAULT_NUTRITION_LOGGING_STATUS
    total_calories_kcal: Decimal
    total_protein_grams: Decimal
    total_carbs_grams: Decimal
    total_fat_grams: Decimal
    total_fiber_grams: Decimal | None
    meal_count: int
    categories_with_entries_count: int

    breakdown_by_meal_type: dict[str, MealTypeSummary]

    # Target values (None if uninitialized or targets_status is not_set)
    target_calories_kcal: int | None
    target_protein_grams: int | None
    target_carbs_grams: int | None
    target_fat_grams: int | None

    # Remaining balances (None if corresponding target is null)
    remaining_calories_kcal: Decimal | None
    remaining_protein_grams: Decimal | None
    remaining_carbs_grams: Decimal | None
    remaining_fat_grams: Decimal | None

    water_intake_ml: int
    target_water_ml: int | None


class NutritionDayDetailResponse(BaseModel):
    """Detailed response for a NutritionDay containing meals and hydration."""

    id: uuid.UUID | None
    log_date: date
    logging_status: str = DEFAULT_NUTRITION_LOGGING_STATUS
    water_ml: int
    meals: list[MealEntryResponse]
    notes: str | None
    target_calories_kcal: int | None
    target_protein_grams: int | None


class NutritionDayLoggingStatusUpdateRequest(BaseModel):
    """Schema for updating the completeness/status of a daily nutrition log."""

    model_config = ConfigDict(extra="forbid")

    logging_status: str = Field(..., description="Must be one of: 'no_records', 'partial', 'completed', 'confirmed_zero'")


# ==============================================================================
# AI Food Analysis Schemas
# ==============================================================================


class AIFoodAnalysisCreate(BaseModel):
    """Schema for persisting an AI-assisted food recognition estimate."""

    model_config = ConfigDict(extra="forbid")

    source_type: str = Field("photo_placeholder", description="'photo_placeholder', 'text_description', 'barcode', or 'voice_note'")
    input_text: str | None = None
    image_storage_path: str | None = None
    provider_name: str = Field("mock_vision", max_length=64)
    model_name: str | None = Field(None, max_length=80)

    recognized_name_en: str = Field(..., min_length=1, max_length=160)
    recognized_name_tr: str = Field(..., min_length=1, max_length=160)
    estimated_portion_grams: Decimal = Field(..., gt=Decimal("0.0"), le=Decimal("5000.0"))
    estimated_calories_kcal: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("10000.0"))
    estimated_protein_grams: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("600.0"))
    estimated_carbs_grams: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("1000.0"))
    estimated_fat_grams: Decimal = Field(..., ge=Decimal("0.0"), le=Decimal("500.0"))
    confidence_score: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1.0"))
    raw_response_json: dict[str, Any] | None = None

class CatalogMatchCandidateResponse(BaseModel):
    """Candidate catalog match for a detected food item."""

    model_config = ConfigDict(from_attributes=True)

    food_catalog_item_id: uuid.UUID
    name_en: str
    name_tr: str
    category: str
    default_portion_grams: Decimal
    calories_per_100g: Decimal
    protein_per_100g: Decimal
    carbs_per_100g: Decimal
    fat_per_100g: Decimal
    fiber_per_100g: Decimal | None = None
    is_verified: bool
    match_score: float
    match_type: str  # 'exact', 'fuzzy', 'unmatched'


class AIDetectedFoodItemResponse(BaseModel):
    """Response schema for a single detected food item within an AI vision analysis."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    ai_food_analysis_id: uuid.UUID
    food_name_en: str
    food_name_tr: str
    description: str | None = None
    estimated_portion_quantity: Decimal | None = None
    portion_unit: str = "unknown"
    estimated_grams: Decimal | None = None
    preparation_state: str = "unknown"
    confidence_score: Decimal | None = None
    uncertainty_notes: str | None = None
    candidate_food_catalog_item_id: uuid.UUID | None = None
    candidate_food_catalog_item: FoodCatalogItemResponse | None = None
    match_candidates: list[CatalogMatchCandidateResponse] = Field(default_factory=list)
    created_at: datetime
    updated_at: datetime

    @model_validator(mode="before")
    @classmethod
    def _extract_orm_attributes(cls, data: Any) -> Any:
        if hasattr(data, "__dict__"):
            d = dict(data.__dict__)
            d.pop("_sa_instance_state", None)
            if "candidate_food_catalog_item" not in d:
                d["candidate_food_catalog_item"] = None
            if "match_candidates" not in d:
                d["match_candidates"] = []
            return d
        return data


class AIFoodAnalysisResponse(BaseModel):
    """Response schema for an AI food analysis record."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    source_type: str
    input_text: str | None = None
    image_storage_path: str | None = None
    provider_name: str
    model_name: str | None = None
    status: str

    recognized_name_en: str | None = None
    recognized_name_tr: str | None = None
    estimated_portion_grams: Decimal | None = None
    estimated_calories_kcal: Decimal | None = None
    estimated_protein_grams: Decimal | None = None
    estimated_carbs_grams: Decimal | None = None
    estimated_fat_grams: Decimal | None = None
    confidence_score: Decimal | None = None

    confirmed_at: datetime | None = None
    discarded_at: datetime | None = None
    created_at: datetime
    updated_at: datetime
    items: list[AIDetectedFoodItemResponse] = Field(default_factory=list)

    @model_validator(mode="before")
    @classmethod
    def _extract_orm_attributes(cls, data: Any) -> Any:
        if hasattr(data, "__dict__"):
            d = dict(data.__dict__)
            d.pop("_sa_instance_state", None)
            if "items" not in d:
                d["items"] = []
            return d
        return data



class AIFoodAnalysisItemCreate(BaseModel):
    """Schema for adding a detected food item to an existing draft."""

    model_config = ConfigDict(extra="forbid")

    food_name_en: str = Field(..., min_length=1, max_length=160)
    food_name_tr: str = Field(..., min_length=1, max_length=160)
    description: str | None = None
    estimated_portion_quantity: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))
    portion_unit: str = Field("unknown", max_length=32)
    estimated_grams: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))
    preparation_state: str = Field("unknown", max_length=32)
    confidence_score: Decimal | None = Field(None, ge=Decimal("0.0"), le=Decimal("1.0"))
    uncertainty_notes: str | None = None
    candidate_food_catalog_item_id: uuid.UUID | None = None


class AIFoodAnalysisItemUpdate(BaseModel):
    """Schema for updating a detected item in an AI analysis draft."""

    model_config = ConfigDict(extra="forbid")

    food_name_en: str | None = Field(None, min_length=1, max_length=160)
    food_name_tr: str | None = Field(None, min_length=1, max_length=160)
    description: str | None = None
    estimated_portion_quantity: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))
    portion_unit: str | None = Field(None, max_length=32)
    estimated_grams: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))
    preparation_state: str | None = Field(None, max_length=32)
    candidate_food_catalog_item_id: uuid.UUID | None = None


class AIFoodAnalysisMatchResponse(BaseModel):
    """Response schema for running/refreshing catalog matching on an AI analysis."""

    analysis_id: uuid.UUID
    items: list[AIDetectedFoodItemResponse]


class AIVisionRecognitionResponse(BaseModel):
    """Response contract for POST /api/v1/nutrition/ai/recognize."""

    analysis_id: uuid.UUID
    user_id: uuid.UUID
    status: str = "pending_confirmation"
    requires_confirmation: bool = True
    source_type: str = "meal_photo"
    provider_name: str
    model_name: str | None = None
    detected_items: list[AIDetectedFoodItemResponse]
    provider_metadata: dict[str, Any] = Field(default_factory=dict)
    created_at: datetime
    updated_at: datetime


class AIFoodAnalysisConfirmRequest(BaseModel):
    """Schema for confirming a single-item AI food analysis and converting it to a MealEntry."""

    model_config = ConfigDict(extra="forbid")

    log_date: date
    meal_type: str = Field("lunch", description="'breakfast', 'lunch', 'dinner', or 'snacks'")
    portion_grams: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))
    notes: str | None = None


class AIFoodAnalysisConfirmResponse(BaseModel):
    """Response schema for single-item atomic confirmation."""

    analysis: AIFoodAnalysisResponse
    meal_entry: MealEntryResponse


class AIFoodAnalysisMultiConfirmItemOverride(BaseModel):
    """Per-item overrides when confirming a multi-item AI analysis draft."""

    model_config = ConfigDict(extra="forbid")

    item_id: uuid.UUID
    candidate_food_catalog_item_id: uuid.UUID | None = None
    portion_grams: Decimal | None = Field(None, gt=Decimal("0.0"), le=Decimal("5000.0"))


class AIFoodAnalysisMultiConfirmRequest(BaseModel):
    """Schema for atomically confirming a multi-item AI food analysis draft."""

    model_config = ConfigDict(extra="forbid")

    log_date: date
    meal_type: str = Field("lunch", description="'breakfast', 'lunch', 'dinner', or 'snacks'")
    notes: str | None = None
    item_overrides: list[AIFoodAnalysisMultiConfirmItemOverride] | None = None


class AIFoodAnalysisMultiConfirmResponse(BaseModel):
    """Response schema for multi-item atomic confirmation."""

    model_config = ConfigDict(from_attributes=True)

    analysis: AIFoodAnalysisResponse
    meal_entries: list[MealEntryResponse]
    nutrition_day_summary: DailyNutritionSummaryResponse | None = None

