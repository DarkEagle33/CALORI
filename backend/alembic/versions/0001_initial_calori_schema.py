"""Initial CALORI Phase 2.4 domain schema and conditional Supabase RLS policies.

Revision ID: 0001_initial_calori_schema
Revises: None
Create Date: 2026-11-04 11:00:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

from app.models.rls import build_supabase_conditional_do_block

# revision identifiers, used by Alembic.
revision: str = "0001_initial_calori_schema"
down_revision: str | None = None
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    """Create all 18 CALORI domain tables, constraints, indexes, and PostgreSQL/Supabase RLS."""
    # 1. user_profiles
    op.create_table(
        "user_profiles",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("email", sa.String(length=255), nullable=True),
        sa.Column("display_name", sa.String(length=80), nullable=True),
        sa.Column("birth_year", sa.Integer(), nullable=True),
        sa.Column(
            "biological_sex",
            sa.String(length=24),
            server_default=sa.text("'prefer_not_to_say'"),
            nullable=False,
        ),
        sa.Column(
            "preferred_language",
            sa.String(length=5),
            server_default=sa.text("'en'"),
            nullable=False,
        ),
        sa.Column(
            "preferred_theme_palette",
            sa.String(length=24),
            server_default=sa.text("'olive'"),
            nullable=False,
        ),
        sa.Column(
            "preferred_theme_mode",
            sa.String(length=16),
            server_default=sa.text("'system'"),
            nullable=False,
        ),
        sa.Column("onboarding_completed_at", sa.DateTime(timezone=True), nullable=True),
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
        sa.CheckConstraint(
            "birth_year IS NULL OR (birth_year >= 1900 AND birth_year <= 2100)",
            name=op.f("ck_user_profiles_birth_year_range"),
        ),
        sa.CheckConstraint(
            "biological_sex IN ('male', 'female', 'other', 'prefer_not_to_say')",
            name=op.f("ck_user_profiles_biological_sex_valid"),
        ),
        sa.CheckConstraint(
            "preferred_language IN ('en', 'tr')",
            name=op.f("ck_user_profiles_preferred_language_valid"),
        ),
        sa.CheckConstraint(
            "preferred_theme_palette IN ('olive', 'cyan', 'orange', 'purple')",
            name=op.f("ck_user_profiles_preferred_theme_palette_valid"),
        ),
        sa.CheckConstraint(
            "preferred_theme_mode IN ('system', 'light', 'dark')",
            name=op.f("ck_user_profiles_preferred_theme_mode_valid"),
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_user_profiles")),
    )

    # 2. body_measurements
    op.create_table(
        "body_measurements",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("measured_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("height_cm", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("weight_kg", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("body_fat_percentage", sa.Numeric(precision=4, scale=1), nullable=True),
        sa.Column("waist_cm", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column("hip_cm", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column("chest_cm", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column("neck_cm", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column("arm_cm", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column("thigh_cm", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.CheckConstraint(
            "height_cm >= 100.0 AND height_cm <= 250.0",
            name=op.f("ck_body_measurements_height_cm_range"),
        ),
        sa.CheckConstraint(
            "weight_kg >= 25.0 AND weight_kg <= 350.0",
            name=op.f("ck_body_measurements_weight_kg_range"),
        ),
        sa.CheckConstraint(
            "body_fat_percentage IS NULL OR (body_fat_percentage >= 2.0 AND body_fat_percentage <= 70.0)",
            name=op.f("ck_body_measurements_body_fat_percentage_range"),
        ),
        sa.CheckConstraint(
            "waist_cm IS NULL OR (waist_cm >= 35.0 AND waist_cm <= 250.0)",
            name=op.f("ck_body_measurements_waist_cm_range"),
        ),
        sa.CheckConstraint(
            "hip_cm IS NULL OR (hip_cm >= 40.0 AND hip_cm <= 250.0)",
            name=op.f("ck_body_measurements_hip_cm_range"),
        ),
        sa.CheckConstraint(
            "chest_cm IS NULL OR (chest_cm >= 40.0 AND chest_cm <= 250.0)",
            name=op.f("ck_body_measurements_chest_cm_range"),
        ),
        sa.CheckConstraint(
            "neck_cm IS NULL OR (neck_cm >= 20.0 AND neck_cm <= 90.0)",
            name=op.f("ck_body_measurements_neck_cm_range"),
        ),
        sa.CheckConstraint(
            "arm_cm IS NULL OR (arm_cm >= 15.0 AND arm_cm <= 100.0)",
            name=op.f("ck_body_measurements_arm_cm_range"),
        ),
        sa.CheckConstraint(
            "thigh_cm IS NULL OR (thigh_cm >= 25.0 AND thigh_cm <= 130.0)",
            name=op.f("ck_body_measurements_thigh_cm_range"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_body_measurements_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_body_measurements")),
    )
    op.create_index(
        "ix_body_measurements_user_measured_at",
        "body_measurements",
        ["user_id", "measured_at"],
        unique=False,
    )

    # 3. fitness_goals
    op.create_table(
        "fitness_goals",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("primary_goal", sa.String(length=24), nullable=False),
        sa.Column("activity_level", sa.String(length=24), nullable=False),
        sa.Column(
            "goal_pace",
            sa.String(length=24),
            server_default=sa.text("'steady'"),
            nullable=False,
        ),
        sa.Column("target_weight_kg", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column("target_date", sa.Date(), nullable=True),
        sa.Column(
            "daily_calorie_target_kcal",
            sa.Integer(),
            server_default=sa.text("2000"),
            nullable=False,
        ),
        sa.Column(
            "daily_protein_target_grams",
            sa.Integer(),
            server_default=sa.text("140"),
            nullable=False,
        ),
        sa.Column(
            "daily_carbs_target_grams",
            sa.Integer(),
            server_default=sa.text("200"),
            nullable=False,
        ),
        sa.Column(
            "daily_fat_target_grams",
            sa.Integer(),
            server_default=sa.text("65"),
            nullable=False,
        ),
        sa.Column(
            "daily_water_target_ml",
            sa.Integer(),
            server_default=sa.text("2500"),
            nullable=False,
        ),
        sa.Column(
            "use_adaptive_energy_model",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
        sa.Column(
            "include_logged_workouts_in_expenditure",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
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
        sa.CheckConstraint(
            "primary_goal IN ('lose_fat', 'maintain_weight', 'build_muscle', 'recomposition')",
            name=op.f("ck_fitness_goals_primary_goal_valid"),
        ),
        sa.CheckConstraint(
            "activity_level IN ('sedentary', 'lightly_active', 'moderately_active', 'very_active', 'extra_active')",
            name=op.f("ck_fitness_goals_activity_level_valid"),
        ),
        sa.CheckConstraint(
            "goal_pace IN ('conservative', 'steady', 'assertive')",
            name=op.f("ck_fitness_goals_goal_pace_valid"),
        ),
        sa.CheckConstraint(
            "target_weight_kg IS NULL OR (target_weight_kg >= 25.0 AND target_weight_kg <= 350.0)",
            name=op.f("ck_fitness_goals_target_weight_kg_range"),
        ),
        sa.CheckConstraint(
            "daily_calorie_target_kcal >= 800 AND daily_calorie_target_kcal <= 10000",
            name=op.f("ck_fitness_goals_daily_calorie_target_range"),
        ),
        sa.CheckConstraint(
            "daily_protein_target_grams >= 0 AND daily_protein_target_grams <= 600",
            name=op.f("ck_fitness_goals_daily_protein_target_range"),
        ),
        sa.CheckConstraint(
            "daily_carbs_target_grams >= 0 AND daily_carbs_target_grams <= 1500",
            name=op.f("ck_fitness_goals_daily_carbs_target_range"),
        ),
        sa.CheckConstraint(
            "daily_fat_target_grams >= 0 AND daily_fat_target_grams <= 500",
            name=op.f("ck_fitness_goals_daily_fat_target_range"),
        ),
        sa.CheckConstraint(
            "daily_water_target_ml >= 500 AND daily_water_target_ml <= 12000",
            name=op.f("ck_fitness_goals_daily_water_target_range"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_fitness_goals_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_fitness_goals")),
        sa.UniqueConstraint("user_id", name="uq_fitness_goals_user_id"),
    )

    # 4. food_catalog_items
    op.create_table(
        "food_catalog_items",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("code", sa.String(length=80), nullable=True),
        sa.Column("name_en", sa.String(length=160), nullable=False),
        sa.Column("name_tr", sa.String(length=160), nullable=False),
        sa.Column("category", sa.String(length=40), nullable=False),
        sa.Column("default_portion_grams", sa.Numeric(precision=6, scale=2), nullable=False),
        sa.Column("calories_per_100g", sa.Numeric(precision=6, scale=2), nullable=False),
        sa.Column("protein_per_100g", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("carbs_per_100g", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("fat_per_100g", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("fiber_per_100g", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column(
            "is_verified",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
        sa.Column(
            "is_mock_catalog_item",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column("created_by_user_id", sa.Uuid(as_uuid=True), nullable=True),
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
        sa.CheckConstraint(
            "default_portion_grams > 0 AND default_portion_grams <= 5000.0",
            name=op.f("ck_food_catalog_items_default_portion_grams_range"),
        ),
        sa.CheckConstraint(
            "calories_per_100g >= 0 AND calories_per_100g <= 950.0",
            name=op.f("ck_food_catalog_items_calories_per_100g_range"),
        ),
        sa.CheckConstraint(
            "protein_per_100g >= 0 AND protein_per_100g <= 100.0",
            name=op.f("ck_food_catalog_items_protein_per_100g_range"),
        ),
        sa.CheckConstraint(
            "carbs_per_100g >= 0 AND carbs_per_100g <= 100.0",
            name=op.f("ck_food_catalog_items_carbs_per_100g_range"),
        ),
        sa.CheckConstraint(
            "fat_per_100g >= 0 AND fat_per_100g <= 100.0",
            name=op.f("ck_food_catalog_items_fat_per_100g_range"),
        ),
        sa.CheckConstraint(
            "fiber_per_100g IS NULL OR (fiber_per_100g >= 0 AND fiber_per_100g <= 100.0)",
            name=op.f("ck_food_catalog_items_fiber_per_100g_range"),
        ),
        sa.ForeignKeyConstraint(
            ["created_by_user_id"],
            ["user_profiles.id"],
            name=op.f("fk_food_catalog_items_created_by_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_food_catalog_items")),
        sa.UniqueConstraint("code", name="uq_food_catalog_items_code"),
    )
    op.create_index(
        "ix_food_catalog_items_category",
        "food_catalog_items",
        ["category"],
        unique=False,
    )
    op.create_index(
        "ix_food_catalog_items_created_by_user",
        "food_catalog_items",
        ["created_by_user_id"],
        unique=False,
    )

    # 5. nutrition_days
    op.create_table(
        "nutrition_days",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("log_date", sa.Date(), nullable=False),
        sa.Column(
            "water_ml",
            sa.Integer(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("calorie_target_kcal_snapshot", sa.Integer(), nullable=True),
        sa.Column("protein_target_grams_snapshot", sa.Integer(), nullable=True),
        sa.Column("carbs_target_grams_snapshot", sa.Integer(), nullable=True),
        sa.Column("fat_target_grams_snapshot", sa.Integer(), nullable=True),
        sa.Column("water_target_ml_snapshot", sa.Integer(), nullable=True),
        sa.Column("notes", sa.Text(), nullable=True),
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
        sa.CheckConstraint(
            "water_ml >= 0 AND water_ml <= 20000",
            name=op.f("ck_nutrition_days_water_ml_range"),
        ),
        sa.CheckConstraint(
            "calorie_target_kcal_snapshot IS NULL OR (calorie_target_kcal_snapshot >= 800 AND calorie_target_kcal_snapshot <= 10000)",
            name=op.f("ck_nutrition_days_calorie_target_snapshot_range"),
        ),
        sa.CheckConstraint(
            "protein_target_grams_snapshot IS NULL OR (protein_target_grams_snapshot >= 0 AND protein_target_grams_snapshot <= 600)",
            name=op.f("ck_nutrition_days_protein_target_snapshot_range"),
        ),
        sa.CheckConstraint(
            "carbs_target_grams_snapshot IS NULL OR (carbs_target_grams_snapshot >= 0 AND carbs_target_grams_snapshot <= 1500)",
            name=op.f("ck_nutrition_days_carbs_target_snapshot_range"),
        ),
        sa.CheckConstraint(
            "fat_target_grams_snapshot IS NULL OR (fat_target_grams_snapshot >= 0 AND fat_target_grams_snapshot <= 500)",
            name=op.f("ck_nutrition_days_fat_target_snapshot_range"),
        ),
        sa.CheckConstraint(
            "water_target_ml_snapshot IS NULL OR (water_target_ml_snapshot >= 500 AND water_target_ml_snapshot <= 12000)",
            name=op.f("ck_nutrition_days_water_target_snapshot_range"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_nutrition_days_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_nutrition_days")),
        sa.UniqueConstraint("id", "user_id", name="uq_nutrition_days_id_user"),
        sa.UniqueConstraint("user_id", "log_date", name="uq_nutrition_days_user_date"),
    )
    op.create_index(
        "ix_nutrition_days_user_log_date",
        "nutrition_days",
        ["user_id", "log_date"],
        unique=False,
    )

    # 6. ai_food_analyses
    op.create_table(
        "ai_food_analyses",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("source_type", sa.String(length=32), nullable=False),
        sa.Column("input_text", sa.Text(), nullable=True),
        sa.Column("image_storage_path", sa.String(length=512), nullable=True),
        sa.Column("provider_name", sa.String(length=64), nullable=False),
        sa.Column("model_name", sa.String(length=80), nullable=True),
        sa.Column(
            "status",
            sa.String(length=28),
            server_default=sa.text("'pending_confirmation'"),
            nullable=False,
        ),
        sa.Column("recognized_name_en", sa.String(length=160), nullable=False),
        sa.Column("recognized_name_tr", sa.String(length=160), nullable=False),
        sa.Column("estimated_portion_grams", sa.Numeric(precision=6, scale=2), nullable=False),
        sa.Column("estimated_calories_kcal", sa.Numeric(precision=6, scale=2), nullable=False),
        sa.Column("estimated_protein_grams", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("estimated_carbs_grams", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("estimated_fat_grams", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("confidence_score", sa.Numeric(precision=4, scale=3), nullable=True),
        sa.Column("raw_response_json", sa.JSON(), nullable=True),
        sa.Column("confirmed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("discarded_at", sa.DateTime(timezone=True), nullable=True),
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
        sa.CheckConstraint(
            "source_type IN ('text_description', 'photo_placeholder', 'barcode', 'voice_note')",
            name=op.f("ck_ai_food_analyses_source_type_valid"),
        ),
        sa.CheckConstraint(
            "status IN ('pending_confirmation', 'confirmed', 'discarded')",
            name=op.f("ck_ai_food_analyses_status_valid"),
        ),
        sa.CheckConstraint(
            "estimated_portion_grams > 0 AND estimated_portion_grams <= 5000.0",
            name=op.f("ck_ai_food_analyses_estimated_portion_grams_range"),
        ),
        sa.CheckConstraint(
            "estimated_calories_kcal >= 0 AND estimated_calories_kcal <= 10000.0",
            name=op.f("ck_ai_food_analyses_estimated_calories_kcal_range"),
        ),
        sa.CheckConstraint(
            "estimated_protein_grams >= 0 AND estimated_protein_grams <= 600.0",
            name=op.f("ck_ai_food_analyses_estimated_protein_grams_range"),
        ),
        sa.CheckConstraint(
            "estimated_carbs_grams >= 0 AND estimated_carbs_grams <= 1000.0",
            name=op.f("ck_ai_food_analyses_estimated_carbs_grams_range"),
        ),
        sa.CheckConstraint(
            "estimated_fat_grams >= 0 AND estimated_fat_grams <= 500.0",
            name=op.f("ck_ai_food_analyses_estimated_fat_grams_range"),
        ),
        sa.CheckConstraint(
            "confidence_score IS NULL OR (confidence_score >= 0.0 AND confidence_score <= 1.0)",
            name=op.f("ck_ai_food_analyses_confidence_score_range"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_ai_food_analyses_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_ai_food_analyses")),
        sa.UniqueConstraint("id", "user_id", name="uq_ai_food_analyses_id_user"),
    )
    op.create_index(
        "ix_ai_food_analyses_user_status_created",
        "ai_food_analyses",
        ["user_id", "status", "created_at"],
        unique=False,
    )

    # 7. meal_entries
    op.create_table(
        "meal_entries",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("nutrition_day_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("meal_type", sa.String(length=20), nullable=False),
        sa.Column("source", sa.String(length=24), nullable=False),
        sa.Column("food_catalog_item_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column("ai_food_analysis_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column("food_name_en_snapshot", sa.String(length=160), nullable=False),
        sa.Column("food_name_tr_snapshot", sa.String(length=160), nullable=False),
        sa.Column("portion_grams", sa.Numeric(precision=6, scale=2), nullable=False),
        sa.Column("calories_kcal_snapshot", sa.Numeric(precision=6, scale=2), nullable=False),
        sa.Column("protein_grams_snapshot", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("carbs_grams_snapshot", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("fat_grams_snapshot", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("logged_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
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
        sa.CheckConstraint(
            "meal_type IN ('breakfast', 'lunch', 'dinner', 'snacks')",
            name=op.f("ck_meal_entries_meal_type_valid"),
        ),
        sa.CheckConstraint(
            "source IN ('catalog', 'manual', 'ai_assisted', 'quick_add')",
            name=op.f("ck_meal_entries_source_valid"),
        ),
        sa.CheckConstraint(
            "portion_grams > 0 AND portion_grams <= 5000.0",
            name=op.f("ck_meal_entries_portion_grams_range"),
        ),
        sa.CheckConstraint(
            "calories_kcal_snapshot >= 0 AND calories_kcal_snapshot <= 10000.0",
            name=op.f("ck_meal_entries_calories_kcal_snapshot_range"),
        ),
        sa.CheckConstraint(
            "protein_grams_snapshot >= 0 AND protein_grams_snapshot <= 600.0",
            name=op.f("ck_meal_entries_protein_grams_snapshot_range"),
        ),
        sa.CheckConstraint(
            "carbs_grams_snapshot >= 0 AND carbs_grams_snapshot <= 1000.0",
            name=op.f("ck_meal_entries_carbs_grams_snapshot_range"),
        ),
        sa.CheckConstraint(
            "fat_grams_snapshot >= 0 AND fat_grams_snapshot <= 500.0",
            name=op.f("ck_meal_entries_fat_grams_snapshot_range"),
        ),
        sa.ForeignKeyConstraint(
            ["ai_food_analysis_id"],
            ["ai_food_analyses.id"],
            name=op.f("fk_meal_entries_ai_food_analysis_id_ai_food_analyses"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["food_catalog_item_id"],
            ["food_catalog_items.id"],
            name=op.f("fk_meal_entries_food_catalog_item_id_food_catalog_items"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["nutrition_day_id", "user_id"],
            ["nutrition_days.id", "nutrition_days.user_id"],
            name="fk_meal_entries_nutrition_day_user",
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_meal_entries_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_meal_entries")),
    )
    op.create_index(
        "ix_meal_entries_nutrition_day_meal_type",
        "meal_entries",
        ["nutrition_day_id", "meal_type"],
        unique=False,
    )
    op.create_index(
        "ix_meal_entries_user_logged_at",
        "meal_entries",
        ["user_id", "logged_at"],
        unique=False,
    )

    # 8. exercises
    op.create_table(
        "exercises",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("code", sa.String(length=80), nullable=True),
        sa.Column("name_en", sa.String(length=160), nullable=False),
        sa.Column("name_tr", sa.String(length=160), nullable=False),
        sa.Column("primary_muscle_group", sa.String(length=32), nullable=False),
        sa.Column("secondary_muscle_groups_json", sa.JSON(), nullable=True),
        sa.Column("equipment", sa.String(length=32), nullable=False),
        sa.Column("category", sa.String(length=32), nullable=False),
        sa.Column("instructions_en", sa.Text(), nullable=False),
        sa.Column("instructions_tr", sa.Text(), nullable=False),
        sa.Column("image_asset_path", sa.String(length=255), nullable=True),
        sa.Column(
            "is_mock_catalog_item",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column("created_by_user_id", sa.Uuid(as_uuid=True), nullable=True),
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
        sa.CheckConstraint(
            "primary_muscle_group IN ('chest', 'back', 'shoulders', 'biceps', 'triceps', 'legs', 'glutes', 'core', 'full_body', 'cardio')",
            name=op.f("ck_exercises_primary_muscle_group_valid"),
        ),
        sa.CheckConstraint(
            "equipment IN ('barbell', 'dumbbell', 'machine', 'cable', 'bodyweight', 'kettlebell', 'resistance_band', 'cardio_machine', 'other')",
            name=op.f("ck_exercises_equipment_valid"),
        ),
        sa.CheckConstraint(
            "category IN ('compound_strength', 'isolation_strength', 'bodyweight', 'cardio', 'mobility')",
            name=op.f("ck_exercises_category_valid"),
        ),
        sa.ForeignKeyConstraint(
            ["created_by_user_id"],
            ["user_profiles.id"],
            name=op.f("fk_exercises_created_by_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_exercises")),
        sa.UniqueConstraint("code", name="uq_exercises_code"),
    )
    op.create_index(
        "ix_exercises_primary_muscle_group",
        "exercises",
        ["primary_muscle_group"],
        unique=False,
    )
    op.create_index(
        "ix_exercises_equipment",
        "exercises",
        ["equipment"],
        unique=False,
    )
    op.create_index(
        "ix_exercises_created_by_user",
        "exercises",
        ["created_by_user_id"],
        unique=False,
    )

    # 9. workout_sessions
    op.create_table(
        "workout_sessions",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("title", sa.String(length=120), nullable=False),
        sa.Column(
            "status",
            sa.String(length=20),
            server_default=sa.text("'in_progress'"),
            nullable=False,
        ),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("cancelled_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "active_duration_seconds",
            sa.Integer(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("estimated_calories_burned_kcal", sa.Integer(), nullable=True),
        sa.Column("notes", sa.Text(), nullable=True),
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
        sa.CheckConstraint(
            "status IN ('in_progress', 'completed', 'cancelled')",
            name=op.f("ck_workout_sessions_status_valid"),
        ),
        sa.CheckConstraint(
            "active_duration_seconds >= 0 AND active_duration_seconds <= 86400",
            name=op.f("ck_workout_sessions_active_duration_seconds_range"),
        ),
        sa.CheckConstraint(
            "estimated_calories_burned_kcal IS NULL OR (estimated_calories_burned_kcal >= 0 AND estimated_calories_burned_kcal <= 10000)",
            name=op.f("ck_workout_sessions_estimated_calories_burned_range"),
        ),
        sa.CheckConstraint(
            "status != 'completed' OR completed_at IS NOT NULL",
            name=op.f("ck_workout_sessions_completed_requires_timestamp"),
        ),
        sa.CheckConstraint(
            "status != 'cancelled' OR cancelled_at IS NOT NULL",
            name=op.f("ck_workout_sessions_cancelled_requires_timestamp"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_workout_sessions_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_workout_sessions")),
        sa.UniqueConstraint("id", "user_id", name="uq_workout_sessions_id_user"),
    )
    op.create_index(
        "uq_workout_sessions_one_active_per_user",
        "workout_sessions",
        ["user_id"],
        unique=True,
        postgresql_where=sa.text("status = 'in_progress'"),
        sqlite_where=sa.text("status = 'in_progress'"),
    )
    op.create_index(
        "ix_workout_sessions_user_started_at",
        "workout_sessions",
        ["user_id", "started_at"],
        unique=False,
    )
    op.create_index(
        "ix_workout_sessions_user_status",
        "workout_sessions",
        ["user_id", "status"],
        unique=False,
    )

    # 10. workout_session_exercises
    op.create_table(
        "workout_session_exercises",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("workout_session_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("exercise_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column("exercise_name_en_snapshot", sa.String(length=160), nullable=False),
        sa.Column("exercise_name_tr_snapshot", sa.String(length=160), nullable=False),
        sa.Column("primary_muscle_group_snapshot", sa.String(length=32), nullable=False),
        sa.Column("equipment_snapshot", sa.String(length=32), nullable=False),
        sa.Column("order_index", sa.Integer(), nullable=False),
        sa.Column(
            "rest_timer_seconds",
            sa.Integer(),
            server_default=sa.text("90"),
            nullable=False,
        ),
        sa.Column("notes", sa.Text(), nullable=True),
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
        sa.CheckConstraint(
            "order_index >= 0 AND order_index <= 200",
            name=op.f("ck_workout_session_exercises_order_index_range"),
        ),
        sa.CheckConstraint(
            "rest_timer_seconds >= 0 AND rest_timer_seconds <= 900",
            name=op.f("ck_workout_session_exercises_rest_timer_seconds_range"),
        ),
        sa.ForeignKeyConstraint(
            ["exercise_id"],
            ["exercises.id"],
            name=op.f("fk_workout_session_exercises_exercise_id_exercises"),
            ondelete="SET NULL",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_workout_session_exercises_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["workout_session_id", "user_id"],
            ["workout_sessions.id", "workout_sessions.user_id"],
            name="fk_workout_session_exercises_session_user",
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_workout_session_exercises")),
        sa.UniqueConstraint("id", "user_id", name="uq_workout_session_exercises_id_user"),
        sa.UniqueConstraint(
            "workout_session_id",
            "order_index",
            name="uq_workout_session_exercises_session_order",
        ),
    )
    op.create_index(
        "ix_workout_session_exercises_session_order",
        "workout_session_exercises",
        ["workout_session_id", "order_index"],
        unique=False,
    )
    op.create_index(
        "ix_workout_session_exercises_user_id",
        "workout_session_exercises",
        ["user_id"],
        unique=False,
    )

    # 11. workout_sets
    op.create_table(
        "workout_sets",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("workout_session_exercise_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("set_number", sa.Integer(), nullable=False),
        sa.Column(
            "set_type",
            sa.String(length=20),
            server_default=sa.text("'working'"),
            nullable=False,
        ),
        sa.Column("weight_kg", sa.Numeric(precision=6, scale=2), nullable=True),
        sa.Column("reps", sa.Integer(), nullable=True),
        sa.Column("duration_seconds", sa.Integer(), nullable=True),
        sa.Column("rpe", sa.Numeric(precision=3, scale=1), nullable=True),
        sa.Column("rest_seconds_target", sa.Integer(), nullable=True),
        sa.Column(
            "is_completed",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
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
        sa.CheckConstraint(
            "set_number >= 1 AND set_number <= 100",
            name=op.f("ck_workout_sets_set_number_range"),
        ),
        sa.CheckConstraint(
            "set_type IN ('warmup', 'working', 'dropset', 'failure')",
            name=op.f("ck_workout_sets_set_type_valid"),
        ),
        sa.CheckConstraint(
            "weight_kg IS NULL OR (weight_kg >= 0.0 AND weight_kg <= 1500.0)",
            name=op.f("ck_workout_sets_weight_kg_range"),
        ),
        sa.CheckConstraint(
            "reps IS NULL OR (reps >= 0 AND reps <= 1000)",
            name=op.f("ck_workout_sets_reps_range"),
        ),
        sa.CheckConstraint(
            "duration_seconds IS NULL OR (duration_seconds >= 0 AND duration_seconds <= 86400)",
            name=op.f("ck_workout_sets_duration_seconds_range"),
        ),
        sa.CheckConstraint(
            "rpe IS NULL OR (rpe >= 1.0 AND rpe <= 10.0)",
            name=op.f("ck_workout_sets_rpe_range"),
        ),
        sa.CheckConstraint(
            "rest_seconds_target IS NULL OR (rest_seconds_target >= 0 AND rest_seconds_target <= 900)",
            name=op.f("ck_workout_sets_rest_seconds_target_range"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_workout_sets_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["workout_session_exercise_id", "user_id"],
            ["workout_session_exercises.id", "workout_session_exercises.user_id"],
            name="fk_workout_sets_session_exercise_user",
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_workout_sets")),
        sa.UniqueConstraint(
            "workout_session_exercise_id",
            "set_number",
            name="uq_workout_sets_exercise_set_number",
        ),
    )
    op.create_index(
        "ix_workout_sets_exercise_set_number",
        "workout_sets",
        ["workout_session_exercise_id", "set_number"],
        unique=False,
    )
    op.create_index(
        "ix_workout_sets_user_id",
        "workout_sets",
        ["user_id"],
        unique=False,
    )

    # 12. weight_measurements
    op.create_table(
        "weight_measurements",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("log_date", sa.Date(), nullable=False),
        sa.Column("measured_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("weight_kg", sa.Numeric(precision=5, scale=2), nullable=False),
        sa.Column("body_fat_percentage", sa.Numeric(precision=4, scale=1), nullable=True),
        sa.Column(
            "source",
            sa.String(length=24),
            server_default=sa.text("'manual'"),
            nullable=False,
        ),
        sa.Column("notes", sa.Text(), nullable=True),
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
        sa.CheckConstraint(
            "weight_kg >= 25.0 AND weight_kg <= 350.0",
            name=op.f("ck_weight_measurements_weight_kg_range"),
        ),
        sa.CheckConstraint(
            "body_fat_percentage IS NULL OR (body_fat_percentage >= 2.0 AND body_fat_percentage <= 70.0)",
            name=op.f("ck_weight_measurements_body_fat_percentage_range"),
        ),
        sa.CheckConstraint(
            "source IN ('manual', 'onboarding', 'profile_sync', 'smart_scale')",
            name=op.f("ck_weight_measurements_source_valid"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_weight_measurements_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_weight_measurements")),
        sa.UniqueConstraint(
            "user_id",
            "log_date",
            name="uq_weight_measurements_user_log_date",
        ),
    )
    op.create_index(
        "ix_weight_measurements_user_log_date",
        "weight_measurements",
        ["user_id", "log_date"],
        unique=False,
    )

    # 13. energy_estimates
    op.create_table(
        "energy_estimates",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("estimate_date", sa.Date(), nullable=False),
        sa.Column("bmr_kcal", sa.Integer(), nullable=False),
        sa.Column("activity_tdee_kcal", sa.Integer(), nullable=False),
        sa.Column(
            "workout_expenditure_kcal",
            sa.Integer(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("adaptive_tdee_kcal", sa.Integer(), nullable=True),
        sa.Column("effective_tdee_kcal", sa.Integer(), nullable=False),
        sa.Column(
            "confidence_level",
            sa.String(length=24),
            server_default=sa.text("'insufficient_data'"),
            nullable=False,
        ),
        sa.Column(
            "logged_nutrition_days_14d",
            sa.Integer(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column(
            "weight_entries_14d",
            sa.Integer(),
            server_default=sa.text("0"),
            nullable=False,
        ),
        sa.Column("trend_weight_kg", sa.Numeric(precision=5, scale=2), nullable=True),
        sa.Column("weekly_weight_change_kg", sa.Numeric(precision=5, scale=2), nullable=True),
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
        sa.CheckConstraint(
            "bmr_kcal >= 500 AND bmr_kcal <= 6000",
            name=op.f("ck_energy_estimates_bmr_kcal_range"),
        ),
        sa.CheckConstraint(
            "activity_tdee_kcal >= 600 AND activity_tdee_kcal <= 10000",
            name=op.f("ck_energy_estimates_activity_tdee_kcal_range"),
        ),
        sa.CheckConstraint(
            "workout_expenditure_kcal >= 0 AND workout_expenditure_kcal <= 6000",
            name=op.f("ck_energy_estimates_workout_expenditure_kcal_range"),
        ),
        sa.CheckConstraint(
            "adaptive_tdee_kcal IS NULL OR (adaptive_tdee_kcal >= 600 AND adaptive_tdee_kcal <= 10000)",
            name=op.f("ck_energy_estimates_adaptive_tdee_kcal_range"),
        ),
        sa.CheckConstraint(
            "effective_tdee_kcal >= 600 AND effective_tdee_kcal <= 10000",
            name=op.f("ck_energy_estimates_effective_tdee_kcal_range"),
        ),
        sa.CheckConstraint(
            "confidence_level IN ('insufficient_data', 'low', 'medium', 'high')",
            name=op.f("ck_energy_estimates_confidence_level_valid"),
        ),
        sa.CheckConstraint(
            "logged_nutrition_days_14d >= 0 AND logged_nutrition_days_14d <= 14",
            name=op.f("ck_energy_estimates_logged_nutrition_days_14d_range"),
        ),
        sa.CheckConstraint(
            "weight_entries_14d >= 0 AND weight_entries_14d <= 14",
            name=op.f("ck_energy_estimates_weight_entries_14d_range"),
        ),
        sa.CheckConstraint(
            "trend_weight_kg IS NULL OR (trend_weight_kg >= 25.0 AND trend_weight_kg <= 350.0)",
            name=op.f("ck_energy_estimates_trend_weight_kg_range"),
        ),
        sa.CheckConstraint(
            "weekly_weight_change_kg IS NULL OR (weekly_weight_change_kg >= -15.0 AND weekly_weight_change_kg <= 15.0)",
            name=op.f("ck_energy_estimates_weekly_weight_change_kg_range"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_energy_estimates_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_energy_estimates")),
        sa.UniqueConstraint("id", "user_id", name="uq_energy_estimates_id_user"),
        sa.UniqueConstraint("user_id", "estimate_date", name="uq_energy_estimates_user_date"),
    )
    op.create_index(
        "ix_energy_estimates_user_estimate_date",
        "energy_estimates",
        ["user_id", "estimate_date"],
        unique=False,
    )

    # 14. calorie_target_recommendations
    op.create_table(
        "calorie_target_recommendations",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("energy_estimate_id", sa.Uuid(as_uuid=True), nullable=True),
        sa.Column("recommendation_signature", sa.String(length=128), nullable=False),
        sa.Column("generated_for_date", sa.Date(), nullable=False),
        sa.Column("current_calorie_target_kcal", sa.Integer(), nullable=False),
        sa.Column("recommended_calorie_target_kcal", sa.Integer(), nullable=False),
        sa.Column("delta_kcal", sa.Integer(), nullable=False),
        sa.Column("recommended_protein_grams", sa.Integer(), nullable=True),
        sa.Column("recommended_carbs_grams", sa.Integer(), nullable=True),
        sa.Column("recommended_fat_grams", sa.Integer(), nullable=True),
        sa.Column("confidence_level", sa.String(length=24), nullable=False),
        sa.Column("rationale_code", sa.String(length=64), nullable=False),
        sa.Column(
            "status",
            sa.String(length=20),
            server_default=sa.text("'pending'"),
            nullable=False,
        ),
        sa.Column("responded_at", sa.DateTime(timezone=True), nullable=True),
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
        sa.CheckConstraint(
            "current_calorie_target_kcal >= 800 AND current_calorie_target_kcal <= 10000",
            name=op.f("ck_calorie_target_recommendations_current_calorie_target_range"),
        ),
        sa.CheckConstraint(
            "recommended_calorie_target_kcal >= 800 AND recommended_calorie_target_kcal <= 10000",
            name=op.f("ck_calorie_target_recommendations_recommended_calorie_target_range"),
        ),
        sa.CheckConstraint(
            "delta_kcal >= -3000 AND delta_kcal <= 3000",
            name=op.f("ck_calorie_target_recommendations_delta_kcal_range"),
        ),
        sa.CheckConstraint(
            "recommended_protein_grams IS NULL OR (recommended_protein_grams >= 0 AND recommended_protein_grams <= 600)",
            name=op.f("ck_calorie_target_recommendations_recommended_protein_grams_range"),
        ),
        sa.CheckConstraint(
            "recommended_carbs_grams IS NULL OR (recommended_carbs_grams >= 0 AND recommended_carbs_grams <= 1500)",
            name=op.f("ck_calorie_target_recommendations_recommended_carbs_grams_range"),
        ),
        sa.CheckConstraint(
            "recommended_fat_grams IS NULL OR (recommended_fat_grams >= 0 AND recommended_fat_grams <= 500)",
            name=op.f("ck_calorie_target_recommendations_recommended_fat_grams_range"),
        ),
        sa.CheckConstraint(
            "confidence_level IN ('insufficient_data', 'low', 'medium', 'high')",
            name=op.f("ck_calorie_target_recommendations_confidence_level_valid"),
        ),
        sa.CheckConstraint(
            "status IN ('pending', 'accepted', 'dismissed', 'superseded')",
            name=op.f("ck_calorie_target_recommendations_status_valid"),
        ),
        sa.CheckConstraint(
            "status = 'pending' OR responded_at IS NOT NULL",
            name=op.f("ck_calorie_target_recommendations_responded_status_requires_timestamp"),
        ),
        sa.ForeignKeyConstraint(
            ["energy_estimate_id", "user_id"],
            ["energy_estimates.id", "energy_estimates.user_id"],
            name="fk_calorie_target_recommendations_estimate_user",
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_calorie_target_recommendations_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_calorie_target_recommendations")),
        sa.UniqueConstraint(
            "user_id",
            "recommendation_signature",
            name="uq_calorie_target_recommendations_user_signature",
        ),
    )
    op.create_index(
        "ix_calorie_target_recommendations_user_status_date",
        "calorie_target_recommendations",
        ["user_id", "status", "generated_for_date"],
        unique=False,
    )

    # 15. ai_conversations
    op.create_table(
        "ai_conversations",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column(
            "context_type",
            sa.String(length=32),
            server_default=sa.text("'general_coach'"),
            nullable=False,
        ),
        sa.Column("title", sa.String(length=120), nullable=True),
        sa.Column("provider_name", sa.String(length=64), nullable=False),
        sa.Column("model_name", sa.String(length=80), nullable=True),
        sa.Column(
            "is_archived",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column("last_message_at", sa.DateTime(timezone=True), nullable=True),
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
        sa.CheckConstraint(
            "context_type IN ('general_coach', 'nutrition_coach', 'workout_coach', 'analytics_review', 'kibo_companion')",
            name=op.f("ck_ai_conversations_context_type_valid"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_ai_conversations_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_ai_conversations")),
        sa.UniqueConstraint("id", "user_id", name="uq_ai_conversations_id_user"),
    )
    op.create_index(
        "ix_ai_conversations_user_last_message_at",
        "ai_conversations",
        ["user_id", "last_message_at"],
        unique=False,
    )

    # 16. ai_conversation_messages
    op.create_table(
        "ai_conversation_messages",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("conversation_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("role", sa.String(length=20), nullable=False),
        sa.Column(
            "author_origin",
            sa.String(length=24),
            server_default=sa.text("'client_user'"),
            nullable=False,
        ),
        sa.Column("content", sa.Text(), nullable=False),
        sa.Column("token_count", sa.Integer(), nullable=True),
        sa.Column("latency_ms", sa.Integer(), nullable=True),
        sa.Column("metadata_json", sa.JSON(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.CheckConstraint(
            "role IN ('system', 'user', 'assistant', 'tool')",
            name=op.f("ck_ai_conversation_messages_role_valid"),
        ),
        sa.CheckConstraint(
            "author_origin IN ('client_user', 'backend_system', 'ai_provider')",
            name=op.f("ck_ai_conversation_messages_author_origin_valid"),
        ),
        sa.CheckConstraint(
            "(author_origin = 'client_user' AND role = 'user') OR "
            "(author_origin IN ('backend_system', 'ai_provider') AND role IN ('system', 'assistant', 'tool'))",
            name=op.f("ck_ai_conversation_messages_role_matches_author_origin"),
        ),
        sa.CheckConstraint(
            "token_count IS NULL OR token_count >= 0",
            name=op.f("ck_ai_conversation_messages_token_count_non_negative"),
        ),
        sa.CheckConstraint(
            "latency_ms IS NULL OR latency_ms >= 0",
            name=op.f("ck_ai_conversation_messages_latency_ms_non_negative"),
        ),
        sa.ForeignKeyConstraint(
            ["conversation_id", "user_id"],
            ["ai_conversations.id", "ai_conversations.user_id"],
            name="fk_ai_conversation_messages_conversation_user",
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_ai_conversation_messages_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_ai_conversation_messages")),
    )
    op.create_index(
        "ix_ai_conversation_messages_conversation_created_at",
        "ai_conversation_messages",
        ["conversation_id", "created_at"],
        unique=False,
    )
    op.create_index(
        "ix_ai_conversation_messages_user_id",
        "ai_conversation_messages",
        ["user_id"],
        unique=False,
    )

    # 17. user_settings
    op.create_table(
        "user_settings",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column(
            "theme_palette",
            sa.String(length=24),
            server_default=sa.text("'olive'"),
            nullable=False,
        ),
        sa.Column(
            "theme_mode",
            sa.String(length=16),
            server_default=sa.text("'system'"),
            nullable=False,
        ),
        sa.Column(
            "language_code",
            sa.String(length=5),
            server_default=sa.text("'en'"),
            nullable=False,
        ),
        sa.Column(
            "kibo_visible",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
        sa.Column(
            "kibo_contextual_tips_enabled",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
        sa.Column(
            "kibo_celebrations_enabled",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
        sa.Column(
            "kibo_prompt_style",
            sa.String(length=24),
            server_default=sa.text("'supportive'"),
            nullable=False,
        ),
        sa.Column(
            "workout_rest_timer_sound_enabled",
            sa.Boolean(),
            server_default=sa.text("true"),
            nullable=False,
        ),
        sa.Column(
            "workout_default_rest_seconds",
            sa.Integer(),
            server_default=sa.text("90"),
            nullable=False,
        ),
        sa.Column(
            "hydration_reminders_enabled",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column(
            "meal_logging_reminders_enabled",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column(
            "ai_provider_mode",
            sa.String(length=32),
            server_default=sa.text("'calori_cloud'"),
            nullable=False,
        ),
        sa.Column(
            "ai_byok_key_configured",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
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
        sa.CheckConstraint(
            "theme_palette IN ('olive', 'cyan', 'orange', 'purple')",
            name=op.f("ck_user_settings_theme_palette_valid"),
        ),
        sa.CheckConstraint(
            "theme_mode IN ('system', 'light', 'dark')",
            name=op.f("ck_user_settings_theme_mode_valid"),
        ),
        sa.CheckConstraint(
            "language_code IN ('en', 'tr')",
            name=op.f("ck_user_settings_language_code_valid"),
        ),
        sa.CheckConstraint(
            "kibo_prompt_style IN ('supportive', 'concise', 'playful', 'coaching')",
            name=op.f("ck_user_settings_kibo_prompt_style_valid"),
        ),
        sa.CheckConstraint(
            "workout_default_rest_seconds >= 0 AND workout_default_rest_seconds <= 900",
            name=op.f("ck_user_settings_workout_default_rest_seconds_range"),
        ),
        sa.CheckConstraint(
            "ai_provider_mode IN ('calori_cloud', 'byok_openai', 'byok_gemini', 'byok_anthropic', 'local_mock')",
            name=op.f("ck_user_settings_ai_provider_mode_valid"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_user_settings_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_user_settings")),
        sa.UniqueConstraint("user_id", name="uq_user_settings_user_id"),
    )

    # 18. user_subscriptions
    op.create_table(
        "user_subscriptions",
        sa.Column("id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column("user_id", sa.Uuid(as_uuid=True), nullable=False),
        sa.Column(
            "plan_tier",
            sa.String(length=20),
            server_default=sa.text("'free'"),
            nullable=False,
        ),
        sa.Column(
            "status",
            sa.String(length=20),
            server_default=sa.text("'active'"),
            nullable=False,
        ),
        sa.Column(
            "billing_provider",
            sa.String(length=24),
            server_default=sa.text("'none'"),
            nullable=False,
        ),
        sa.Column("external_subscription_id", sa.String(length=128), nullable=True),
        sa.Column("current_period_start", sa.DateTime(timezone=True), nullable=True),
        sa.Column("current_period_end", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "cancel_at_period_end",
            sa.Boolean(),
            server_default=sa.text("false"),
            nullable=False,
        ),
        sa.Column(
            "ai_daily_request_quota",
            sa.Integer(),
            server_default=sa.text("10"),
            nullable=False,
        ),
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
        sa.CheckConstraint(
            "plan_tier IN ('free', 'plus', 'pro')",
            name=op.f("ck_user_subscriptions_plan_tier_valid"),
        ),
        sa.CheckConstraint(
            "status IN ('active', 'trialing', 'past_due', 'cancelled', 'expired')",
            name=op.f("ck_user_subscriptions_status_valid"),
        ),
        sa.CheckConstraint(
            "billing_provider IN ('none', 'app_store', 'play_store', 'stripe', 'manual_grant')",
            name=op.f("ck_user_subscriptions_billing_provider_valid"),
        ),
        sa.CheckConstraint(
            "ai_daily_request_quota >= 0 AND ai_daily_request_quota <= 100000",
            name=op.f("ck_user_subscriptions_ai_daily_request_quota_range"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["user_profiles.id"],
            name=op.f("fk_user_subscriptions_user_id_user_profiles"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_user_subscriptions")),
        sa.UniqueConstraint("user_id", name="uq_user_subscriptions_user_id"),
    )

    # Conditional Supabase PostgreSQL auth.users FK and Row Level Security (RLS) policies
    bind = op.get_bind()
    if bind.dialect.name == "postgresql":
        op.execute(sa.text(build_supabase_conditional_do_block()))


def downgrade() -> None:
    """Drop all 18 CALORI domain tables and indexes in reverse dependency order."""
    op.drop_table("user_subscriptions")
    op.drop_table("user_settings")

    op.drop_index(
        "ix_ai_conversation_messages_user_id",
        table_name="ai_conversation_messages",
    )
    op.drop_index(
        "ix_ai_conversation_messages_conversation_created_at",
        table_name="ai_conversation_messages",
    )
    op.drop_table("ai_conversation_messages")

    op.drop_index(
        "ix_ai_conversations_user_last_message_at",
        table_name="ai_conversations",
    )
    op.drop_table("ai_conversations")

    op.drop_index(
        "ix_calorie_target_recommendations_user_status_date",
        table_name="calorie_target_recommendations",
    )
    op.drop_table("calorie_target_recommendations")

    op.drop_index(
        "ix_energy_estimates_user_estimate_date",
        table_name="energy_estimates",
    )
    op.drop_table("energy_estimates")

    op.drop_index(
        "ix_weight_measurements_user_log_date",
        table_name="weight_measurements",
    )
    op.drop_table("weight_measurements")

    op.drop_index(
        "ix_workout_sets_user_id",
        table_name="workout_sets",
    )
    op.drop_index(
        "ix_workout_sets_exercise_set_number",
        table_name="workout_sets",
    )
    op.drop_table("workout_sets")

    op.drop_index(
        "ix_workout_session_exercises_user_id",
        table_name="workout_session_exercises",
    )
    op.drop_index(
        "ix_workout_session_exercises_session_order",
        table_name="workout_session_exercises",
    )
    op.drop_table("workout_session_exercises")

    op.drop_index(
        "ix_workout_sessions_user_status",
        table_name="workout_sessions",
    )
    op.drop_index(
        "ix_workout_sessions_user_started_at",
        table_name="workout_sessions",
    )
    op.drop_index(
        "uq_workout_sessions_one_active_per_user",
        table_name="workout_sessions",
    )
    op.drop_table("workout_sessions")

    op.drop_index(
        "ix_exercises_created_by_user",
        table_name="exercises",
    )
    op.drop_index(
        "ix_exercises_equipment",
        table_name="exercises",
    )
    op.drop_index(
        "ix_exercises_primary_muscle_group",
        table_name="exercises",
    )
    op.drop_table("exercises")

    op.drop_index(
        "ix_meal_entries_user_logged_at",
        table_name="meal_entries",
    )
    op.drop_index(
        "ix_meal_entries_nutrition_day_meal_type",
        table_name="meal_entries",
    )
    op.drop_table("meal_entries")

    op.drop_index(
        "ix_ai_food_analyses_user_status_created",
        table_name="ai_food_analyses",
    )
    op.drop_table("ai_food_analyses")

    op.drop_index(
        "ix_nutrition_days_user_log_date",
        table_name="nutrition_days",
    )
    op.drop_table("nutrition_days")

    op.drop_index(
        "ix_food_catalog_items_created_by_user",
        table_name="food_catalog_items",
    )
    op.drop_index(
        "ix_food_catalog_items_category",
        table_name="food_catalog_items",
    )
    op.drop_table("food_catalog_items")

    op.drop_table("fitness_goals")

    op.drop_index(
        "ix_body_measurements_user_measured_at",
        table_name="body_measurements",
    )
    op.drop_table("body_measurements")

    op.drop_table("user_profiles")
