"""SQLAlchemy 2.0 ORM models for UserProfile, BodyMeasurement, and FitnessGoal."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import (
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
    UniqueConstraint,
    Uuid,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, CreatedAtMixin, TimestampMixin
from app.models.domain_values import (
    ACTIVITY_LEVELS,
    BIOLOGICAL_SEXES,
    DEFAULT_THEME_MODE,
    DEFAULT_THEME_PALETTE,
    DEFAULT_WEIGHT_LOSS_STRATEGY,
    GOAL_PACES,
    LANGUAGE_CODES,
    MEASUREMENT_ORIGINS,
    PRIMARY_GOALS,
    TARGET_STATUSES,
    THEME_MODES,
    THEME_PALETTES,
    WEIGHT_LOSS_STRATEGIES,
    sql_in,
)

if TYPE_CHECKING:
    from app.models.activity import (
        DailyActivityLog,
        UserActivityProfile,
        UserActivityProfileSport,
    )
    from app.models.analytics import (
        CalorieTargetRecommendation,
        EnergyCalculationSnapshot,
        EnergyEstimate,
        WeightMeasurement,
    )
    from app.models.nutrition import (
        AIFoodAnalysis,
        FoodCatalogItem,
        MealEntry,
        NutritionDay,
    )
    from app.models.settings import (
        AIConversation,
        AIConversationMessage,
        UserSettings,
        UserSubscription,
    )
    from app.models.workout import (
        Exercise,
        WorkoutSession,
        WorkoutSessionExercise,
        WorkoutSet,
    )


class UserProfile(Base, TimestampMixin):
    """Canonical user profile entity with a 1:1 UUID link to Supabase auth.users(id)."""

    __tablename__ = "user_profiles"
    __table_args__ = (
        CheckConstraint(
            "birth_year IS NULL OR (birth_year >= 1900 AND birth_year <= 2100)",
            name="birth_year_range",
        ),
        CheckConstraint(
            f"biological_sex IS NULL OR {sql_in('biological_sex', BIOLOGICAL_SEXES)}",
            name="biological_sex_valid",
        ),
        CheckConstraint(
            sql_in("preferred_language", LANGUAGE_CODES),
            name="preferred_language_valid",
        ),
        CheckConstraint(
            sql_in("preferred_theme_palette", THEME_PALETTES),
            name="preferred_theme_palette_valid",
        ),
        CheckConstraint(
            sql_in("preferred_theme_mode", THEME_MODES),
            name="preferred_theme_mode_valid",
        ),
        ForeignKeyConstraint(
            ["initial_measurement_id", "id"],
            ["body_measurements.id", "body_measurements.user_id"],
            ondelete="NO ACTION",
            name="fk_user_profiles_initial_measurement_owner",
            use_alter=True,
        ),
        Index(
            "uq_user_profiles_initial_measurement_id",
            "initial_measurement_id",
            unique=True,
            sqlite_where=text("initial_measurement_id IS NOT NULL"),
            postgresql_where=text("initial_measurement_id IS NOT NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    email: Mapped[str | None] = mapped_column(String(255), nullable=True)
    display_name: Mapped[str | None] = mapped_column(String(80), nullable=True)
    birth_year: Mapped[int | None] = mapped_column(Integer, nullable=True)
    date_of_birth: Mapped[date | None] = mapped_column(Date, nullable=True)
    # Nullable: Flutter only requests biological sex for the weight_based estimation method.
    biological_sex: Mapped[str | None] = mapped_column(String(24), nullable=True)
    preferred_language: Mapped[str] = mapped_column(
        String(5),
        default="en",
        server_default=text("'en'"),
        nullable=False,
    )
    preferred_theme_palette: Mapped[str] = mapped_column(
        String(24),
        default=DEFAULT_THEME_PALETTE,
        server_default=text(f"'{DEFAULT_THEME_PALETTE}'"),
        nullable=False,
    )
    preferred_theme_mode: Mapped[str] = mapped_column(
        String(16),
        default=DEFAULT_THEME_MODE,
        server_default=text(f"'{DEFAULT_THEME_MODE}'"),
        nullable=False,
    )
    initial_measurement_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid(as_uuid=True),
        nullable=True,
    )
    onboarding_completed_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )

    # Relationships
    body_measurements: Mapped[list[BodyMeasurement]] = relationship(
        back_populates="user",
        foreign_keys="BodyMeasurement.user_id",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    initial_measurement: Mapped[BodyMeasurement | None] = relationship(
        foreign_keys=[initial_measurement_id],
        post_update=True,
        viewonly=True,
    )
    activity_profile: Mapped[UserActivityProfile | None] = relationship(
        back_populates="user",
        uselist=False,
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    activity_profile_sports: Mapped[list[UserActivityProfileSport]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
        overlaps="activity_profile,other_sports",
    )
    daily_activity_logs: Mapped[list[DailyActivityLog]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    fitness_goal: Mapped[FitnessGoal | None] = relationship(
        back_populates="user",
        uselist=False,
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    custom_food_items: Mapped[list[FoodCatalogItem]] = relationship(
        back_populates="created_by_user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    nutrition_days: Mapped[list[NutritionDay]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    meal_entries: Mapped[list[MealEntry]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    ai_food_analyses: Mapped[list[AIFoodAnalysis]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    custom_exercises: Mapped[list[Exercise]] = relationship(
        back_populates="created_by_user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    workout_sessions: Mapped[list[WorkoutSession]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    workout_session_exercises: Mapped[list[WorkoutSessionExercise]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    workout_sets: Mapped[list[WorkoutSet]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    weight_measurements: Mapped[list[WeightMeasurement]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    energy_estimates: Mapped[list[EnergyEstimate]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    calorie_target_recommendations: Mapped[list[CalorieTargetRecommendation]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    energy_calculation_snapshots: Mapped[list[EnergyCalculationSnapshot]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    ai_conversations: Mapped[list[AIConversation]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    ai_conversation_messages: Mapped[list[AIConversationMessage]] = relationship(
        back_populates="user",
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    user_settings: Mapped[UserSettings | None] = relationship(
        back_populates="user",
        uselist=False,
        cascade="all, delete-orphan",
        passive_deletes=True,
    )
    user_subscription: Mapped[UserSubscription | None] = relationship(
        back_populates="user",
        uselist=False,
        cascade="all, delete-orphan",
        passive_deletes=True,
    )


class BodyMeasurement(Base, CreatedAtMixin):
    """Historical body composition and circumference measurements in canonical metric units."""

    __tablename__ = "body_measurements"
    __table_args__ = (
        CheckConstraint(
            "height_cm >= 100.0 AND height_cm <= 250.0",
            name="height_cm_range",
        ),
        CheckConstraint(
            "weight_kg >= 25.0 AND weight_kg <= 350.0",
            name="weight_kg_range",
        ),
        CheckConstraint(
            "body_fat_percentage IS NULL OR (body_fat_percentage >= 2.0 AND body_fat_percentage <= 70.0)",
            name="body_fat_percentage_range",
        ),
        CheckConstraint(
            "waist_cm IS NULL OR (waist_cm >= 35.0 AND waist_cm <= 250.0)",
            name="waist_cm_range",
        ),
        CheckConstraint(
            "hip_cm IS NULL OR (hip_cm >= 40.0 AND hip_cm <= 250.0)",
            name="hip_cm_range",
        ),
        CheckConstraint(
            "chest_cm IS NULL OR (chest_cm >= 40.0 AND chest_cm <= 250.0)",
            name="chest_cm_range",
        ),
        CheckConstraint(
            "neck_cm IS NULL OR (neck_cm >= 20.0 AND neck_cm <= 90.0)",
            name="neck_cm_range",
        ),
        CheckConstraint(
            "arm_cm IS NULL OR (arm_cm >= 15.0 AND arm_cm <= 100.0)",
            name="arm_cm_range",
        ),
        CheckConstraint(
            "thigh_cm IS NULL OR (thigh_cm >= 25.0 AND thigh_cm <= 130.0)",
            name="thigh_cm_range",
        ),
        CheckConstraint(
            sql_in("origin", MEASUREMENT_ORIGINS),
            name="origin_valid",
        ),
        UniqueConstraint("id", "user_id", name="uq_body_measurements_id_user"),
        Index("ix_body_measurements_user_measured_at", "user_id", "measured_at"),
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
    origin: Mapped[str] = mapped_column(
        String(16),
        default="manual",
        server_default=text("'manual'"),
        nullable=False,
    )
    measured_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
    )
    height_cm: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    weight_kg: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)

    # Optional circumference and body fat fields — never defaulted to 0
    body_fat_percentage: Mapped[Decimal | None] = mapped_column(Numeric(4, 1), nullable=True)
    waist_cm: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    hip_cm: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    chest_cm: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    neck_cm: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    arm_cm: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    thigh_cm: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)

    user: Mapped[UserProfile] = relationship(
        back_populates="body_measurements",
        foreign_keys=[user_id],
    )


class FitnessGoal(Base, TimestampMixin):
    """Active fitness goal, optional confirmed macro targets, and adaptive expenditure preferences.

    Daily calorie/macro/water targets are nullable and have NO server defaults so that a
    generic value (e.g. 2000 kcal) can never masquerade as a personalized recommendation.
    ``targets_status`` records how the current targets were established.
    """

    __tablename__ = "fitness_goals"
    __table_args__ = (
        UniqueConstraint("user_id", name="uq_fitness_goals_user_id"),
        CheckConstraint(
            sql_in("primary_goal", PRIMARY_GOALS),
            name="primary_goal_valid",
        ),
        CheckConstraint(
            f"activity_level IS NULL OR {sql_in('activity_level', ACTIVITY_LEVELS)}",
            name="activity_level_valid",
        ),
        CheckConstraint(
            sql_in("goal_pace", GOAL_PACES),
            name="goal_pace_valid",
        ),
        CheckConstraint(
            sql_in("weight_loss_strategy", WEIGHT_LOSS_STRATEGIES),
            name="weight_loss_strategy_valid",
        ),
        CheckConstraint(
            "primary_goal = 'lose_weight' OR weight_loss_strategy = 'standard'",
            name="weight_loss_strategy_goal_consistent",
        ),
        CheckConstraint(
            "target_weight_kg IS NULL OR (target_weight_kg >= 25.0 AND target_weight_kg <= 350.0)",
            name="target_weight_kg_range",
        ),
        # Range checks below evaluate to UNKNOWN (and therefore pass) when the target is NULL.
        CheckConstraint(
            "daily_calorie_target_kcal >= 800 AND daily_calorie_target_kcal <= 10000",
            name="daily_calorie_target_range",
        ),
        CheckConstraint(
            "daily_protein_target_grams >= 0 AND daily_protein_target_grams <= 600",
            name="daily_protein_target_range",
        ),
        CheckConstraint(
            "daily_carbs_target_grams >= 0 AND daily_carbs_target_grams <= 1500",
            name="daily_carbs_target_range",
        ),
        CheckConstraint(
            "daily_fat_target_grams >= 0 AND daily_fat_target_grams <= 500",
            name="daily_fat_target_range",
        ),
        CheckConstraint(
            "daily_water_target_ml >= 500 AND daily_water_target_ml <= 12000",
            name="daily_water_target_range",
        ),
        CheckConstraint(
            sql_in("targets_status", TARGET_STATUSES),
            name="targets_status_valid",
        ),
        CheckConstraint(
            "(targets_status = 'not_set' AND daily_calorie_target_kcal IS NULL "
            "AND daily_protein_target_grams IS NULL AND daily_carbs_target_grams IS NULL "
            "AND daily_fat_target_grams IS NULL AND targets_confirmed_at IS NULL) OR "
            "(targets_status IN ('user_set', 'recommendation_accepted') "
            "AND daily_calorie_target_kcal IS NOT NULL AND targets_confirmed_at IS NOT NULL) OR "
            "(targets_status = 'legacy_unconfirmed' AND targets_confirmed_at IS NULL)",
            name="targets_status_consistent",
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
    primary_goal: Mapped[str] = mapped_column(String(24), nullable=False)
    activity_level: Mapped[str | None] = mapped_column(String(24), nullable=True)
    goal_pace: Mapped[str] = mapped_column(
        String(24),
        default="steady",
        server_default=text("'steady'"),
        nullable=False,
    )
    weight_loss_strategy: Mapped[str] = mapped_column(
        String(32),
        default=DEFAULT_WEIGHT_LOSS_STRATEGY,
        server_default=text(f"'{DEFAULT_WEIGHT_LOSS_STRATEGY}'"),
        nullable=False,
    )
    target_weight_kg: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    target_date: Mapped[date | None] = mapped_column(Date, nullable=True)

    # Optional targets — NULL means "no confirmed target", never a generic default.
    daily_calorie_target_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    daily_protein_target_grams: Mapped[int | None] = mapped_column(Integer, nullable=True)
    daily_carbs_target_grams: Mapped[int | None] = mapped_column(Integer, nullable=True)
    daily_fat_target_grams: Mapped[int | None] = mapped_column(Integer, nullable=True)
    daily_water_target_ml: Mapped[int | None] = mapped_column(Integer, nullable=True)
    targets_status: Mapped[str] = mapped_column(
        String(24),
        default="not_set",
        server_default=text("'not_set'"),
        nullable=False,
    )
    targets_confirmed_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
    use_adaptive_energy_model: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )
    include_logged_workouts_in_expenditure: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )

    user: Mapped[UserProfile] = relationship(back_populates="fitness_goal")
