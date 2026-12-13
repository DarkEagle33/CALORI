"""SQLAlchemy 2.0 ORM models for AI Conversations, UserSettings, and UserSubscription."""

from __future__ import annotations

import uuid
from datetime import datetime
from typing import TYPE_CHECKING, Any

from sqlalchemy import (
    JSON,
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Index,
    Integer,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, CreatedAtMixin, TimestampMixin
from app.models.domain_values import (
    AI_PROVIDERS,
    DEFAULT_AI_PROVIDER,
    DEFAULT_KIBO_PERSONALITY,
    DEFAULT_THEME_MODE,
    DEFAULT_THEME_PALETTE,
    KIBO_PERSONALITIES,
    LANGUAGE_CODES,
    THEME_MODES,
    THEME_PALETTES,
    sql_in,
)

if TYPE_CHECKING:
    from app.models.user_profile import UserProfile


class AIConversation(Base, TimestampMixin):
    """Per-user AI coaching and Kibo companion conversation container."""

    __tablename__ = "ai_conversations"
    __table_args__ = (
        UniqueConstraint("id", "user_id", name="uq_ai_conversations_id_user"),
        CheckConstraint(
            "context_type IN ('general_coach', 'nutrition_coach', 'workout_coach', 'analytics_review', 'kibo_companion')",
            name="context_type_valid",
        ),
        Index("ix_ai_conversations_user_last_message_at", "user_id", "last_message_at"),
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
    context_type: Mapped[str] = mapped_column(
        String(32),
        default="general_coach",
        server_default=text("'general_coach'"),
        nullable=False,
    )
    title: Mapped[str | None] = mapped_column(String(120), nullable=True)
    provider_name: Mapped[str] = mapped_column(String(64), nullable=False)
    model_name: Mapped[str | None] = mapped_column(String(80), nullable=True)
    is_archived: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )
    last_message_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )

    user: Mapped[UserProfile] = relationship(back_populates="ai_conversations")
    messages: Mapped[list[AIConversationMessage]] = relationship(
        back_populates="conversation",
        cascade="all, delete-orphan",
        passive_deletes=True,
        order_by="AIConversationMessage.created_at",
        overlaps="ai_conversation_messages,user",
    )


class AIConversationMessage(Base, CreatedAtMixin):
    """Individual message in an AIConversation with role/origin spoofing protection."""

    __tablename__ = "ai_conversation_messages"
    __table_args__ = (
        ForeignKeyConstraint(
            ["conversation_id", "user_id"],
            ["ai_conversations.id", "ai_conversations.user_id"],
            ondelete="CASCADE",
            name="fk_ai_conversation_messages_conversation_user",
        ),
        CheckConstraint(
            "role IN ('system', 'user', 'assistant', 'tool')",
            name="role_valid",
        ),
        CheckConstraint(
            "author_origin IN ('client_user', 'backend_system', 'ai_provider')",
            name="author_origin_valid",
        ),
        CheckConstraint(
            "(author_origin = 'client_user' AND role = 'user') OR "
            "(author_origin IN ('backend_system', 'ai_provider') AND role IN ('system', 'assistant', 'tool'))",
            name="role_matches_author_origin",
        ),
        CheckConstraint(
            "token_count IS NULL OR token_count >= 0",
            name="token_count_non_negative",
        ),
        CheckConstraint(
            "latency_ms IS NULL OR latency_ms >= 0",
            name="latency_ms_non_negative",
        ),
        Index(
            "ix_ai_conversation_messages_conversation_created_at",
            "conversation_id",
            "created_at",
        ),
        Index("ix_ai_conversation_messages_user_id", "user_id"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    conversation_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        nullable=False,
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True),
        ForeignKey("user_profiles.id", ondelete="CASCADE"),
        nullable=False,
    )
    role: Mapped[str] = mapped_column(String(20), nullable=False)
    author_origin: Mapped[str] = mapped_column(
        String(24),
        default="client_user",
        server_default=text("'client_user'"),
        nullable=False,
    )
    content: Mapped[str] = mapped_column(Text, nullable=False)
    token_count: Mapped[int | None] = mapped_column(Integer, nullable=True)
    latency_ms: Mapped[int | None] = mapped_column(Integer, nullable=True)
    metadata_json: Mapped[dict[str, Any] | None] = mapped_column(JSON, nullable=True)

    user: Mapped[UserProfile] = relationship(
        back_populates="ai_conversation_messages",
        overlaps="conversation,messages",
    )
    conversation: Mapped[AIConversation] = relationship(
        back_populates="messages",
        foreign_keys=[conversation_id, user_id],
        overlaps="ai_conversation_messages,user",
    )


