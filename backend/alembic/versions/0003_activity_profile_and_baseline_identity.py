"""Phase 2.6 / Task 06.2.1: Structured Activity Profile, Baseline Measurement Identity, and Muscle-Preservation Strategy.

Revision ID: 0003_activity_profile_and_baseline_identity
Revises: 0002_schema_hardening
Create Date: 2026-11-07 12:35:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "0003_activity_profile_and_baseline_identity"
down_revision: str | None = "0002_schema_hardening"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

_SPORT_CODES_SQL = (
    "'swimming', 'football', 'basketball', 'volleyball', 'tennis', "
    "'badminton', 'running', 'cycling_outdoor', 'cycling_indoor', 'yoga', "
    "'pilates', 'martial_arts', 'dance', 'hiking', 'other'"
)

_RLS_AND_REVOKE_DO_BLOCK = """
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_namespace
        WHERE nspname = 'auth'
    ) AND EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'authenticated'
    ) THEN
        ALTER TABLE user_activity_profiles ENABLE ROW LEVEL SECURITY;
        ALTER TABLE user_activity_profile_sports ENABLE ROW LEVEL SECURITY;
        ALTER TABLE daily_activity_logs ENABLE ROW LEVEL SECURITY;

        CREATE POLICY rls_user_activity_profiles_select_own ON user_activity_profiles
            FOR SELECT TO authenticated USING (user_id = auth.uid());
        CREATE POLICY rls_user_activity_profiles_insert_own ON user_activity_profiles
            FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
        CREATE POLICY rls_user_activity_profiles_update_own ON user_activity_profiles
            FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
        CREATE POLICY rls_user_activity_profiles_delete_own ON user_activity_profiles
            FOR DELETE TO authenticated USING (user_id = auth.uid());

        CREATE POLICY rls_user_activity_profile_sports_select_own ON user_activity_profile_sports
            FOR SELECT TO authenticated USING (user_id = auth.uid());
        CREATE POLICY rls_user_activity_profile_sports_insert_own ON user_activity_profile_sports
            FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
        CREATE POLICY rls_user_activity_profile_sports_update_own ON user_activity_profile_sports
            FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
        CREATE POLICY rls_user_activity_profile_sports_delete_own ON user_activity_profile_sports
            FOR DELETE TO authenticated USING (user_id = auth.uid());

        CREATE POLICY rls_daily_activity_logs_select_own ON daily_activity_logs
            FOR SELECT TO authenticated USING (user_id = auth.uid());
        CREATE POLICY rls_daily_activity_logs_insert_own ON daily_activity_logs
            FOR INSERT TO authenticated
            WITH CHECK (
                user_id = auth.uid()
                AND source = 'manual'
                AND dedup_status = 'primary'
                AND duplicate_of_id IS NULL
                AND dedup_rule IS NULL
                AND dedup_decided_at IS NULL
                AND source_deleted_at IS NULL
            );
        CREATE POLICY rls_daily_activity_logs_update_own ON daily_activity_logs
            FOR UPDATE TO authenticated
            USING (user_id = auth.uid() AND source = 'manual')
            WITH CHECK (
                user_id = auth.uid()
                AND source = 'manual'
                AND dedup_status = 'primary'
                AND duplicate_of_id IS NULL
                AND dedup_rule IS NULL
                AND dedup_decided_at IS NULL
                AND source_deleted_at IS NULL
            );
        CREATE POLICY rls_daily_activity_logs_delete_own ON daily_activity_logs
            FOR DELETE TO authenticated
            USING (user_id = auth.uid() AND source = 'manual');
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'anon'
    ) THEN
        REVOKE ALL ON TABLE
            user_activity_profiles,
            user_activity_profile_sports,
            daily_activity_logs
        FROM anon;
    END IF;
