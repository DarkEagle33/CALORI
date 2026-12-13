"""SQLAlchemy 2.0 ORM models for UserActivityProfile, UserActivityProfileSport, and DailyActivityLog."""

from __future__ import annotations

import uuid
from datetime import date, datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import (
    CheckConstraint,
    Date,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    Numeric,
    SmallInteger,
    String,
    UniqueConstraint,
    Uuid,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin
from app.models.domain_values import (
    ACTIVITY_CATEGORIES,
    ACTIVITY_SOURCES,
    DEDUP_RULES,
    DEDUP_STATUSES,
    DEFAULT_ACTIVITY_SOURCE,
    DEFAULT_DEDUP_STATUS,
    DEFAULT_LIFESTYLE_ACTIVITY_LEVEL,
    DEFAULT_SPORTS_EXPERIENCE_LEVEL,
    LIFESTYLE_ACTIVITY_LEVELS,
    SPORTS_EXPERIENCE_LEVELS,
    SPORT_CODES,
    sql_in,
)

if TYPE_CHECKING:
    from app.models.user_profile import UserProfile
    from app.models.workout import WorkoutSession

PHASE_2_6_ACTIVITY_TABLES: tuple[str, ...] = (
    "user_activity_profiles",
    "user_activity_profile_sports",
    "daily_activity_logs",
)


class UserActivityProfile(Base, TimestampMixin):
    """Weekly planned baseline activity profile (1:1 with UserProfile)."""

    __tablename__ = "user_activity_profiles"
    __table_args__ = (
        UniqueConstraint("user_id", name="uq_user_activity_profiles_user_id"),
        UniqueConstraint("id", "user_id", name="uq_user_activity_profiles_id_user"),
        CheckConstraint(
            sql_in("lifestyle_activity_level", LIFESTYLE_ACTIVITY_LEVELS),
            name="lifestyle_valid",
        ),
        CheckConstraint(
            sql_in("sports_experience_level", SPORTS_EXPERIENCE_LEVELS),
            name="experience_valid",
        ),
        CheckConstraint(
            "resistance_days_per_week >= 0 AND resistance_days_per_week <= 7",
            name="resistance_days_range",
        ),
        CheckConstraint(
            "(resistance_days_per_week = 0 AND resistance_minutes_per_session IS NULL) OR "
            "(resistance_days_per_week > 0 AND resistance_minutes_per_session >= 15 AND resistance_minutes_per_session <= 240)",
            name="resistance_minutes_valid",
        ),
        CheckConstraint(
            "cardio_sessions_per_week >= 0 AND cardio_sessions_per_week <= 14",
            name="cardio_sessions_range",
        ),
        CheckConstraint(
            "(cardio_sessions_per_week = 0 AND cardio_minutes_per_session IS NULL) OR "
            "(cardio_sessions_per_week > 0 AND cardio_minutes_per_session >= 5 AND cardio_minutes_per_session <= 240)",
            name="cardio_minutes_valid",
        ),
        CheckConstraint(
            "walking_days_per_week >= 0 AND walking_days_per_week <= 7",
            name="walking_days_range",
        ),
        CheckConstraint(
            "(walking_days_per_week = 0 AND walking_minutes_per_walking_day IS NULL) OR "
            "(walking_days_per_week > 0 AND walking_minutes_per_walking_day >= 5 AND walking_minutes_per_walking_day <= 240)",
            name="walking_minutes_valid",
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
    lifestyle_activity_level: Mapped[str] = mapped_column(
        String(24),
        default=DEFAULT_LIFESTYLE_ACTIVITY_LEVEL,
        server_default=text(f"'{DEFAULT_LIFESTYLE_ACTIVITY_LEVEL}'"),
        nullable=False,
    )
    sports_experience_level: Mapped[str] = mapped_column(
        String(16),
        default=DEFAULT_SPORTS_EXPERIENCE_LEVEL,
        server_default=text(f"'{DEFAULT_SPORTS_EXPERIENCE_LEVEL}'"),
        nullable=False,
    )
    resistance_days_per_week: Mapped[int] = mapped_column(
        SmallInteger,
        default=0,
        server_default=text("0"),
        nullable=False,
    )
    resistance_minutes_per_session: Mapped[int | None] = mapped_column(
        SmallInteger,
        nullable=True,
    )
    cardio_sessions_per_week: Mapped[int] = mapped_column(
        SmallInteger,
        default=0,
        server_default=text("0"),
        nullable=False,
    )
    cardio_minutes_per_session: Mapped[int | None] = mapped_column(
        SmallInteger,
        nullable=True,
    )
    walking_days_per_week: Mapped[int] = mapped_column(
        SmallInteger,
        default=0,
        server_default=text("0"),
        nullable=False,
    )
    walking_minutes_per_walking_day: Mapped[int | None] = mapped_column(
        SmallInteger,
        nullable=True,
    )

    user: Mapped[UserProfile] = relationship(back_populates="activity_profile")
    other_sports: Mapped[list[UserActivityProfileSport]] = relationship(
        back_populates="activity_profile",
        cascade="all, delete-orphan",
        passive_deletes=True,
        order_by="UserActivityProfileSport.created_at",
    )


class UserActivityProfileSport(Base, TimestampMixin):
    """Individual sport entry belonging to a user's weekly activity profile."""

    __tablename__ = "user_activity_profile_sports"
    __table_args__ = (
        ForeignKeyConstraint(
            ["activity_profile_id", "user_id"],
            ["user_activity_profiles.id", "user_activity_profiles.user_id"],
            ondelete="CASCADE",
            name="fk_user_activity_profile_sports_profile_user",
        ),
        CheckConstraint(
            sql_in("sport_code", SPORT_CODES),
            name="sport_code_valid",
        ),
        CheckConstraint(
            "(sport_code = 'other' AND custom_label IS NOT NULL AND length(trim(custom_label)) >= 1 AND length(custom_label) <= 60) OR "
            "(sport_code <> 'other' AND custom_label IS NULL)",
            name="custom_label_valid",
        ),
        CheckConstraint(
            "sessions_per_week >= 1 AND sessions_per_week <= 14",
            name="sessions_range",
        ),
        CheckConstraint(
            "minutes_per_session >= 5 AND minutes_per_session <= 240",
            name="minutes_range",
        ),
        Index("ix_user_activity_profile_sports_user_id", "user_id"),
        Index(
            "uq_user_activity_profile_sports_catalog_sport",
            "activity_profile_id",
            "sport_code",
            unique=True,
            sqlite_where=text("sport_code <> 'other'"),
            postgresql_where=text("sport_code <> 'other'"),
        ),
        Index(
            "uq_user_activity_profile_sports_other_label_ci",
            "activity_profile_id",
            text("lower(trim(custom_label))"),
            unique=True,
            sqlite_where=text("sport_code = 'other'"),
            postgresql_where=text("sport_code = 'other'"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    activity_profile_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        nullable=False,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    sport_code: Mapped[str] = mapped_column(String(32), nullable=False)
    custom_label: Mapped[str | None] = mapped_column(String(60), nullable=True)
    sessions_per_week: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    minutes_per_session: Mapped[int] = mapped_column(SmallInteger, nullable=False)

    activity_profile: Mapped[UserActivityProfile] = relationship(
        back_populates="other_sports",
        foreign_keys=[activity_profile_id],
    )
    user: Mapped[UserProfile] = relationship(
        back_populates="activity_profile_sports",
        foreign_keys=[user_id],
        overlaps="activity_profile,other_sports",
    )


class DailyActivityLog(Base, TimestampMixin):
    """Completed daily activity log entry across manual, CALORI workout, and wearable sources."""

    __tablename__ = "daily_activity_logs"
    __table_args__ = (
        UniqueConstraint("id", "user_id", name="uq_daily_activity_logs_id_user"),
        ForeignKeyConstraint(
            ["workout_session_id", "user_id"],
            ["workout_sessions.id", "workout_sessions.user_id"],
            ondelete="CASCADE",
            name="fk_daily_activity_logs_workout_session_user",
        ),
        ForeignKeyConstraint(
            ["duplicate_of_id", "user_id"],
            ["daily_activity_logs.id", "daily_activity_logs.user_id"],
            ondelete="NO ACTION",
            name="fk_daily_activity_logs_duplicate_of_user",
        ),
        CheckConstraint(
            sql_in("activity_category", ACTIVITY_CATEGORIES),
            name="category_valid",
        ),
        CheckConstraint(
            f"sport_code IS NULL OR {sql_in('sport_code', SPORT_CODES)}",
            name="sport_code_valid",
        ),
        CheckConstraint(
            "length(trim(activity_label)) >= 1",
            name="label_nonempty",
        ),
        CheckConstraint(
            "duration_minutes > 0",
            name="duration_positive",
        ),
        CheckConstraint(
            "(started_at IS NULL AND ended_at IS NULL) OR "
            "(started_at IS NOT NULL AND ended_at IS NOT NULL AND ended_at > started_at)",
            name="timestamps_consistent",
        ),
        CheckConstraint(
            "gross_energy_kcal IS NULL OR gross_energy_kcal >= 0",
            name="gross_energy_nonneg",
        ),
        CheckConstraint(
            sql_in("source", ACTIVITY_SOURCES),
            name="source_valid",
        ),
        CheckConstraint(
            "(source IN ('apple_health', 'health_connect') AND external_sync_id IS NOT NULL AND length(trim(external_sync_id)) >= 1) OR "
            "(source NOT IN ('apple_health', 'health_connect') AND external_sync_id IS NULL)",
            name="external_sync_id_consistent",
        ),
        CheckConstraint(
            "(source = 'calori_workout' AND workout_session_id IS NOT NULL) OR "
            "(source <> 'calori_workout' AND workout_session_id IS NULL)",
            name="workout_session_consistent",
        ),
        CheckConstraint(
            sql_in("dedup_status", DEDUP_STATUSES),
            name="dedup_status_valid",
        ),
        CheckConstraint(
            "(dedup_status = 'duplicate' AND duplicate_of_id IS NOT NULL AND duplicate_of_id <> id) OR "
            "(dedup_status <> 'duplicate' AND duplicate_of_id IS NULL)",
            name="duplicate_of_consistent",
        ),
        CheckConstraint(
            f"dedup_rule IS NULL OR {sql_in('dedup_rule', DEDUP_RULES)}",
            name="dedup_rule_valid",
        ),
        Index("ix_daily_activity_logs_user_date", "user_id", "log_date"),
        Index(
            "uq_daily_activity_logs_external_sync",
            "user_id",
            "source",
            "external_sync_id",
            unique=True,
            sqlite_where=text("external_sync_id IS NOT NULL"),
            postgresql_where=text("external_sync_id IS NOT NULL"),
        ),
        Index(
            "uq_daily_activity_logs_workout_session",
            "workout_session_id",
            unique=True,
            sqlite_where=text("workout_session_id IS NOT NULL"),
            postgresql_where=text("workout_session_id IS NOT NULL"),
        ),
        Index(
            "ix_daily_activity_logs_duplicate_of",
            "duplicate_of_id",
            sqlite_where=text("duplicate_of_id IS NOT NULL"),
            postgresql_where=text("duplicate_of_id IS NOT NULL"),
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
    activity_category: Mapped[str] = mapped_column(String(16), nullable=False)
    sport_code: Mapped[str | None] = mapped_column(String(32), nullable=True)
    activity_label: Mapped[str] = mapped_column(String(128), nullable=False)
    duration_minutes: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    started_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    gross_energy_kcal: Mapped[Decimal | None] = mapped_column(Numeric(7, 2), nullable=True)
    source: Mapped[str] = mapped_column(
        String(24),
        default=DEFAULT_ACTIVITY_SOURCE,
        server_default=text(f"'{DEFAULT_ACTIVITY_SOURCE}'"),
        nullable=False,
    )
    external_sync_id: Mapped[str | None] = mapped_column(String(256), nullable=True)
    external_origin: Mapped[str | None] = mapped_column(String(255), nullable=True)
    workout_session_id: Mapped[uuid.UUID | None] = mapped_column(Uuid(as_uuid=True), nullable=True)
    dedup_status: Mapped[str] = mapped_column(
        String(16),
        default=DEFAULT_DEDUP_STATUS,
        server_default=text(f"'{DEFAULT_DEDUP_STATUS}'"),
        nullable=False,
    )
    duplicate_of_id: Mapped[uuid.UUID | None] = mapped_column(Uuid(as_uuid=True), nullable=True)
    dedup_rule: Mapped[str | None] = mapped_column(String(24), nullable=True)
    dedup_decided_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    source_deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    user: Mapped[UserProfile] = relationship(
        back_populates="daily_activity_logs",
        foreign_keys=[user_id],
    )
