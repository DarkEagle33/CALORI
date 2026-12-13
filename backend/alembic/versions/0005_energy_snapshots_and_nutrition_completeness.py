"""Phase 2.2: Energy calculation snapshots and nutrition completeness logging status.

Revision ID: 0005_energy_snapshots_and_nutrition_completeness
Revises: 0004_nullable_fitness_goal_activity_level
Create Date: 2026-11-07 23:00:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "0005_energy_snapshots_and_nutrition_completeness"
down_revision: str | None = "0004_nullable_fitness_goal_activity_level"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"
    is_pg = bind.dialect.name == "postgresql"

    # 1. Add logging_status to nutrition_days
    with op.batch_alter_table("nutrition_days", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.add_column(
            sa.Column(
                "logging_status",
                sa.String(length=24),
                nullable=False,
                server_default="no_records",
            )
        )
        batch_op.create_check_constraint(
            op.f("ck_nutrition_days_logging_status"),
            "logging_status IN ('no_records', 'partial', 'completed', 'confirmed_zero')",
        )

    # Backfill existing days with meal entries to 'partial' for backward compatibility
    op.execute(
        "UPDATE nutrition_days SET logging_status = 'partial' "
        "WHERE id IN (SELECT DISTINCT nutrition_day_id FROM meal_entries)"
    )

    # 2. Create energy_calculation_snapshots table
    op.create_table(
        "energy_calculation_snapshots",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("user_id", sa.Uuid(), sa.ForeignKey("user_profiles.id", ondelete="CASCADE"), nullable=False),
        sa.Column("snapshot_timestamp", sa.DateTime(timezone=True), nullable=False),
        sa.Column("estimate_date", sa.Date(), nullable=False),
        sa.Column("calculation_version", sa.String(length=32), nullable=False),
        sa.Column("activity_model_version", sa.String(length=32), nullable=False),
        sa.Column("parameter_versions", sa.String(length=128), nullable=False),
        sa.Column("calculation_status", sa.String(length=32), nullable=False),
        sa.Column("formula_name", sa.String(length=64), nullable=False),
        sa.Column("confidence_level", sa.String(length=24), nullable=False),
        sa.Column("input_demographics", sa.JSON(), nullable=False),
        sa.Column("input_activity", sa.JSON(), nullable=False),
        sa.Column("input_nutrition", sa.JSON(), nullable=False),
        sa.Column("input_weight_evidence", sa.JSON(), nullable=False),
        sa.Column("input_wearable_evidence", sa.JSON(), nullable=False),
        sa.Column("output_bmr_kcal", sa.Integer(), nullable=True),
        sa.Column("output_activity_tdee_kcal", sa.Integer(), nullable=True),
        sa.Column("output_adaptive_tdee_kcal", sa.Integer(), nullable=True),
        sa.Column("output_effective_tdee_kcal", sa.Integer(), nullable=True),
        sa.Column("uncertainty_min_kcal", sa.Integer(), nullable=True),
        sa.Column("uncertainty_max_kcal", sa.Integer(), nullable=True),
        sa.Column("evidence_window_days", sa.Integer(), server_default="30", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("CURRENT_TIMESTAMP"), nullable=False),
        sa.CheckConstraint(
            "calculation_status IN ('complete', 'partial_ree_only', 'insufficient_demographics', 'insufficient_activity_model', 'insufficient_evidence', 'uncalibrated')",
            name=op.f("ck_snapshot_calculation_status"),
        ),
        sa.CheckConstraint(
            "confidence_level IN ('insufficient_data', 'low', 'medium', 'high')",
            name=op.f("ck_snapshot_confidence_level"),
        ),
        sa.CheckConstraint(
            "output_bmr_kcal IS NULL OR (output_bmr_kcal >= 500 AND output_bmr_kcal <= 6000)",
            name=op.f("ck_snapshot_bmr_range"),
        ),
        sa.CheckConstraint(
            "output_activity_tdee_kcal IS NULL OR (output_activity_tdee_kcal >= 600 AND output_activity_tdee_kcal <= 10000)",
            name=op.f("ck_snapshot_activity_tdee_range"),
        ),
        sa.CheckConstraint(
            "output_effective_tdee_kcal IS NULL OR (output_effective_tdee_kcal >= 600 AND output_effective_tdee_kcal <= 10000)",
            name=op.f("ck_snapshot_effective_tdee_range"),
        ),
        sa.CheckConstraint(
            "uncertainty_min_kcal IS NULL OR (uncertainty_min_kcal >= 0 AND uncertainty_min_kcal <= 2000)",
            name=op.f("ck_snapshot_uncertainty_min_range"),
        ),
        sa.CheckConstraint(
            "uncertainty_max_kcal IS NULL OR (uncertainty_max_kcal >= 0 AND uncertainty_max_kcal <= 2000)",
            name=op.f("ck_snapshot_uncertainty_max_range"),
        ),
    )

    op.create_index(
        "ix_energy_calculation_snapshots_user_time",
        "energy_calculation_snapshots",
        ["user_id", "snapshot_timestamp"],
    )
    op.create_index(
        "ix_energy_calculation_snapshots_user_date",
        "energy_calculation_snapshots",
        ["user_id", "estimate_date"],
    )

    # 3. PostgreSQL-specific RLS & Immutability Triggers
    if is_pg:
        op.execute(
            """
            DO $$
            BEGIN
                ALTER TABLE energy_calculation_snapshots ENABLE ROW LEVEL SECURITY;

                IF EXISTS (
                    SELECT 1 FROM pg_namespace WHERE nspname = 'auth'
                ) AND EXISTS (
                    SELECT 1 FROM pg_roles WHERE rolname = 'authenticated'
                ) THEN
                    CREATE POLICY rls_energy_calculation_snapshots_select_own
                        ON energy_calculation_snapshots FOR SELECT TO authenticated
                        USING (user_id = auth.uid());
                    CREATE POLICY rls_energy_calculation_snapshots_insert_own
                        ON energy_calculation_snapshots FOR INSERT TO authenticated
                        WITH CHECK (user_id = auth.uid());
                END IF;

                CREATE POLICY rls_energy_calculation_snapshots_block_update
                    ON energy_calculation_snapshots FOR UPDATE USING (false);
                CREATE POLICY rls_energy_calculation_snapshots_block_delete
                    ON energy_calculation_snapshots FOR DELETE USING (false);
            END $$;

            CREATE OR REPLACE FUNCTION trg_prevent_energy_snapshot_update()
            RETURNS trigger AS $$
            BEGIN
                RAISE EXCEPTION 'energy_calculation_snapshots is immutable and cannot be updated';
            END;
            $$ LANGUAGE plpgsql;

            DROP TRIGGER IF EXISTS trg_energy_calculation_snapshots_no_update ON energy_calculation_snapshots;
            CREATE TRIGGER trg_energy_calculation_snapshots_no_update
                BEFORE UPDATE ON energy_calculation_snapshots
                FOR EACH ROW
                EXECUTE FUNCTION trg_prevent_energy_snapshot_update();

            CREATE OR REPLACE FUNCTION trg_energy_calculation_snapshots_delete_guard()
            RETURNS trigger AS $$
            BEGIN
                IF EXISTS (SELECT 1 FROM user_profiles WHERE id = OLD.user_id) THEN
                    RAISE EXCEPTION 'Direct deletion of energy_calculation_snapshots is forbidden; rows may only be deleted via account cascade.';
                END IF;
                RETURN OLD;
            END;
            $$ LANGUAGE plpgsql;

            DROP TRIGGER IF EXISTS trg_energy_calculation_snapshots_no_direct_delete ON energy_calculation_snapshots;
            CREATE TRIGGER trg_energy_calculation_snapshots_no_direct_delete
                BEFORE DELETE ON energy_calculation_snapshots
                FOR EACH ROW
                EXECUTE FUNCTION trg_energy_calculation_snapshots_delete_guard();
            """
        )


def downgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"
    is_pg = bind.dialect.name == "postgresql"

    if is_pg:
        op.execute("DROP TRIGGER IF EXISTS trg_energy_calculation_snapshots_no_direct_delete ON energy_calculation_snapshots;")
        op.execute("DROP FUNCTION IF EXISTS trg_energy_calculation_snapshots_delete_guard();")
        op.execute("DROP TRIGGER IF EXISTS trg_energy_calculation_snapshots_no_update ON energy_calculation_snapshots;")
        op.execute("DROP FUNCTION IF EXISTS trg_prevent_energy_snapshot_update();")
        op.execute("DROP POLICY IF EXISTS rls_energy_calculation_snapshots_block_delete ON energy_calculation_snapshots;")
        op.execute("DROP POLICY IF EXISTS rls_energy_calculation_snapshots_block_update ON energy_calculation_snapshots;")
        op.execute("DROP POLICY IF EXISTS rls_energy_calculation_snapshots_insert_own ON energy_calculation_snapshots;")
        op.execute("DROP POLICY IF EXISTS rls_energy_calculation_snapshots_select_own ON energy_calculation_snapshots;")

    op.drop_index("ix_energy_calculation_snapshots_user_date", table_name="energy_calculation_snapshots")
    op.drop_index("ix_energy_calculation_snapshots_user_time", table_name="energy_calculation_snapshots")
    op.drop_table("energy_calculation_snapshots")

    with op.batch_alter_table("nutrition_days", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_nutrition_days_logging_status"), type_="check")
        batch_op.drop_column("logging_status")
