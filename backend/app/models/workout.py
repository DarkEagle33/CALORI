"""SQLAlchemy 2.0 ORM models for Workout: Exercise, WorkoutSession, WorkoutSessionExercise, WorkoutSet."""

from __future__ import annotations

import uuid
from datetime import datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import (
    JSON,
    Boolean,
    CheckConstraint,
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
from app.models.domain_values import EXERCISE_CATEGORIES, sql_in

if TYPE_CHECKING:
    from app.models.user_profile import UserProfile


class Exercise(Base, TimestampMixin):
    """Canonical localized exercise catalog definition."""

    __tablename__ = "exercises"
    __table_args__ = (
        UniqueConstraint("code", name="uq_exercises_code"),
        CheckConstraint(
            "primary_muscle_group IN ('chest', 'back', 'shoulders', 'biceps', 'triceps', 'legs', 'glutes', 'core', 'full_body', 'cardio')",
            name="primary_muscle_group_valid",
        ),
        CheckConstraint(
            "equipment IN ('barbell', 'dumbbell', 'machine', 'cable', 'bodyweight', 'kettlebell', 'resistance_band', 'cardio_machine', 'other')",
            name="equipment_valid",
        ),
        CheckConstraint(
            sql_in("category", EXERCISE_CATEGORIES),
            name="category_valid",
        ),
        Index("ix_exercises_primary_muscle_group", "primary_muscle_group"),
        Index("ix_exercises_equipment", "equipment"),
        Index("ix_exercises_created_by_user", "created_by_user_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    code: Mapped[str | None] = mapped_column(String(80), nullable=True)
    name_en: Mapped[str] = mapped_column(String(160), nullable=False)
    name_tr: Mapped[str] = mapped_column(String(160), nullable=False)
    primary_muscle_group: Mapped[str] = mapped_column(String(32), nullable=False)
    secondary_muscle_groups_json: Mapped[list[str] | None] = mapped_column(JSON, nullable=True)
    equipment: Mapped[str] = mapped_column(String(32), nullable=False)
    category: Mapped[str] = mapped_column(String(32), nullable=False)
    instructions_en: Mapped[str] = mapped_column(Text, nullable=False)
    instructions_tr: Mapped[str] = mapped_column(Text, nullable=False)
    image_asset_path: Mapped[str | None] = mapped_column(String(255), nullable=True)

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
        back_populates="custom_exercises",
    )
    session_exercises: Mapped[list[WorkoutSessionExercise]] = relationship(
        back_populates="exercise",
    )


class WorkoutSession(Base, TimestampMixin):
    """Workout session lifecycle container enforcing at most one in_progress session per user."""

    __tablename__ = "workout_sessions"
    __table_args__ = (
        UniqueConstraint("id", "user_id", name="uq_workout_sessions_id_user"),
        CheckConstraint(
            "status IN ('in_progress', 'completed', 'cancelled')",
            name="status_valid",
        ),
        CheckConstraint(
            "active_duration_seconds >= 0 AND active_duration_seconds <= 86400",
            name="active_duration_seconds_range",
        ),
        CheckConstraint(
            "estimated_calories_burned_kcal IS NULL OR (estimated_calories_burned_kcal >= 0 AND estimated_calories_burned_kcal <= 10000)",
            name="estimated_calories_burned_range",
        ),
        CheckConstraint(
            "(status = 'in_progress' AND completed_at IS NULL AND cancelled_at IS NULL) OR "
            "(status = 'completed' AND completed_at IS NOT NULL AND cancelled_at IS NULL) OR "
            "(status = 'cancelled' AND cancelled_at IS NOT NULL AND completed_at IS NULL)",
            name="lifecycle_timestamps_consistent",
        ),
        CheckConstraint(
            "completed_at IS NULL OR completed_at >= started_at",
            name="completed_after_started",
        ),
        CheckConstraint(
            "cancelled_at IS NULL OR cancelled_at >= started_at",
            name="cancelled_after_started",
        ),
        Index(
            "uq_workout_sessions_one_active_per_user",
            "user_id",
            unique=True,
            postgresql_where=text("status = 'in_progress'"),
            sqlite_where=text("status = 'in_progress'"),
        ),
        Index("ix_workout_sessions_user_started_at", "user_id", "started_at"),
        Index("ix_workout_sessions_user_status", "user_id", "status"),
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
    title: Mapped[str] = mapped_column(String(120), nullable=False)
    status: Mapped[str] = mapped_column(
        String(20),
        default="in_progress",
        server_default=text("'in_progress'"),
        nullable=False,
    )
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    cancelled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    active_duration_seconds: Mapped[int] = mapped_column(
        Integer,
        default=0,
        server_default=text("0"),
        nullable=False,
    )
    estimated_calories_burned_kcal: Mapped[int | None] = mapped_column(Integer, nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    user: Mapped[UserProfile] = relationship(back_populates="workout_sessions")
    session_exercises: Mapped[list[WorkoutSessionExercise]] = relationship(
        back_populates="workout_session",
        cascade="all, delete-orphan",
        passive_deletes=True,
        order_by="WorkoutSessionExercise.order_index",
        lazy="selectin",
        overlaps="workout_session_exercises,user",
    )


class WorkoutSessionExercise(Base, TimestampMixin):
    """Exercise block ordered within a workout session with historical exercise metadata snapshots.

    Snapshot columns are copied at logging time and are independent of later catalog edits
    or deletions; they are not database-immutable. Snapshot columns intentionally have no
    enum CHECK so historical rows stay valid if the catalog vocabulary evolves.
    """

    __tablename__ = "workout_session_exercises"
    __table_args__ = (
        ForeignKeyConstraint(
            ["workout_session_id", "user_id"],
            ["workout_sessions.id", "workout_sessions.user_id"],
            ondelete="CASCADE",
            name="fk_workout_session_exercises_session_user",
        ),
        UniqueConstraint(
            "workout_session_id",
            "order_index",
            name="uq_workout_session_exercises_session_order",
        ),
        UniqueConstraint(
            "id",
            "user_id",
            name="uq_workout_session_exercises_id_user",
        ),
        CheckConstraint(
            "order_index >= 0 AND order_index <= 200",
            name="order_index_range",
        ),
        CheckConstraint(
            "rest_timer_seconds >= 0 AND rest_timer_seconds <= 900",
            name="rest_timer_seconds_range",
        ),
        Index("ix_workout_session_exercises_user_id", "user_id"),
        Index("ix_workout_session_exercises_exercise_id", "exercise_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    workout_session_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        nullable=False,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    exercise_id: Mapped[uuid.UUID | None] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("exercises.id", ondelete="SET NULL"),
        nullable=True,
    )

    # Historical snapshots of exercise metadata at time of workout (not DB-immutable)
    exercise_name_en_snapshot: Mapped[str] = mapped_column(String(160), nullable=False)
    exercise_name_tr_snapshot: Mapped[str] = mapped_column(String(160), nullable=False)
    primary_muscle_group_snapshot: Mapped[str] = mapped_column(String(32), nullable=False)
    equipment_snapshot: Mapped[str] = mapped_column(String(32), nullable=False)

    order_index: Mapped[int] = mapped_column(Integer, nullable=False)
    rest_timer_seconds: Mapped[int] = mapped_column(
        Integer,
        default=90,
        server_default=text("90"),
        nullable=False,
    )
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    user: Mapped[UserProfile] = relationship(
        back_populates="workout_session_exercises",
        overlaps="session_exercises,workout_session",
    )
    workout_session: Mapped[WorkoutSession] = relationship(
        back_populates="session_exercises",
        foreign_keys=[workout_session_id, user_id],
        overlaps="workout_session_exercises,user",
    )
    exercise: Mapped[Exercise | None] = relationship(
        back_populates="session_exercises",
    )
    sets: Mapped[list[WorkoutSet]] = relationship(
        back_populates="session_exercise",
        cascade="all, delete-orphan",
        passive_deletes=True,
        order_by="WorkoutSet.set_number",
        lazy="selectin",
        overlaps="workout_sets,user",
    )


class WorkoutSet(Base, TimestampMixin):
    """Individual resistance or timed set inside a WorkoutSessionExercise."""

    __tablename__ = "workout_sets"
    __table_args__ = (
        ForeignKeyConstraint(
            ["workout_session_exercise_id", "user_id"],
            ["workout_session_exercises.id", "workout_session_exercises.user_id"],
            ondelete="CASCADE",
            name="fk_workout_sets_session_exercise_user",
        ),
        UniqueConstraint(
            "workout_session_exercise_id",
            "set_number",
            name="uq_workout_sets_exercise_set_number",
        ),
        CheckConstraint(
            "set_number >= 1 AND set_number <= 100",
            name="set_number_range",
        ),
        CheckConstraint(
            "set_type IN ('warmup', 'working', 'dropset', 'failure')",
            name="set_type_valid",
        ),
        CheckConstraint(
            "weight_kg IS NULL OR (weight_kg >= 0.0 AND weight_kg <= 1500.0)",
            name="weight_kg_range",
        ),
        CheckConstraint(
            "reps IS NULL OR (reps >= 0 AND reps <= 1000)",
            name="reps_range",
        ),
        CheckConstraint(
            "duration_seconds IS NULL OR (duration_seconds >= 0 AND duration_seconds <= 86400)",
            name="duration_seconds_range",
        ),
        CheckConstraint(
            "rpe IS NULL OR (rpe >= 1.0 AND rpe <= 10.0)",
            name="rpe_range",
        ),
        CheckConstraint(
            "rest_seconds_target IS NULL OR (rest_seconds_target >= 0 AND rest_seconds_target <= 900)",
            name="rest_seconds_target_range",
        ),
        CheckConstraint(
            "(is_completed = true AND completed_at IS NOT NULL) OR "
            "(is_completed = false AND completed_at IS NULL)",
            name="completion_timestamp_consistent",
        ),
        Index("ix_workout_sets_user_id", "user_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    workout_session_exercise_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        nullable=False,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    set_number: Mapped[int] = mapped_column(Integer, nullable=False)
    set_type: Mapped[str] = mapped_column(
        String(20),
        default="working",
        server_default=text("'working'"),
        nullable=False,
    )

    # Optional set metrics — never defaulted to 0 when omitted
    weight_kg: Mapped[Decimal | None] = mapped_column(Numeric(6, 2), nullable=True)
    reps: Mapped[int | None] = mapped_column(Integer, nullable=True)
    duration_seconds: Mapped[int | None] = mapped_column(Integer, nullable=True)
    rpe: Mapped[Decimal | None] = mapped_column(Numeric(3, 1), nullable=True)
    rest_seconds_target: Mapped[int | None] = mapped_column(Integer, nullable=True)

    is_completed: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    user: Mapped[UserProfile] = relationship(
        back_populates="workout_sets",
        overlaps="sets,session_exercise",
    )
    session_exercise: Mapped[WorkoutSessionExercise] = relationship(
        back_populates="sets",
        foreign_keys=[workout_session_exercise_id, user_id],
        overlaps="workout_sets,user",
    )
