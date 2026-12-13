"""SQLAlchemy 2.0 ORM models for Nutrition: FoodCatalogItem, NutritionDay, AIFoodAnalysis, MealEntry."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import TYPE_CHECKING, Any

from sqlalchemy import (
    JSON,
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    Integer,
    Numeric,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin
from app.models.domain_values import (
    DEFAULT_NUTRITION_LOGGING_STATUS,
    NUTRITION_LOGGING_STATUSES,
    sql_in,
)

if TYPE_CHECKING:
    from app.models.user_profile import UserProfile


class FoodCatalogItem(Base, TimestampMixin):
    """Canonical localized food catalog item with per-100g macro definitions."""

    __tablename__ = "food_catalog_items"
    __table_args__ = (
        UniqueConstraint("code", name="uq_food_catalog_items_code"),
        CheckConstraint(
            "default_portion_grams > 0 AND default_portion_grams <= 5000.0",
            name="default_portion_grams_range",
        ),
        CheckConstraint(
            "calories_per_100g >= 0 AND calories_per_100g <= 950.0",
            name="calories_per_100g_range",
        ),
        CheckConstraint(
            "protein_per_100g >= 0 AND protein_per_100g <= 100.0",
            name="protein_per_100g_range",
        ),
        CheckConstraint(
            "carbs_per_100g >= 0 AND carbs_per_100g <= 100.0",
            name="carbs_per_100g_range",
        ),
        CheckConstraint(
            "fat_per_100g >= 0 AND fat_per_100g <= 100.0",
            name="fat_per_100g_range",
        ),
        CheckConstraint(
            "fiber_per_100g IS NULL OR (fiber_per_100g >= 0 AND fiber_per_100g <= 100.0)",
            name="fiber_per_100g_range",
        ),
        Index("ix_food_catalog_items_category", "category"),
        Index("ix_food_catalog_items_created_by_user", "created_by_user_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    code: Mapped[str | None] = mapped_column(String(80), nullable=True)
    name_en: Mapped[str] = mapped_column(String(160), nullable=False)
    name_tr: Mapped[str] = mapped_column(String(160), nullable=False)
    category: Mapped[str] = mapped_column(String(40), nullable=False)
    default_portion_grams: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    calories_per_100g: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    protein_per_100g: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    carbs_per_100g: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    fat_per_100g: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    fiber_per_100g: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)

    is_verified: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )
    is_mock_catalog_item: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )
    created_by_user_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=True,
    )

    created_by_user: Mapped[UserProfile | None] = relationship(
        back_populates="custom_food_items",
    )
    meal_entries: Mapped[list[MealEntry]] = relationship(
        back_populates="food_catalog_item",
    )


class NutritionDay(Base, TimestampMixin):
    """Per-user daily nutrition container with hydration and optional target snapshots."""

    __tablename__ = "nutrition_days"
    __table_args__ = (
        UniqueConstraint("user_id", "log_date", name="uq_nutrition_days_user_date"),
        UniqueConstraint("id", "user_id", name="uq_nutrition_days_id_user"),
        CheckConstraint(
            "water_ml >= 0 AND water_ml <= 20000",
            name="water_ml_range",
        ),
        CheckConstraint(
            "calorie_target_kcal_snapshot IS NULL OR (calorie_target_kcal_snapshot >= 800 AND calorie_target_kcal_snapshot <= 10000)",
            name="calorie_target_snapshot_range",
        ),
        CheckConstraint(
            "protein_target_grams_snapshot IS NULL OR (protein_target_grams_snapshot >= 0 AND protein_target_grams_snapshot <= 600)",
            name="protein_target_snapshot_range",
        ),
        CheckConstraint(
            "carbs_target_grams_snapshot IS NULL OR (carbs_target_grams_snapshot >= 0 AND carbs_target_grams_snapshot <= 1500)",
            name="carbs_target_snapshot_range",
        ),
        CheckConstraint(
            "fat_target_grams_snapshot IS NULL OR (fat_target_grams_snapshot >= 0 AND fat_target_grams_snapshot <= 500)",
            name="fat_target_snapshot_range",
        ),
        CheckConstraint(
            "water_target_ml_snapshot IS NULL OR (water_target_ml_snapshot >= 500 AND water_target_ml_snapshot <= 12000)",
            name="water_target_snapshot_range",
        ),
        CheckConstraint(
            sql_in("logging_status", NUTRITION_LOGGING_STATUSES),
            name="ck_nutrition_days_logging_status",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    log_date: Mapped[date] = mapped_column(Date, nullable=False)
    logging_status: Mapped[str] = mapped_column(
        String(24),
        default=DEFAULT_NUTRITION_LOGGING_STATUS,
        server_default=text(f"'{DEFAULT_NUTRITION_LOGGING_STATUS}'"),
        nullable=False,
    )
    water_ml: Mapped[int] = mapped_column(
        Integer,
        default=0,
        server_default=text("0"),
        nullable=False,
    )

    calorie_target_kcal_snapshot: Mapped[int | None] = mapped_column(Integer, nullable=True)
    protein_target_grams_snapshot: Mapped[int | None] = mapped_column(Integer, nullable=True)
    carbs_target_grams_snapshot: Mapped[int | None] = mapped_column(Integer, nullable=True)
    fat_target_grams_snapshot: Mapped[int | None] = mapped_column(Integer, nullable=True)
    water_target_ml_snapshot: Mapped[int | None] = mapped_column(Integer, nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    user: Mapped[UserProfile] = relationship(back_populates="nutrition_days")
    meal_entries: Mapped[list[MealEntry]] = relationship(
        back_populates="nutrition_day",
        cascade="all, delete-orphan",
        passive_deletes=True,
        overlaps="meal_entries,user",
    )


PHASE_3_4_VISION_TABLES: tuple[str, ...] = (
    "ai_food_analysis_items",
)


class AIFoodAnalysis(Base, TimestampMixin):
    """AI-assisted food recognition record requiring explicit user confirmation before logging."""

    __tablename__ = "ai_food_analyses"
    __table_args__ = (
        UniqueConstraint("id", "user_id", name="uq_ai_food_analyses_id_user"),
        CheckConstraint(
            "source_type IN ('text_description', 'photo_placeholder', 'barcode', 'voice_note', 'meal_photo')",
            name="source_type_valid",
        ),
        CheckConstraint(
            "status IN ('pending_confirmation', 'confirmed', 'discarded')",
            name="status_valid",
        ),
        CheckConstraint(
            "estimated_portion_grams IS NULL OR (estimated_portion_grams > 0 AND estimated_portion_grams <= 5000.0)",
            name="estimated_portion_grams_range",
        ),
        CheckConstraint(
            "estimated_calories_kcal IS NULL OR (estimated_calories_kcal >= 0 AND estimated_calories_kcal <= 10000.0)",
            name="estimated_calories_kcal_range",
        ),
        CheckConstraint(
            "estimated_protein_grams IS NULL OR (estimated_protein_grams >= 0 AND estimated_protein_grams <= 600.0)",
            name="estimated_protein_grams_range",
        ),
        CheckConstraint(
            "estimated_carbs_grams IS NULL OR (estimated_carbs_grams >= 0 AND estimated_carbs_grams <= 1000.0)",
            name="estimated_carbs_grams_range",
        ),
        CheckConstraint(
            "estimated_fat_grams IS NULL OR (estimated_fat_grams >= 0 AND estimated_fat_grams <= 500.0)",
            name="estimated_fat_grams_range",
        ),
        CheckConstraint(
            "confidence_score IS NULL OR (confidence_score >= 0.0 AND confidence_score <= 1.0)",
            name="confidence_score_range",
        ),
        CheckConstraint(
            "(status = 'pending_confirmation' AND confirmed_at IS NULL AND discarded_at IS NULL) OR "
            "(status = 'confirmed' AND confirmed_at IS NOT NULL AND discarded_at IS NULL) OR "
            "(status = 'discarded' AND discarded_at IS NOT NULL AND confirmed_at IS NULL)",
            name="status_timestamps_consistent",
        ),
        Index("ix_ai_food_analyses_user_status_created", "user_id", "status", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    source_type: Mapped[str] = mapped_column(String(32), nullable=False)
    input_text: Mapped[str | None] = mapped_column(Text, nullable=True)
    image_storage_path: Mapped[str | None] = mapped_column(String(512), nullable=True)
    provider_name: Mapped[str] = mapped_column(String(64), nullable=False)
    model_name: Mapped[str | None] = mapped_column(String(80), nullable=True)
    status: Mapped[str] = mapped_column(
        String(28),
        default="pending_confirmation",
        server_default=text("'pending_confirmation'"),
        nullable=False,
    )

    recognized_name_en: Mapped[str | None] = mapped_column(String(160), nullable=True)
    recognized_name_tr: Mapped[str | None] = mapped_column(String(160), nullable=True)
    estimated_portion_grams: Mapped[Decimal | None] = mapped_column(Numeric(6, 2), nullable=True)
    estimated_calories_kcal: Mapped[Decimal | None] = mapped_column(Numeric(6, 2), nullable=True)
    estimated_protein_grams: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    estimated_carbs_grams: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    estimated_fat_grams: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    confidence_score: Mapped[Decimal | None] = mapped_column(Numeric(4, 3), nullable=True)
    raw_response_json: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)

    confirmed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    discarded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    user: Mapped[UserProfile] = relationship(back_populates="ai_food_analyses")
    meal_entries: Mapped[list[MealEntry]] = relationship(
        back_populates="ai_food_analysis",
        primaryjoin="AIFoodAnalysis.id == MealEntry.ai_food_analysis_id",
        foreign_keys="MealEntry.ai_food_analysis_id",
        passive_deletes="all",
    )
    items: Mapped[list[AIFoodAnalysisItem]] = relationship(
        back_populates="ai_food_analysis",
        cascade="all, delete-orphan",
        passive_deletes=True,
        lazy="selectin",
    )


class AIFoodAnalysisItem(Base, TimestampMixin):
    """Child entity representing a discrete food item detected in an AI food recognition analysis."""

    __tablename__ = "ai_food_analysis_items"
    __table_args__ = (
        ForeignKeyConstraint(
            ["ai_food_analysis_id", "user_id"],
            ["ai_food_analyses.id", "ai_food_analyses.user_id"],
            ondelete="CASCADE",
            name="fk_ai_food_analysis_items_analysis_user",
        ),
        CheckConstraint(
            "estimated_portion_quantity IS NULL OR (estimated_portion_quantity > 0 AND estimated_portion_quantity <= 5000.0)",
            name="ck_ai_food_analysis_items_portion_qty_range",
        ),
        CheckConstraint(
            "estimated_grams IS NULL OR (estimated_grams > 0 AND estimated_grams <= 5000.0)",
            name="ck_ai_food_analysis_items_estimated_grams_range",
        ),
        CheckConstraint(
            "confidence_score IS NULL OR (confidence_score >= 0.0 AND confidence_score <= 1.0)",
            name="ck_ai_food_analysis_items_confidence_range",
        ),
        CheckConstraint(
            "preparation_state IN ('raw', 'cooked', 'grilled', 'fried', 'steamed', 'baked', 'boiled', 'roasted', 'unknown')",
            name="ck_ai_food_analysis_items_preparation_state_valid",
        ),
        Index("ix_ai_food_analysis_items_analysis_id", "ai_food_analysis_id"),
        Index("ix_ai_food_analysis_items_user_id", "user_id"),
        Index("ix_ai_food_analysis_items_catalog_item", "candidate_food_catalog_item_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    ai_food_analysis_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        nullable=False,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    food_name_en: Mapped[str] = mapped_column(String(160), nullable=False)
    food_name_tr: Mapped[str] = mapped_column(String(160), nullable=False)
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    estimated_portion_quantity: Mapped[Decimal | None] = mapped_column(Numeric(6, 2), nullable=True)
    portion_unit: Mapped[str] = mapped_column(
        String(32),
        default="unknown",
        server_default=text("'unknown'"),
        nullable=False,
    )
    estimated_grams: Mapped[Decimal | None] = mapped_column(Numeric(6, 2), nullable=True)
    preparation_state: Mapped[str] = mapped_column(
        String(32),
        default="unknown",
        server_default=text("'unknown'"),
        nullable=False,
    )
    confidence_score: Mapped[Decimal | None] = mapped_column(Numeric(4, 3), nullable=True)
    uncertainty_notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    candidate_food_catalog_item_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("food_catalog_items.id", ondelete="SET NULL"),
        nullable=True,
    )

    ai_food_analysis: Mapped[AIFoodAnalysis] = relationship(
        back_populates="items",
        foreign_keys=[ai_food_analysis_id, user_id],
    )
    candidate_food_catalog_item: Mapped[FoodCatalogItem | None] = relationship(lazy="selectin")


class MealEntry(Base, TimestampMixin):
    """Logged meal item storing historical nutrition snapshots captured at logging time.

    Snapshot columns are copied values that are independent of later catalog edits or
    deletions. They are NOT database-immutable: the service layer decides which updates
    are legitimate (e.g. a user correcting ``portion_grams`` recomputes macro snapshots).
    """

    __tablename__ = "meal_entries"
    __table_args__ = (
        ForeignKeyConstraint(
            ["nutrition_day_id", "user_id"],
            ["nutrition_days.id", "nutrition_days.user_id"],
            ondelete="CASCADE",
            name="fk_meal_entries_nutrition_day_user",
        ),
        # Composite ownership FK (MATCH SIMPLE): skipped entirely when ai_food_analysis_id IS NULL.
        # NO ACTION: an analysis referenced by a meal cannot be hard-deleted on its own, which
        # protects the historical link; user deletion still cascades both rows in one statement.
        ForeignKeyConstraint(
            ["ai_food_analysis_id", "user_id"],
            ["ai_food_analyses.id", "ai_food_analyses.user_id"],
            ondelete="NO ACTION",
            name="fk_meal_entries_ai_food_analysis_user",
        ),
        CheckConstraint(
            "meal_type IN ('breakfast', 'lunch', 'dinner', 'snacks')",
            name="meal_type_valid",
        ),
        CheckConstraint(
            "source IN ('catalog', 'manual', 'ai_assisted', 'quick_add')",
            name="source_valid",
        ),
        CheckConstraint(
            "portion_grams > 0 AND portion_grams <= 5000.0",
            name="portion_grams_range",
        ),
        CheckConstraint(
            "calories_kcal_snapshot >= 0 AND calories_kcal_snapshot <= 10000.0",
            name="calories_kcal_snapshot_range",
        ),
        CheckConstraint(
            "protein_grams_snapshot >= 0 AND protein_grams_snapshot <= 600.0",
            name="protein_grams_snapshot_range",
        ),
        CheckConstraint(
            "carbs_grams_snapshot >= 0 AND carbs_grams_snapshot <= 1000.0",
            name="carbs_grams_snapshot_range",
        ),
        CheckConstraint(
            "fat_grams_snapshot >= 0 AND fat_grams_snapshot <= 500.0",
            name="fat_grams_snapshot_range",
        ),
        Index("ix_meal_entries_nutrition_day_meal_type", "nutrition_day_id", "meal_type"),
        Index("ix_meal_entries_user_logged_at", "user_id", "logged_at"),
        Index("ix_meal_entries_food_catalog_item_id", "food_catalog_item_id"),
        Index("ix_meal_entries_ai_food_analysis_id", "ai_food_analysis_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    nutrition_day_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        nullable=False,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    meal_type: Mapped[str] = mapped_column(String(20), nullable=False)
    source: Mapped[str] = mapped_column(String(24), nullable=False)

    food_catalog_item_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("food_catalog_items.id", ondelete="SET NULL"),
        nullable=True,
    )
    ai_food_analysis_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid(as_uuid=True),
        nullable=True,
    )

    # Historical snapshots, independent of later catalog edits/deletions (not DB-immutable)
    food_name_en_snapshot: Mapped[str] = mapped_column(String(160), nullable=False)
    food_name_tr_snapshot: Mapped[str] = mapped_column(String(160), nullable=False)
    portion_grams: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    calories_kcal_snapshot: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    protein_grams_snapshot: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    carbs_grams_snapshot: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    fat_grams_snapshot: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)

    logged_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    user: Mapped[UserProfile] = relationship(
        back_populates="meal_entries",
        overlaps="meal_entries,nutrition_day",
    )
    nutrition_day: Mapped[NutritionDay] = relationship(
        back_populates="meal_entries",
        foreign_keys=[nutrition_day_id, user_id],
        overlaps="meal_entries,user",
    )
    food_catalog_item: Mapped[FoodCatalogItem | None] = relationship(
        back_populates="meal_entries",
    )
    # Joined on the analysis id only so ORM dissociation never writes user_id = NULL;
    # same-user ownership is enforced by fk_meal_entries_ai_food_analysis_user.
    ai_food_analysis: Mapped[AIFoodAnalysis | None] = relationship(
        back_populates="meal_entries",
        primaryjoin="AIFoodAnalysis.id == MealEntry.ai_food_analysis_id",
        foreign_keys=[ai_food_analysis_id],
    )
