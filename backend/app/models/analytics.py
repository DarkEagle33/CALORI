"""SQLAlchemy 2.0 ORM models for Analytics: WeightMeasurement, EnergyEstimate, CalorieTargetRecommendation."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import TYPE_CHECKING, Any

from sqlalchemy import (
    JSON,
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

from app.models.base import Base, TimestampMixin, utc_now
from app.models.domain_values import (
    SNAPSHOT_CALCULATION_STATUSES,
    SNAPSHOT_CONFIDENCE_LEVELS,
    sql_in,
)

if TYPE_CHECKING:
    from app.models.user_profile import UserProfile


class WeightMeasurement(Base, TimestampMixin):
    """Daily canonical weight log in kg for EMA smoothing and adaptive energy tracking."""

    __tablename__ = "weight_measurements"
    __table_args__ = (
        UniqueConstraint("user_id", "log_date", name="uq_weight_measurements_user_log_date"),
        CheckConstraint(
            "weight_kg >= 25.0 AND weight_kg <= 350.0",
            name="weight_kg_range",
        ),
        CheckConstraint(
            "body_fat_percentage IS NULL OR (body_fat_percentage >= 2.0 AND body_fat_percentage <= 70.0)",
            name="body_fat_percentage_range",
        ),
        CheckConstraint(
            "source IN ('manual', 'onboarding', 'profile_sync', 'smart_scale')",
            name="source_valid",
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
    measured_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    weight_kg: Mapped[Decimal] = mapped_column(Numeric(5, 2), nullable=False)
    body_fat_percentage: Mapped[Decimal | None] = mapped_column(Numeric(4, 1), nullable=True)
    source: Mapped[str] = mapped_column(
        String(24),
        default="manual",
        server_default=text("'manual'"),
        nullable=False,
    )
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    user: Mapped[UserProfile] = relationship(back_populates="weight_measurements")


class EnergyEstimate(Base, TimestampMixin):
    """Daily expenditure estimate combining Mifflin-St Jeor BMR, activity TDEE, and adaptive TDEE."""

    __tablename__ = "energy_estimates"
    __table_args__ = (
        UniqueConstraint("user_id", "estimate_date", name="uq_energy_estimates_user_date"),
        UniqueConstraint("id", "user_id", name="uq_energy_estimates_id_user"),
        CheckConstraint(
            "bmr_kcal >= 500 AND bmr_kcal <= 6000",
            name="bmr_kcal_range",
        ),
        CheckConstraint(
            "activity_tdee_kcal >= 600 AND activity_tdee_kcal <= 10000",
            name="activity_tdee_kcal_range",
        ),
        CheckConstraint(
            "workout_expenditure_kcal >= 0 AND workout_expenditure_kcal <= 6000",
            name="workout_expenditure_kcal_range",
        ),
        CheckConstraint(
            "adaptive_tdee_kcal IS NULL OR (adaptive_tdee_kcal >= 600 AND adaptive_tdee_kcal <= 10000)",
            name="adaptive_tdee_kcal_range",
        ),
        CheckConstraint(
            "effective_tdee_kcal >= 600 AND effective_tdee_kcal <= 10000",
            name="effective_tdee_kcal_range",
        ),
        CheckConstraint(
            "confidence_level IN ('insufficient_data', 'low', 'medium', 'high')",
            name="confidence_level_valid",
        ),
        CheckConstraint(
            "logged_nutrition_days_14d >= 0 AND logged_nutrition_days_14d <= 14",
            name="logged_nutrition_days_14d_range",
        ),
        CheckConstraint(
            "weight_entries_14d >= 0 AND weight_entries_14d <= 14",
            name="weight_entries_14d_range",
        ),
        CheckConstraint(
            "trend_weight_kg IS NULL OR (trend_weight_kg >= 25.0 AND trend_weight_kg <= 350.0)",
            name="trend_weight_kg_range",
        ),
        CheckConstraint(
            "weekly_weight_change_kg IS NULL OR (weekly_weight_change_kg >= -15.0 AND weekly_weight_change_kg <= 15.0)",
            name="weekly_weight_change_kg_range",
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
    estimate_date: Mapped[date] = mapped_column(Date, nullable=False)
    bmr_kcal: Mapped[int] = mapped_column(Integer, nullable=False)
    activity_tdee_kcal: Mapped[int] = mapped_column(Integer, nullable=False)
    workout_expenditure_kcal: Mapped[int] = mapped_column(
        Integer,
        default=0,
        server_default=text("0"),
        nullable=False,
    )
    adaptive_tdee_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    effective_tdee_kcal: Mapped[int] = mapped_column(Integer, nullable=False)

    confidence_level: Mapped[str] = mapped_column(
        String(24),
        default="insufficient_data",
        server_default=text("'insufficient_data'"),
        nullable=False,
    )
    logged_nutrition_days_14d: Mapped[int] = mapped_column(
        Integer,
        default=0,
        server_default=text("0"),
        nullable=False,
    )
    weight_entries_14d: Mapped[int] = mapped_column(
        Integer,
        default=0,
        server_default=text("0"),
        nullable=False,
    )
    trend_weight_kg: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)
    weekly_weight_change_kg: Mapped[Decimal | None] = mapped_column(Numeric(5, 2), nullable=True)

    user: Mapped[UserProfile] = relationship(back_populates="energy_estimates")
    recommendations: Mapped[list[CalorieTargetRecommendation]] = relationship(
        back_populates="energy_estimate",
        cascade="all, delete-orphan",
        passive_deletes=True,
        overlaps="calorie_target_recommendations,user",
    )


class CalorieTargetRecommendation(Base, TimestampMixin):
    """Explainable calorie target adjustment requiring explicit user acceptance or dismissal."""

    __tablename__ = "calorie_target_recommendations"
    __table_args__ = (
        ForeignKeyConstraint(
            ["energy_estimate_id", "user_id"],
            ["energy_estimates.id", "energy_estimates.user_id"],
            ondelete="CASCADE",
            name="fk_calorie_target_recommendations_estimate_user",
        ),
        UniqueConstraint(
            "user_id",
            "recommendation_signature",
            name="uq_calorie_target_recommendations_user_signature",
        ),
        CheckConstraint(
            "current_calorie_target_kcal >= 800 AND current_calorie_target_kcal <= 10000",
            name="current_calorie_target_range",
        ),
        CheckConstraint(
            "recommended_calorie_target_kcal >= 800 AND recommended_calorie_target_kcal <= 10000",
            name="recommended_calorie_target_range",
        ),
        CheckConstraint(
            "delta_kcal >= -3000 AND delta_kcal <= 3000",
            name="delta_kcal_range",
        ),
        CheckConstraint(
            "recommended_protein_grams IS NULL OR (recommended_protein_grams >= 0 AND recommended_protein_grams <= 600)",
            name="recommended_protein_grams_range",
        ),
        CheckConstraint(
            "recommended_carbs_grams IS NULL OR (recommended_carbs_grams >= 0 AND recommended_carbs_grams <= 1500)",
            name="recommended_carbs_grams_range",
        ),
        CheckConstraint(
            "recommended_fat_grams IS NULL OR (recommended_fat_grams >= 0 AND recommended_fat_grams <= 500)",
            name="recommended_fat_grams_range",
        ),
        CheckConstraint(
            "confidence_level IN ('insufficient_data', 'low', 'medium', 'high')",
            name="confidence_level_valid",
        ),
        CheckConstraint(
            "status IN ('pending', 'accepted', 'dismissed', 'superseded')",
            name="status_valid",
        ),
        CheckConstraint(
            "(status = 'pending' AND responded_at IS NULL) OR "
            "(status != 'pending' AND responded_at IS NOT NULL)",
            name="responded_at_matches_status",
        ),
        CheckConstraint(
            "delta_kcal = recommended_calorie_target_kcal - current_calorie_target_kcal",
            name="delta_matches_targets",
        ),
        Index(
            "ix_calorie_target_recommendations_user_status_date",
            "user_id",
            "status",
            "generated_for_date",
        ),
        Index(
            "ix_calorie_target_recommendations_energy_estimate_id",
            "energy_estimate_id",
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
    energy_estimate_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid(as_uuid=True),
        nullable=True,
    )
    recommendation_signature: Mapped[str] = mapped_column(String(128), nullable=False)
    generated_for_date: Mapped[date] = mapped_column(Date, nullable=False)

    current_calorie_target_kcal: Mapped[int] = mapped_column(Integer, nullable=False)
    recommended_calorie_target_kcal: Mapped[int] = mapped_column(Integer, nullable=False)
    delta_kcal: Mapped[int] = mapped_column(Integer, nullable=False)

    recommended_protein_grams: Mapped[int | None] = mapped_column(Integer, nullable=True)
    recommended_carbs_grams: Mapped[int | None] = mapped_column(Integer, nullable=True)
    recommended_fat_grams: Mapped[int | None] = mapped_column(Integer, nullable=True)

    confidence_level: Mapped[str] = mapped_column(String(24), nullable=False)
    rationale_code: Mapped[str] = mapped_column(String(64), nullable=False)
    status: Mapped[str] = mapped_column(
        String(20),
        default="pending",
        server_default=text("'pending'"),
        nullable=False,
    )
    responded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    user: Mapped[UserProfile] = relationship(
        back_populates="calorie_target_recommendations",
        overlaps="energy_estimate,recommendations",
    )
    energy_estimate: Mapped[EnergyEstimate | None] = relationship(
        back_populates="recommendations",
        foreign_keys=[energy_estimate_id, user_id],
        overlaps="calorie_target_recommendations,user",
    )


class EnergyCalculationSnapshot(Base):
    """Immutable audit snapshot of energy calculations, inputs, and parameter versions (Append-only)."""

    __tablename__ = "energy_calculation_snapshots"
    __table_args__ = (
        CheckConstraint(
            sql_in("calculation_status", SNAPSHOT_CALCULATION_STATUSES),
            name="ck_snapshot_calculation_status",
        ),
        CheckConstraint(
            sql_in("confidence_level", SNAPSHOT_CONFIDENCE_LEVELS),
            name="ck_snapshot_confidence_level",
        ),
        CheckConstraint(
            "output_bmr_kcal IS NULL OR (output_bmr_kcal >= 500 AND output_bmr_kcal <= 6000)",
            name="ck_snapshot_bmr_range",
        ),
        CheckConstraint(
            "output_activity_tdee_kcal IS NULL OR (output_activity_tdee_kcal >= 600 AND output_activity_tdee_kcal <= 10000)",
            name="ck_snapshot_activity_tdee_range",
        ),
        CheckConstraint(
            "output_effective_tdee_kcal IS NULL OR (output_effective_tdee_kcal >= 600 AND output_effective_tdee_kcal <= 10000)",
            name="ck_snapshot_effective_tdee_range",
        ),
        CheckConstraint(
            "uncertainty_min_kcal IS NULL OR (uncertainty_min_kcal >= 0 AND uncertainty_min_kcal <= 2000)",
            name="ck_snapshot_uncertainty_min_range",
        ),
        CheckConstraint(
            "uncertainty_max_kcal IS NULL OR (uncertainty_max_kcal >= 0 AND uncertainty_max_kcal <= 2000)",
            name="ck_snapshot_uncertainty_max_range",
        ),
        Index("ix_energy_calculation_snapshots_user_time", "user_id", "snapshot_timestamp"),
        Index("ix_energy_calculation_snapshots_user_date", "user_id", "estimate_date"),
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
    snapshot_timestamp: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
    )
    estimate_date: Mapped[date] = mapped_column(Date, nullable=False)
    calculation_version: Mapped[str] = mapped_column(String(32), nullable=False)
    activity_model_version: Mapped[str] = mapped_column(String(32), nullable=False)
    parameter_versions: Mapped[str] = mapped_column(String(128), nullable=False)
    calculation_status: Mapped[str] = mapped_column(String(32), nullable=False)
    formula_name: Mapped[str] = mapped_column(String(64), nullable=False)
    confidence_level: Mapped[str] = mapped_column(String(24), nullable=False)

    input_demographics: Mapped[dict[str, Any]] = mapped_column(JSON, nullable=False)
    input_activity: Mapped[dict[str, Any]] = mapped_column(JSON, nullable=False)
    input_nutrition: Mapped[dict[str, Any]] = mapped_column(JSON, nullable=False)
    input_weight_evidence: Mapped[dict[str, Any]] = mapped_column(JSON, nullable=False)
    input_wearable_evidence: Mapped[dict[str, Any]] = mapped_column(JSON, nullable=False)

    output_bmr_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    output_activity_tdee_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    output_adaptive_tdee_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    output_effective_tdee_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    uncertainty_min_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    uncertainty_max_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    evidence_window_days: Mapped[int] = mapped_column(
        Integer,
        default=30,
        server_default=text("30"),
        nullable=False,
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=utc_now,
        server_default=text("timezone('utc', now())"),
        nullable=False,
    )

    user: Mapped[UserProfile] = relationship(
        back_populates="energy_calculation_snapshots",
    )