class UserSettings(Base, TimestampMixin):
    """Per-user application, Kibo companion, workout timer, and AI provider preferences."""

    __tablename__ = "user_settings"
    __table_args__ = (
        UniqueConstraint("user_id", name="uq_user_settings_user_id"),
        CheckConstraint(
            sql_in("theme_palette", THEME_PALETTES),
            name="theme_palette_valid",
        ),
        CheckConstraint(
            sql_in("theme_mode", THEME_MODES),
            name="theme_mode_valid",
        ),
        CheckConstraint(
            sql_in("language_code", LANGUAGE_CODES),
            name="language_code_valid",
        ),
        CheckConstraint(
            sql_in("kibo_prompt_style", KIBO_PERSONALITIES),
            name="kibo_prompt_style_valid",
        ),
        CheckConstraint(
            "workout_default_rest_seconds >= 0 AND workout_default_rest_seconds <= 900",
            name="workout_default_rest_seconds_range",
        ),
        CheckConstraint(
            sql_in("ai_provider_mode", AI_PROVIDERS),
            name="ai_provider_mode_valid",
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
    theme_palette: Mapped[str] = mapped_column(
        String(24),
        default=DEFAULT_THEME_PALETTE,
        server_default=text(f"'{DEFAULT_THEME_PALETTE}'"),
        nullable=False,
    )
    theme_mode: Mapped[str] = mapped_column(
        String(16),
        default=DEFAULT_THEME_MODE,
        server_default=text(f"'{DEFAULT_THEME_MODE}'"),
        nullable=False,
    )
    language_code: Mapped[str] = mapped_column(
        String(5),
        default="en",
        server_default=text("'en'"),
        nullable=False,
    )

    # Kibo companion preferences
    kibo_visible: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )
    kibo_contextual_tips_enabled: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )
    kibo_celebrations_enabled: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )
    kibo_prompt_style: Mapped[str] = mapped_column(
        String(24),
        default=DEFAULT_KIBO_PERSONALITY,
        server_default=text(f"'{DEFAULT_KIBO_PERSONALITY}'"),
        nullable=False,
    )

    # Workout & notification preferences
    workout_rest_timer_sound_enabled: Mapped[bool] = mapped_column(
        Boolean,
        default=True,
        server_default=text("true"),
        nullable=False,
    )
    workout_default_rest_seconds: Mapped[int] = mapped_column(
        Integer,
        default=90,
        server_default=text("90"),
        nullable=False,
    )
    hydration_reminders_enabled: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )
    meal_logging_reminders_enabled: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )

    # Selected AI provider (Flutter AiProviderType storageKey). Never stores raw API secrets.
    ai_provider_mode: Mapped[str] = mapped_column(
        String(32),
        default=DEFAULT_AI_PROVIDER,
        server_default=text(f"'{DEFAULT_AI_PROVIDER}'"),
        nullable=False,
    )
    ai_byok_key_configured: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )

    # KVKK Art. 9 explicit opt-in consent for sending sanitized meal photos to external AI vision providers
    ai_vision_consent_granted: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )
    ai_vision_consent_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
    ai_vision_consent_version: Mapped[str | None] = mapped_column(
        String(32),
        nullable=True,
    )

    user: Mapped[UserProfile] = relationship(back_populates="user_settings")


class UserSubscription(Base, TimestampMixin):
    """Per-user subscription entitlement and AI quota record (server/service-role managed)."""

    __tablename__ = "user_subscriptions"
    __table_args__ = (
        UniqueConstraint("user_id", name="uq_user_subscriptions_user_id"),
        CheckConstraint(
            "plan_tier IN ('free', 'plus', 'pro')",
            name="plan_tier_valid",
        ),
        CheckConstraint(
            "status IN ('active', 'trialing', 'past_due', 'cancelled', 'expired')",
            name="status_valid",
        ),
        CheckConstraint(
            "billing_provider IN ('none', 'app_store', 'play_store', 'stripe', 'manual_grant')",
            name="billing_provider_valid",
        ),
        CheckConstraint(
            "ai_daily_request_quota >= 0 AND ai_daily_request_quota <= 100000",
            name="ai_daily_request_quota_range",
        ),
        CheckConstraint(
            "current_period_start IS NULL OR current_period_end IS NULL "
            "OR current_period_end >= current_period_start",
            name="period_end_after_start",
        ),
        UniqueConstraint(
            "billing_provider",
            "external_subscription_id",
            name="uq_user_subscriptions_provider_external_id",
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
    plan_tier: Mapped[str] = mapped_column(
        String(20),
        default="free",
        server_default=text("'free'"),
        nullable=False,
    )
    status: Mapped[str] = mapped_column(
        String(20),
        default="active",
        server_default=text("'active'"),
        nullable=False,
    )
    billing_provider: Mapped[str] = mapped_column(
        String(24),
        default="none",
        server_default=text("'none'"),
        nullable=False,
    )
    external_subscription_id: Mapped[str | None] = mapped_column(String(128), nullable=True)
    current_period_start: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
    current_period_end: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
    cancel_at_period_end: Mapped[bool] = mapped_column(
        Boolean,
        default=False,
        server_default=text("false"),
        nullable=False,
    )
    ai_daily_request_quota: Mapped[int] = mapped_column(
        Integer,
        default=10,
        server_default=text("10"),
        nullable=False,
    )

    user: Mapped[UserProfile] = relationship(back_populates="user_subscription")