END
$$;
""".strip()


def upgrade() -> None:
    """Apply migration 0003: baseline measurement identity, weight_loss_strategy, and activity tables."""
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    if not is_sqlite:
        op.execute("SET LOCAL lock_timeout = '5s'")
        # Widen alembic_version.version_num from default VARCHAR(32) to VARCHAR(64)
        # so the 43-char revision ID '0003_activity_profile_and_baseline_identity' fits.
        op.execute("ALTER TABLE alembic_version ALTER COLUMN version_num TYPE VARCHAR(64)")

    # -------------------------------------------------------------------------
    # 1. body_measurements: composite unique (id, user_id) + origin column
    # -------------------------------------------------------------------------
    with op.batch_alter_table("body_measurements", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.add_column(
            sa.Column(
                "origin",
                sa.String(length=16),
                server_default=sa.text("'manual'"),
                nullable=False,
            )
        )
        batch_op.create_unique_constraint(
            "uq_body_measurements_id_user",
            ["id", "user_id"],
        )
        batch_op.create_check_constraint(
            op.f("ck_body_measurements_origin_valid"),
            "origin IN ('onboarding', 'manual', 'import')",
        )

    # -------------------------------------------------------------------------
    # 2. user_profiles: initial_measurement_id + composite ownership FK (NO ACTION)
    # -------------------------------------------------------------------------
    with op.batch_alter_table("user_profiles", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.add_column(
            sa.Column(
                "initial_measurement_id",
                sa.Uuid(as_uuid=True),
                nullable=True,
            )
        )
        batch_op.create_foreign_key(
            "fk_user_profiles_initial_measurement_owner",
            "body_measurements",
            ["initial_measurement_id", "id"],
            ["id", "user_id"],
            ondelete="NO ACTION",
        )

    op.create_index(
        "uq_user_profiles_initial_measurement_id",
        "user_profiles",
        ["initial_measurement_id"],
        unique=True,
        sqlite_where=sa.text("initial_measurement_id IS NOT NULL"),
        postgresql_where=sa.text("initial_measurement_id IS NOT NULL"),
    )

    # -------------------------------------------------------------------------
    # 3. fitness_goals: weight_loss_strategy + goal consistency CHECKs
    # -------------------------------------------------------------------------
    with op.batch_alter_table("fitness_goals", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.add_column(
            sa.Column(
                "weight_loss_strategy",
                sa.String(length=32),
                server_default=sa.text("'standard'"),
                nullable=False,
            )
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_weight_loss_strategy_valid"),
            "weight_loss_strategy IN ('standard', 'muscle_preservation')",
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_weight_loss_strategy_goal_consistent"),
            "primary_goal = 'lose_weight' OR weight_loss_strategy = 'standard'",
        )

    # -------------------------------------------------------------------------
    # 4. user_activity_profiles (1:1 weekly planned activity baseline)
    # -------------------------------------------------------------------------
    op.create_table(
        "user_activity_profiles",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column(
            "lifestyle_activity_level",
            sa.String(length=24),
            server_default=sa.text("'mostly_sitting'"),
            nullable=False,
        ),
        sa.Column(
            "sports_experience_level",
            sa.String(length=16),
            server_default=sa.text("'beginner'"),
            nullable=False,
        ),
        sa.Column(
            "resistance_days_per_week",
            sa.SmallInteger(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("resistance_minutes_per_session", sa.SmallInteger(), nullable=True),
        sa.Column(
            "cardio_sessions_per_week",
            sa.SmallInteger(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("cardio_minutes_per_session", sa.SmallInteger(), nullable=True),
        sa.Column(
            "walking_days_per_week",
            sa.SmallInteger(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("walking_minutes_per_walking_day", sa.SmallInteger(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_user_activity_profiles")),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_user_activity_profiles_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.UniqueConstraint("user_id", name="uq_user_activity_profiles_user_id"),
        sa.UniqueConstraint("id", "user_id", name="uq_user_activity_profiles_id_user"),
        sa.CheckConstraint(
            "lifestyle_activity_level IN ('mostly_sitting', 'lightly_active', 'mostly_standing', 'physically_demanding')",
            name=op.f("ck_user_activity_profiles_lifestyle_valid"),
        ),
        sa.CheckConstraint(
            "sports_experience_level IN ('beginner', 'intermediate', 'advanced')",
            name=op.f("ck_user_activity_profiles_experience_valid"),
        ),
        sa.CheckConstraint(
            "resistance_days_per_week >= 0 AND resistance_days_per_week <= 7",
            name=op.f("ck_user_activity_profiles_resistance_days_range"),
        ),
        sa.CheckConstraint(
            "(resistance_days_per_week = 0 AND resistance_minutes_per_session IS NULL) OR "
            "(resistance_days_per_week > 0 AND resistance_minutes_per_session >= 15 AND resistance_minutes_per_session <= 240)",
            name=op.f("ck_user_activity_profiles_resistance_minutes_valid"),
        ),
        sa.CheckConstraint(
            "cardio_sessions_per_week >= 0 AND cardio_sessions_per_week <= 14",
            name=op.f("ck_user_activity_profiles_cardio_sessions_range"),
        ),
        sa.CheckConstraint(
            "(cardio_sessions_per_week = 0 AND cardio_minutes_per_session IS NULL) OR "
            "(cardio_sessions_per_week > 0 AND cardio_minutes_per_session >= 5 AND cardio_minutes_per_session <= 240)",
            name=op.f("ck_user_activity_profiles_cardio_minutes_valid"),
        ),
        sa.CheckConstraint(
            "walking_days_per_week >= 0 AND walking_days_per_week <= 7",
            name=op.f("ck_user_activity_profiles_walking_days_range"),
        ),
        sa.CheckConstraint(
            "(walking_days_per_week = 0 AND walking_minutes_per_walking_day IS NULL) OR "
            "(walking_days_per_week > 0 AND walking_minutes_per_walking_day >= 5 AND walking_minutes_per_walking_day <= 240)",
            name=op.f("ck_user_activity_profiles_walking_minutes_valid"),
        ),
    )

    # -------------------------------------------------------------------------
    # 5. user_activity_profile_sports (1:N child table for other sports)
    # -------------------------------------------------------------------------
    op.create_table(
        "user_activity_profile_sports",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("activity_profile_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("sport_code", sa.String(length=32), nullable=False),
        sa.Column("custom_label", sa.String(length=60), nullable=True),
        sa.Column("sessions_per_week", sa.SmallInteger(), nullable=False),
        sa.Column("minutes_per_session", sa.SmallInteger(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_user_activity_profile_sports")),
        sa.ForeignKeyConstraint(
            ["activity_profile_id", "user_id"],
            ["user_activity_profiles.id", "user_activity_profiles.user_id"],
            name="fk_user_activity_profile_sports_profile_user",
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_user_activity_profile_sports_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.CheckConstraint(
            f"sport_code IN ({_SPORT_CODES_SQL})",
            name=op.f("ck_user_activity_profile_sports_sport_code_valid"),
        ),
        sa.CheckConstraint(
            "(sport_code = 'other' AND custom_label IS NOT NULL AND length(trim(custom_label)) >= 1 AND length(custom_label) <= 60) OR "
            "(sport_code <> 'other' AND custom_label IS NULL)",
            name=op.f("ck_user_activity_profile_sports_custom_label_valid"),
        ),
        sa.CheckConstraint(
            "sessions_per_week >= 1 AND sessions_per_week <= 14",
            name=op.f("ck_user_activity_profile_sports_sessions_range"),
        ),
        sa.CheckConstraint(
            "minutes_per_session >= 5 AND minutes_per_session <= 240",
            name=op.f("ck_user_activity_profile_sports_minutes_range"),
        ),
    )

    op.create_index(
        "ix_user_activity_profile_sports_user_id",
        "user_activity_profile_sports",
        ["user_id"],
    )
    op.create_index(
        "uq_user_activity_profile_sports_catalog_sport",
        "user_activity_profile_sports",
        ["activity_profile_id", "sport_code"],
        unique=True,
        sqlite_where=sa.text("sport_code <> 'other'"),
        postgresql_where=sa.text("sport_code <> 'other'"),
    )
    op.create_index(
        "uq_user_activity_profile_sports_other_label_ci",
        "user_activity_profile_sports",
        ["activity_profile_id", sa.text("lower(trim(custom_label))")],
        unique=True,
        sqlite_where=sa.text("sport_code = 'other'"),
        postgresql_where=sa.text("sport_code = 'other'"),
    )

    # -------------------------------------------------------------------------
    # 6. daily_activity_logs (schema-only in migration 0003)
    # -------------------------------------------------------------------------
    op.create_table(
        "daily_activity_logs",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("log_date", sa.Date(), nullable=False),
        sa.Column("activity_category", sa.String(length=16), nullable=False),
        sa.Column("sport_code", sa.String(length=32), nullable=True),
        sa.Column("activity_label", sa.String(length=128), nullable=False),
        sa.Column("duration_minutes", sa.SmallInteger(), nullable=False),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("ended_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("gross_energy_kcal", sa.Numeric(precision=7, scale=2), nullable=True),
        sa.Column(
            "source",
            sa.String(length=24),
            server_default=sa.text("'manual'"),
            nullable=False,
        ),
        sa.Column("external_sync_id", sa.String(length=256), nullable=True),
        sa.Column("external_origin", sa.String(length=255), nullable=True),
        sa.Column("workout_session_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column(
            "dedup_status",
            sa.String(length=16),
            server_default=sa.text("'primary'"),
            nullable=False,
        ),
        sa.Column("duplicate_of_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column("dedup_rule", sa.String(length=24), nullable=True),
        sa.Column("dedup_decided_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("source_deleted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_daily_activity_logs")),
        sa.UniqueConstraint("id", "user_id", name="uq_daily_activity_logs_id_user"),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_daily_activity_logs_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["workout_session_id", "user_id"],
            ["workout_sessions.id", "workout_sessions.user_id"],
            name="fk_daily_activity_logs_workout_session_user",
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["duplicate_of_id", "user_id"],
            ["daily_activity_logs.id", "daily_activity_logs.user_id"],
            name="fk_daily_activity_logs_duplicate_of_user",
            ondelete="NO ACTION",
        ),
        sa.CheckConstraint(
            "activity_category IN ('resistance', 'cardio', 'walking', 'sport', 'other')",
            name=op.f("ck_daily_activity_logs_category_valid"),
        ),
        sa.CheckConstraint(
            f"sport_code IS NULL OR sport_code IN ({_SPORT_CODES_SQL})",
            name=op.f("ck_daily_activity_logs_sport_code_valid"),
        ),
        sa.CheckConstraint(
            "length(trim(activity_label)) >= 1",
            name=op.f("ck_daily_activity_logs_label_nonempty"),
        ),
        sa.CheckConstraint(
            "duration_minutes > 0",
            name=op.f("ck_daily_activity_logs_duration_positive"),
        ),
        sa.CheckConstraint(
            "(started_at IS NULL AND ended_at IS NULL) OR "
            "(started_at IS NOT NULL AND ended_at IS NOT NULL AND ended_at > started_at)",
            name=op.f("ck_daily_activity_logs_timestamps_consistent"),
        ),
        sa.CheckConstraint(
            "gross_energy_kcal IS NULL OR gross_energy_kcal >= 0",
            name=op.f("ck_daily_activity_logs_gross_energy_nonneg"),
        ),
        sa.CheckConstraint(
            "source IN ('manual', 'calori_workout', 'apple_health', 'health_connect')",
            name=op.f("ck_daily_activity_logs_source_valid"),
        ),
        sa.CheckConstraint(
            "(source IN ('apple_health', 'health_connect') AND external_sync_id IS NOT NULL AND length(trim(external_sync_id)) >= 1) OR "
            "(source NOT IN ('apple_health', 'health_connect') AND external_sync_id IS NULL)",
            name=op.f("ck_daily_activity_logs_external_sync_id_consistent"),
        ),
        sa.CheckConstraint(
            "(source = 'calori_workout' AND workout_session_id IS NOT NULL) OR "
            "(source <> 'calori_workout' AND workout_session_id IS NULL)",
            name=op.f("ck_daily_activity_logs_workout_session_consistent"),
        ),
        sa.CheckConstraint(
            "dedup_status IN ('primary', 'duplicate', 'needs_review')",
            name=op.f("ck_daily_activity_logs_dedup_status_valid"),
        ),
        sa.CheckConstraint(
            "(dedup_status = 'duplicate' AND duplicate_of_id IS NOT NULL AND duplicate_of_id <> id) OR "
            "(dedup_status <> 'duplicate' AND duplicate_of_id IS NULL)",
            name=op.f("ck_daily_activity_logs_duplicate_of_consistent"),
        ),
        sa.CheckConstraint(
            "dedup_rule IS NULL OR dedup_rule IN ('external_id', 'overlap_auto', 'user_confirmed', 'user_rejected')",
            name=op.f("ck_daily_activity_logs_dedup_rule_valid"),
        ),
    )

    op.create_index(
        "ix_daily_activity_logs_user_date",
        "daily_activity_logs",
        ["user_id", "log_date"],
    )
    op.create_index(
        "uq_daily_activity_logs_external_sync",
        "daily_activity_logs",
        ["user_id", "source", "external_sync_id"],
        unique=True,
        sqlite_where=sa.text("external_sync_id IS NOT NULL"),
        postgresql_where=sa.text("external_sync_id IS NOT NULL"),
    )
    op.create_index(
        "uq_daily_activity_logs_workout_session",
        "daily_activity_logs",
        ["workout_session_id"],
        unique=True,
        sqlite_where=sa.text("workout_session_id IS NOT NULL"),
        postgresql_where=sa.text("workout_session_id IS NOT NULL"),
    )
    op.create_index(
        "ix_daily_activity_logs_duplicate_of",
        "daily_activity_logs",
        ["duplicate_of_id"],
        sqlite_where=sa.text("duplicate_of_id IS NOT NULL"),
        postgresql_where=sa.text("duplicate_of_id IS NOT NULL"),
    )

    # -------------------------------------------------------------------------
    # 7. Conditional Supabase PostgreSQL RLS policies & anon REVOKE
    # -------------------------------------------------------------------------
    if not is_sqlite:
        op.execute(_RLS_AND_REVOKE_DO_BLOCK)


def downgrade() -> None:
    """Revert migration 0003 changes in exact reverse dependency order."""
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    if not is_sqlite:
        op.execute("SET LOCAL lock_timeout = '5s'")

    # 1. Drop new tables in child-to-parent order
    op.drop_index("ix_daily_activity_logs_duplicate_of", table_name="daily_activity_logs")
    op.drop_index("uq_daily_activity_logs_workout_session", table_name="daily_activity_logs")
    op.drop_index("uq_daily_activity_logs_external_sync", table_name="daily_activity_logs")
    op.drop_index("ix_daily_activity_logs_user_date", table_name="daily_activity_logs")
    op.drop_table("daily_activity_logs")

    op.drop_index("uq_user_activity_profile_sports_other_label_ci", table_name="user_activity_profile_sports")
    op.drop_index("uq_user_activity_profile_sports_catalog_sport", table_name="user_activity_profile_sports")
    op.drop_index("ix_user_activity_profile_sports_user_id", table_name="user_activity_profile_sports")
    op.drop_table("user_activity_profile_sports")

    op.drop_table("user_activity_profiles")

    # 2. Revert fitness_goals
    with op.batch_alter_table("fitness_goals", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_fitness_goals_weight_loss_strategy_goal_consistent"), type_="check")
        batch_op.drop_constraint(op.f("ck_fitness_goals_weight_loss_strategy_valid"), type_="check")
        batch_op.drop_column("weight_loss_strategy")

    # 3. Revert user_profiles
    op.drop_index("uq_user_profiles_initial_measurement_id", table_name="user_profiles")
    with op.batch_alter_table("user_profiles", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint("fk_user_profiles_initial_measurement_owner", type_="foreignkey")
        batch_op.drop_column("initial_measurement_id")

    # 4. Revert body_measurements
    with op.batch_alter_table("body_measurements", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_body_measurements_origin_valid"), type_="check")
        batch_op.drop_constraint("uq_body_measurements_id_user", type_="unique")
        batch_op.drop_column("origin")
