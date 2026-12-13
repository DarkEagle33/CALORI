"""Phase 3.4.3: Add multi-item AI food analysis items table and support meal_photo source type.

Revision ID: 0007_ai_vision_multi_item_analysis
Revises: 0006_age_not_eligible_status
Create Date: 2026-11-10 16:30:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "0007_ai_vision_multi_item_analysis"
down_revision: str | None = "0006_age_not_eligible_status"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    # 1. Update ai_food_analyses: allow 'meal_photo' in source_type and make single-item macro fields nullable
    if not is_sqlite:
        op.drop_constraint("source_type_valid", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_portion_grams_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_calories_kcal_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_protein_grams_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_carbs_grams_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_fat_grams_range", "ai_food_analyses", type_="check")

        op.alter_column("ai_food_analyses", "recognized_name_en", existing_type=sa.String(160), nullable=True)
        op.alter_column("ai_food_analyses", "recognized_name_tr", existing_type=sa.String(160), nullable=True)
        op.alter_column("ai_food_analyses", "estimated_portion_grams", existing_type=sa.Numeric(6, 2), nullable=True)
        op.alter_column("ai_food_analyses", "estimated_calories_kcal", existing_type=sa.Numeric(6, 2), nullable=True)
        op.alter_column("ai_food_analyses", "estimated_protein_grams", existing_type=sa.Numeric(5, 2), nullable=True)
        op.alter_column("ai_food_analyses", "estimated_carbs_grams", existing_type=sa.Numeric(5, 2), nullable=True)
        op.alter_column("ai_food_analyses", "estimated_fat_grams", existing_type=sa.Numeric(5, 2), nullable=True)

        op.create_check_constraint(
            "source_type_valid",
            "ai_food_analyses",
            "source_type IN ('text_description', 'photo_placeholder', 'barcode', 'voice_note', 'meal_photo')",
        )
        op.create_check_constraint(
            "estimated_portion_grams_range",
            "ai_food_analyses",
            "estimated_portion_grams IS NULL OR (estimated_portion_grams > 0 AND estimated_portion_grams <= 5000.0)",
        )
        op.create_check_constraint(
            "estimated_calories_kcal_range",
            "ai_food_analyses",
            "estimated_calories_kcal IS NULL OR (estimated_calories_kcal >= 0 AND estimated_calories_kcal <= 10000.0)",
        )
        op.create_check_constraint(
            "estimated_protein_grams_range",
            "ai_food_analyses",
            "estimated_protein_grams IS NULL OR (estimated_protein_grams >= 0 AND estimated_protein_grams <= 600.0)",
        )
        op.create_check_constraint(
            "estimated_carbs_grams_range",
            "ai_food_analyses",
            "estimated_carbs_grams IS NULL OR (estimated_carbs_grams >= 0 AND estimated_carbs_grams <= 1000.0)",
        )
        op.create_check_constraint(
            "estimated_fat_grams_range",
            "ai_food_analyses",
            "estimated_fat_grams IS NULL OR (estimated_fat_grams >= 0 AND estimated_fat_grams <= 500.0)",
        )
    else:
        with op.batch_alter_table("ai_food_analyses", recreate="always") as batch_op:
            batch_op.alter_column("recognized_name_en", existing_type=sa.String(160), nullable=True)
            batch_op.alter_column("recognized_name_tr", existing_type=sa.String(160), nullable=True)
            batch_op.alter_column("estimated_portion_grams", existing_type=sa.Numeric(6, 2), nullable=True)
            batch_op.alter_column("estimated_calories_kcal", existing_type=sa.Numeric(6, 2), nullable=True)
            batch_op.alter_column("estimated_protein_grams", existing_type=sa.Numeric(5, 2), nullable=True)
            batch_op.alter_column("estimated_carbs_grams", existing_type=sa.Numeric(5, 2), nullable=True)
            batch_op.alter_column("estimated_fat_grams", existing_type=sa.Numeric(5, 2), nullable=True)
            batch_op.create_check_constraint(
                "source_type_valid",
                "source_type IN ('text_description', 'photo_placeholder', 'barcode', 'voice_note', 'meal_photo')",
            )
            batch_op.create_check_constraint(
                "estimated_portion_grams_range",
                "estimated_portion_grams IS NULL OR (estimated_portion_grams > 0 AND estimated_portion_grams <= 5000.0)",
            )
            batch_op.create_check_constraint(
                "estimated_calories_kcal_range",
                "estimated_calories_kcal IS NULL OR (estimated_calories_kcal >= 0 AND estimated_calories_kcal <= 10000.0)",
            )
            batch_op.create_check_constraint(
                "estimated_protein_grams_range",
                "estimated_protein_grams IS NULL OR (estimated_protein_grams >= 0 AND estimated_protein_grams <= 600.0)",
            )
            batch_op.create_check_constraint(
                "estimated_carbs_grams_range",
                "estimated_carbs_grams IS NULL OR (estimated_carbs_grams >= 0 AND estimated_carbs_grams <= 1000.0)",
            )
            batch_op.create_check_constraint(
                "estimated_fat_grams_range",
                "estimated_fat_grams IS NULL OR (estimated_fat_grams >= 0 AND estimated_fat_grams <= 500.0)",
            )

    # 2. Create child table ai_food_analysis_items
    op.create_table(
        "ai_food_analysis_items",
        sa.Column("id", sa.Uuid(as_uuid=True), primary_key=True, nullable=False),
        sa.Column("ai_food_analysis_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("food_name_en", sa.String(length=160), nullable=False),
        sa.Column("food_name_tr", sa.String(length=160), nullable=False),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("estimated_portion_quantity", sa.Numeric(precision=6, scale=2), nullable=True),
        sa.Column("portion_unit", sa.String(length=32), server_default=sa.text("'unknown'"), nullable=False),
        sa.Column("estimated_grams", sa.Numeric(precision=6, scale=2), nullable=True),
        sa.Column("preparation_state", sa.String(length=32), server_default=sa.text("'unknown'"), nullable=False),
        sa.Column("confidence_score", sa.Numeric(precision=4, scale=3), nullable=True),
        sa.Column("uncertainty_notes", sa.Text(), nullable=True),
        sa.Column("candidate_food_catalog_item_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_ai_food_analysis_items_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["ai_food_analysis_id", "user_id"],
            ["ai_food_analyses.id", "ai_food_analyses.user_id"],
            name="fk_ai_food_analysis_items_analysis_user",
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["candidate_food_catalog_item_id"],
            ["food_catalog_items.id"],
            name=op.f("fk_ai_food_analysis_items_candidate_food_catalog_item_id_food_catalog_items"),
            ondelete="SET NULL",
        ),
        sa.CheckConstraint(
            "estimated_portion_quantity IS NULL OR (estimated_portion_quantity > 0 AND estimated_portion_quantity <= 5000.0)",
            name="portion_qty_range",
        ),
        sa.CheckConstraint(
            "estimated_grams IS NULL OR (estimated_grams > 0 AND estimated_grams <= 5000.0)",
            name="estimated_grams_range",
        ),
        sa.CheckConstraint(
            "confidence_score IS NULL OR (confidence_score >= 0.0 AND confidence_score <= 1.0)",
            name="confidence_range",
        ),
        sa.CheckConstraint(
            "preparation_state IN ('raw', 'cooked', 'grilled', 'fried', 'steamed', 'baked', 'boiled', 'roasted', 'unknown')",
            name="preparation_state_valid",
        ),
    )
    op.create_index("ix_ai_food_analysis_items_analysis_id", "ai_food_analysis_items", ["ai_food_analysis_id"], unique=False)
    op.create_index("ix_ai_food_analysis_items_user_id", "ai_food_analysis_items", ["user_id"], unique=False)
    op.create_index("ix_ai_food_analysis_items_catalog_item", "ai_food_analysis_items", ["candidate_food_catalog_item_id"], unique=False)

    # 3. Enable RLS on PostgreSQL if auth/Supabase environment is present
    if not is_sqlite:
        op.execute("ALTER TABLE ai_food_analysis_items ENABLE ROW LEVEL SECURITY;")
        op.execute(
            """
            DO $$
            BEGIN
                IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
                    IF NOT EXISTS (
                        SELECT 1 FROM pg_policies
                        WHERE tablename = 'ai_food_analysis_items' AND policyname = 'rls_ai_food_analysis_items_select_own'
                    ) THEN
                        CREATE POLICY rls_ai_food_analysis_items_select_own ON ai_food_analysis_items
                            FOR SELECT TO authenticated USING (user_id = auth.uid());
                        CREATE POLICY rls_ai_food_analysis_items_insert_own ON ai_food_analysis_items
                            FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
                        CREATE POLICY rls_ai_food_analysis_items_update_own ON ai_food_analysis_items
                            FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
                        CREATE POLICY rls_ai_food_analysis_items_delete_own ON ai_food_analysis_items
                            FOR DELETE TO authenticated USING (user_id = auth.uid());
                    END IF;
                END IF;
            END $$;
            """
        )


def downgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    # Data preservation safety gate: Fail closed if child analysis data exists
    item_count = bind.execute(sa.text("SELECT COUNT(*) FROM ai_food_analysis_items")).scalar()
    if item_count and item_count > 0:
        raise RuntimeError(
            f"Refusing to downgrade migration 0007: found {item_count} rows in 'ai_food_analysis_items'. "
            "Downgrading would permanently destroy multi-item AI food analysis data. "
            "Archive or delete these rows manually before executing downgrade."
        )

    meal_photo_count = bind.execute(
        sa.text("SELECT COUNT(*) FROM ai_food_analyses WHERE source_type = 'meal_photo'")
    ).scalar()
    if meal_photo_count and meal_photo_count > 0:
        raise RuntimeError(
            f"Refusing to downgrade migration 0007: found {meal_photo_count} rows with source_type='meal_photo'. "
            "Downgrading would invalidate or violate single-item source_type constraints. "
            "Archive or delete these records manually before executing downgrade."
        )

    # 1. Drop child table when safely empty
    op.drop_table("ai_food_analysis_items")

    # 2. Revert ai_food_analyses constraints and nullabilities
    if not is_sqlite:
        op.drop_constraint("source_type_valid", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_portion_grams_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_calories_kcal_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_protein_grams_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_carbs_grams_range", "ai_food_analyses", type_="check")
        op.drop_constraint("estimated_fat_grams_range", "ai_food_analyses", type_="check")

        # Backfill any NULL single-item fields before restoring NOT NULL
        op.execute("UPDATE ai_food_analyses SET recognized_name_en = 'Unknown' WHERE recognized_name_en IS NULL")
        op.execute("UPDATE ai_food_analyses SET recognized_name_tr = 'Bilinmeyen' WHERE recognized_name_tr IS NULL")
        op.execute("UPDATE ai_food_analyses SET estimated_portion_grams = 100.0 WHERE estimated_portion_grams IS NULL")
        op.execute("UPDATE ai_food_analyses SET estimated_calories_kcal = 100.0 WHERE estimated_calories_kcal IS NULL")
        op.execute("UPDATE ai_food_analyses SET estimated_protein_grams = 10.0 WHERE estimated_protein_grams IS NULL")
        op.execute("UPDATE ai_food_analyses SET estimated_carbs_grams = 10.0 WHERE estimated_carbs_grams IS NULL")
        op.execute("UPDATE ai_food_analyses SET estimated_fat_grams = 5.0 WHERE estimated_fat_grams IS NULL")

        op.alter_column("ai_food_analyses", "recognized_name_en", existing_type=sa.String(160), nullable=False)
        op.alter_column("ai_food_analyses", "recognized_name_tr", existing_type=sa.String(160), nullable=False)
        op.alter_column("ai_food_analyses", "estimated_portion_grams", existing_type=sa.Numeric(6, 2), nullable=False)
        op.alter_column("ai_food_analyses", "estimated_calories_kcal", existing_type=sa.Numeric(6, 2), nullable=False)
        op.alter_column("ai_food_analyses", "estimated_protein_grams", existing_type=sa.Numeric(5, 2), nullable=False)
        op.alter_column("ai_food_analyses", "estimated_carbs_grams", existing_type=sa.Numeric(5, 2), nullable=False)
        op.alter_column("ai_food_analyses", "estimated_fat_grams", existing_type=sa.Numeric(5, 2), nullable=False)

        op.create_check_constraint(
            "source_type_valid",
            "ai_food_analyses",
            "source_type IN ('text_description', 'photo_placeholder', 'barcode', 'voice_note')",
        )
        op.create_check_constraint(
            "estimated_portion_grams_range",
            "ai_food_analyses",
            "estimated_portion_grams > 0 AND estimated_portion_grams <= 5000.0",
        )
        op.create_check_constraint(
            "estimated_calories_kcal_range",
            "ai_food_analyses",
            "estimated_calories_kcal >= 0 AND estimated_calories_kcal <= 10000.0",
        )
        op.create_check_constraint(
            "estimated_protein_grams_range",
            "ai_food_analyses",
            "estimated_protein_grams >= 0 AND estimated_protein_grams <= 600.0",
        )
        op.create_check_constraint(
            "estimated_carbs_grams_range",
            "ai_food_analyses",
            "estimated_carbs_grams >= 0 AND estimated_carbs_grams <= 1000.0",
        )
        op.create_check_constraint(
            "estimated_fat_grams_range",
            "ai_food_analyses",
            "estimated_fat_grams >= 0 AND estimated_fat_grams <= 500.0",
        )
    else:
        with op.batch_alter_table("ai_food_analyses", recreate="always") as batch_op:
            batch_op.alter_column("recognized_name_en", existing_type=sa.String(160), nullable=False)
            batch_op.alter_column("recognized_name_tr", existing_type=sa.String(160), nullable=False)
            batch_op.alter_column("estimated_portion_grams", existing_type=sa.Numeric(6, 2), nullable=False)
            batch_op.alter_column("estimated_calories_kcal", existing_type=sa.Numeric(6, 2), nullable=False)
            batch_op.alter_column("estimated_protein_grams", existing_type=sa.Numeric(5, 2), nullable=False)
            batch_op.alter_column("estimated_carbs_grams", existing_type=sa.Numeric(5, 2), nullable=False)
            batch_op.alter_column("estimated_fat_grams", existing_type=sa.Numeric(5, 2), nullable=False)

            batch_op.create_check_constraint(
                "source_type_valid",
                "source_type IN ('text_description', 'photo_placeholder', 'barcode', 'voice_note')",
            )
            batch_op.create_check_constraint(
                "estimated_portion_grams_range",
                "estimated_portion_grams > 0 AND estimated_portion_grams <= 5000.0",
            )
            batch_op.create_check_constraint(
                "estimated_calories_kcal_range",
                "estimated_calories_kcal >= 0 AND estimated_calories_kcal <= 10000.0",
            )
            batch_op.create_check_constraint(
                "estimated_protein_grams_range",
                "estimated_protein_grams >= 0 AND estimated_protein_grams <= 600.0",
            )
            batch_op.create_check_constraint(
                "estimated_carbs_grams_range",
                "estimated_carbs_grams >= 0 AND estimated_carbs_grams <= 1000.0",
            )
            batch_op.create_check_constraint(
                "estimated_fat_grams_range",
                "estimated_fat_grams >= 0 AND estimated_fat_grams <= 500.0",
            )
