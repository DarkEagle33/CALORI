"""Phase 2.4 / Task 02.1: Database Schema Review and Hardening.

Revision ID: 0002_schema_hardening
Revises: 0001_initial_calori_schema
Create Date: 2026-11-04 12:00:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "0002_schema_hardening"
down_revision: str | None = "0001_initial_calori_schema"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    """Apply Task 02.1 schema review and hardening changes."""
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    # -------------------------------------------------------------------------
    # 1. user_profiles
    #    - Update defaults: preferred_theme_palette -> 'amber_warm', preferred_theme_mode -> 'light'
    #    - Make biological_sex nullable (only required when weight_based estimation is selected)
    #    - Update CHECK constraints for palettes, biological_sex
    # -------------------------------------------------------------------------
    with op.batch_alter_table("user_profiles", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_user_profiles_biological_sex_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_profiles_preferred_theme_palette_valid"), type_="check")

        batch_op.alter_column(
            "biological_sex",
            existing_type=sa.String(length=24),
            nullable=True,
            server_default=None,
        )
        batch_op.alter_column(
            "preferred_theme_palette",
            existing_type=sa.String(length=24),
            server_default=sa.text("'amber_warm'"),
        )
        batch_op.alter_column(
            "preferred_theme_mode",
            existing_type=sa.String(length=16),
            server_default=sa.text("'light'"),
        )

        batch_op.create_check_constraint(
            op.f("ck_user_profiles_biological_sex_valid"),
            "biological_sex IS NULL OR biological_sex IN ('female', 'male')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_profiles_preferred_theme_palette_valid"),
            "preferred_theme_palette IN ('green_natural', 'deep_blue', 'amber_warm', 'teal_turquoise')",
        )

    # -------------------------------------------------------------------------
    # 2. fitness_goals
    #    - Remove generic non-personalized defaults (2000 kcal, 140g protein, etc.)
    #    - Make targets nullable (uninitialized targets stay NULL)
    #    - Add targets_status and targets_confirmed_at
    #    - Align primary_goal, activity_level, goal_pace with Flutter domain enums
    # -------------------------------------------------------------------------
    with op.batch_alter_table("fitness_goals", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_fitness_goals_primary_goal_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_fitness_goals_activity_level_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_fitness_goals_goal_pace_valid"), type_="check")

        batch_op.add_column(
            sa.Column(
                "targets_status",
                sa.String(length=24),
                server_default=sa.text("'not_set'"),
                nullable=False,
            )
        )
        batch_op.add_column(
            sa.Column(
                "targets_confirmed_at",
                sa.DateTime(timezone=True),
                nullable=True,
            )
        )

        batch_op.alter_column(
            "daily_calorie_target_kcal",
            existing_type=sa.Integer(),
            nullable=True,
            server_default=None,
        )
        batch_op.alter_column(
            "daily_protein_target_grams",
            existing_type=sa.Integer(),
            nullable=True,
            server_default=None,
        )
        batch_op.alter_column(
            "daily_carbs_target_grams",
            existing_type=sa.Integer(),
            nullable=True,
            server_default=None,
        )
        batch_op.alter_column(
            "daily_fat_target_grams",
            existing_type=sa.Integer(),
            nullable=True,
            server_default=None,
        )
        batch_op.alter_column(
            "daily_water_target_ml",
            existing_type=sa.Integer(),
            nullable=True,
            server_default=None,
        )

        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_primary_goal_valid"),
            "primary_goal IN ('lose_weight', 'maintain_weight', 'gain_weight', 'build_muscle', 'improve_general_fitness')",
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_activity_level_valid"),
            "activity_level IN ('sedentary', 'lightly_active', 'moderately_active', 'very_active', 'extremely_active')",
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_goal_pace_valid"),
            "goal_pace IN ('gradual', 'steady', 'focused')",
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_targets_status_valid"),
            "targets_status IN ('not_set', 'user_set', 'recommendation_accepted', 'legacy_unconfirmed')",
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_targets_status_consistent"),
            "(targets_status = 'not_set' AND daily_calorie_target_kcal IS NULL "
            "AND daily_protein_target_grams IS NULL AND daily_carbs_target_grams IS NULL "
            "AND daily_fat_target_grams IS NULL AND targets_confirmed_at IS NULL) OR "
            "(targets_status IN ('user_set', 'recommendation_accepted') "
            "AND daily_calorie_target_kcal IS NOT NULL AND targets_confirmed_at IS NOT NULL) OR "
            "(targets_status = 'legacy_unconfirmed' AND targets_confirmed_at IS NULL)",
        )

    # -------------------------------------------------------------------------
    # 3. nutrition_days
    #    - Drop redundant index covered by uq_nutrition_days_user_date (user_id, log_date)
    # -------------------------------------------------------------------------
    op.drop_index("ix_nutrition_days_user_log_date", table_name="nutrition_days")

    # -------------------------------------------------------------------------
    # 4. ai_food_analyses
    #    - Add status/timestamp consistency CHECK constraint
    # -------------------------------------------------------------------------
    with op.batch_alter_table("ai_food_analyses", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.create_check_constraint(
            op.f("ck_ai_food_analyses_status_timestamps_consistent"),
            "(status = 'pending_confirmation' AND confirmed_at IS NULL AND discarded_at IS NULL) OR "
            "(status = 'confirmed' AND confirmed_at IS NOT NULL AND discarded_at IS NULL) OR "
            "(status = 'discarded' AND discarded_at IS NOT NULL AND confirmed_at IS NULL)",
        )

    # -------------------------------------------------------------------------
    # 5. meal_entries
    #    - Drop single-column foreign key to ai_food_analyses
    #    - Add composite foreign key: (ai_food_analysis_id, user_id) -> ai_food_analyses (id, user_id)
    #    - Add indexes on foreign keys
    # -------------------------------------------------------------------------
    with op.batch_alter_table("meal_entries", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("fk_meal_entries_ai_food_analysis_id_ai_food_analyses"), type_="foreignkey")
        batch_op.create_foreign_key(
            "fk_meal_entries_ai_food_analysis_user",
            "ai_food_analyses",
            ["ai_food_analysis_id", "user_id"],
            ["id", "user_id"],
            ondelete="NO ACTION",
        )
        batch_op.create_index("ix_meal_entries_food_catalog_item_id", ["food_catalog_item_id"], unique=False)
        batch_op.create_index("ix_meal_entries_ai_food_analysis_id", ["ai_food_analysis_id"], unique=False)

    # -------------------------------------------------------------------------
    # 6. exercises
    #    - Update category CHECK constraint to include core_stability
    # -------------------------------------------------------------------------
    with op.batch_alter_table("exercises", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_exercises_category_valid"), type_="check")
        batch_op.create_check_constraint(
            op.f("ck_exercises_category_valid"),
            "category IN ('compound_strength', 'isolation_strength', 'bodyweight', 'core_stability', 'cardio', 'mobility')",
        )

    # -------------------------------------------------------------------------
    # 7. workout_sessions
    #    - Add lifecycle timestamp consistency and sequencing CHECK constraints
    # -------------------------------------------------------------------------
    with op.batch_alter_table("workout_sessions", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_workout_sessions_completed_requires_timestamp"), type_="check")
        batch_op.drop_constraint(op.f("ck_workout_sessions_cancelled_requires_timestamp"), type_="check")
        batch_op.create_check_constraint(
            op.f("ck_workout_sessions_lifecycle_timestamps_consistent"),
            "(status = 'in_progress' AND completed_at IS NULL AND cancelled_at IS NULL) OR "
            "(status = 'completed' AND completed_at IS NOT NULL AND cancelled_at IS NULL) OR "
            "(status = 'cancelled' AND cancelled_at IS NOT NULL AND completed_at IS NULL)",
        )
        batch_op.create_check_constraint(
            op.f("ck_workout_sessions_completed_after_started"),
            "completed_at IS NULL OR completed_at >= started_at",
        )
        batch_op.create_check_constraint(
            op.f("ck_workout_sessions_cancelled_after_started"),
            "cancelled_at IS NULL OR cancelled_at >= started_at",
        )

    # -------------------------------------------------------------------------
    # 8. workout_session_exercises
    #    - Drop redundant index (workout_session_id, order_index)
    #    - Add index on exercise_id
    # -------------------------------------------------------------------------
    op.drop_index("ix_workout_session_exercises_session_order", table_name="workout_session_exercises")
    with op.batch_alter_table("workout_session_exercises", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.create_index("ix_workout_session_exercises_exercise_id", ["exercise_id"], unique=False)

    # -------------------------------------------------------------------------
    # 9. workout_sets
    #    - Drop redundant index (workout_session_exercise_id, set_number)
    #    - Add completion timestamp consistency CHECK constraint
    # -------------------------------------------------------------------------
    op.drop_index("ix_workout_sets_exercise_set_number", table_name="workout_sets")
    with op.batch_alter_table("workout_sets", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.create_check_constraint(
            op.f("ck_workout_sets_completion_timestamp_consistent"),
            "(is_completed = true AND completed_at IS NOT NULL) OR (is_completed = false AND completed_at IS NULL)",
        )

    # -------------------------------------------------------------------------
    # 10. weight_measurements & energy_estimates
    #     - Drop redundant indexes covered by unique constraints
    # -------------------------------------------------------------------------
    op.drop_index("ix_weight_measurements_user_log_date", table_name="weight_measurements")
    op.drop_index("ix_energy_estimates_user_estimate_date", table_name="energy_estimates")

    # -------------------------------------------------------------------------
    # 11. calorie_target_recommendations
    #     - Add status/timestamp consistency check & delta check
    #     - Add index on energy_estimate_id
    # -------------------------------------------------------------------------
    with op.batch_alter_table("calorie_target_recommendations", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_calorie_target_recommendations_responded_status_requires_timestamp"), type_="check")
        batch_op.create_check_constraint(
            op.f("ck_calorie_target_recommendations_responded_at_matches_status"),
            "(status = 'pending' AND responded_at IS NULL) OR (status != 'pending' AND responded_at IS NOT NULL)",
        )
        batch_op.create_check_constraint(
            op.f("ck_calorie_target_recommendations_delta_matches_targets"),
            "delta_kcal = recommended_calorie_target_kcal - current_calorie_target_kcal",
        )
        batch_op.create_index(
            "ix_calorie_target_recommendations_energy_estimate_id",
            ["energy_estimate_id"],
            unique=False,
        )

    # -------------------------------------------------------------------------
    # 12. user_settings
    #     - Align theme_palette, theme_mode, kibo_prompt_style, ai_provider_mode defaults & checks
    # -------------------------------------------------------------------------
    with op.batch_alter_table("user_settings", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_user_settings_theme_palette_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_settings_theme_mode_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_settings_kibo_prompt_style_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_settings_ai_provider_mode_valid"), type_="check")

        batch_op.alter_column(
            "theme_palette",
            existing_type=sa.String(length=24),
            server_default=sa.text("'amber_warm'"),
        )
        batch_op.alter_column(
            "theme_mode",
            existing_type=sa.String(length=16),
            server_default=sa.text("'light'"),
        )
        batch_op.alter_column(
            "kibo_prompt_style",
            existing_type=sa.String(length=24),
            server_default=sa.text("'friendly'"),
        )
        batch_op.alter_column(
            "ai_provider_mode",
            existing_type=sa.String(length=32),
            server_default=sa.text("'google_gemini'"),
        )

        batch_op.create_check_constraint(
            op.f("ck_user_settings_theme_palette_valid"),
            "theme_palette IN ('green_natural', 'deep_blue', 'amber_warm', 'teal_turquoise')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_settings_theme_mode_valid"),
            "theme_mode IN ('system', 'light', 'dark')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_settings_kibo_prompt_style_valid"),
            "kibo_prompt_style IN ('friendly', 'analytical', 'energetic', 'supportive')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_settings_ai_provider_mode_valid"),
            "ai_provider_mode IN ('google_gemini', 'openai', 'custom_api')",
        )

    # -------------------------------------------------------------------------
    # 13. user_subscriptions
    #     - Add subscription period ordering CHECK constraint
    #     - Add unique constraint on (billing_provider, external_subscription_id)
    # -------------------------------------------------------------------------
    with op.batch_alter_table("user_subscriptions", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.create_check_constraint(
            op.f("ck_user_subscriptions_period_end_after_start"),
            "current_period_start IS NULL OR current_period_end IS NULL OR current_period_end >= current_period_start",
        )
        batch_op.create_unique_constraint(
            "uq_user_subscriptions_provider_external_id",
            ["billing_provider", "external_subscription_id"],
        )


def downgrade() -> None:
    """Revert Task 02.1 schema review and hardening changes back to initial 0001 state."""
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    with op.batch_alter_table("user_subscriptions", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint("uq_user_subscriptions_provider_external_id", type_="unique")
        batch_op.drop_constraint(op.f("ck_user_subscriptions_period_end_after_start"), type_="check")

    with op.batch_alter_table("user_settings", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_user_settings_ai_provider_mode_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_settings_kibo_prompt_style_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_settings_theme_mode_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_settings_theme_palette_valid"), type_="check")

        batch_op.alter_column(
            "ai_provider_mode",
            existing_type=sa.String(length=32),
            server_default=sa.text("'calori_cloud'"),
        )
        batch_op.alter_column(
            "kibo_prompt_style",
            existing_type=sa.String(length=24),
            server_default=sa.text("'supportive'"),
        )
        batch_op.alter_column(
            "theme_mode",
            existing_type=sa.String(length=16),
            server_default=sa.text("'system'"),
        )
        batch_op.alter_column(
            "theme_palette",
            existing_type=sa.String(length=24),
            server_default=sa.text("'olive'"),
        )

        batch_op.create_check_constraint(
            op.f("ck_user_settings_theme_palette_valid"),
            "theme_palette IN ('olive', 'cyan', 'orange', 'purple')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_settings_theme_mode_valid"),
            "theme_mode IN ('system', 'light', 'dark')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_settings_kibo_prompt_style_valid"),
            "kibo_prompt_style IN ('supportive', 'concise', 'playful', 'coaching')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_settings_ai_provider_mode_valid"),
            "ai_provider_mode IN ('calori_cloud', 'byok_openai', 'byok_gemini', 'byok_anthropic', 'local_mock')",
        )

    with op.batch_alter_table("calorie_target_recommendations", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_index("ix_calorie_target_recommendations_energy_estimate_id")
        batch_op.drop_constraint(op.f("ck_calorie_target_recommendations_delta_matches_targets"), type_="check")
        batch_op.drop_constraint(op.f("ck_calorie_target_recommendations_responded_at_matches_status"), type_="check")
        batch_op.create_check_constraint(
            op.f("ck_calorie_target_recommendations_responded_status_requires_timestamp"),
            "status = 'pending' OR responded_at IS NOT NULL",
        )

    op.create_index("ix_energy_estimates_user_estimate_date", "energy_estimates", ["user_id", "estimate_date"], unique=False)
    op.create_index("ix_weight_measurements_user_log_date", "weight_measurements", ["user_id", "log_date"], unique=False)

    with op.batch_alter_table("workout_sets", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_workout_sets_completion_timestamp_consistent"), type_="check")
    op.create_index("ix_workout_sets_exercise_set_number", "workout_sets", ["workout_session_exercise_id", "set_number"], unique=False)

    with op.batch_alter_table("workout_session_exercises", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_index("ix_workout_session_exercises_exercise_id")
    op.create_index("ix_workout_session_exercises_session_order", "workout_session_exercises", ["workout_session_id", "order_index"], unique=False)

    with op.batch_alter_table("workout_sessions", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_workout_sessions_cancelled_after_started"), type_="check")
        batch_op.drop_constraint(op.f("ck_workout_sessions_completed_after_started"), type_="check")
        batch_op.drop_constraint(op.f("ck_workout_sessions_lifecycle_timestamps_consistent"), type_="check")
        batch_op.create_check_constraint(
            op.f("ck_workout_sessions_completed_requires_timestamp"),
            "status != 'completed' OR completed_at IS NOT NULL",
        )
        batch_op.create_check_constraint(
            op.f("ck_workout_sessions_cancelled_requires_timestamp"),
            "status != 'cancelled' OR cancelled_at IS NOT NULL",
        )

    with op.batch_alter_table("exercises", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_exercises_category_valid"), type_="check")
        batch_op.create_check_constraint(
            op.f("ck_exercises_category_valid"),
            "category IN ('compound_strength', 'isolation_strength', 'bodyweight', 'cardio', 'mobility')",
        )

    with op.batch_alter_table("meal_entries", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_index("ix_meal_entries_ai_food_analysis_id")
        batch_op.drop_index("ix_meal_entries_food_catalog_item_id")
        batch_op.drop_constraint("fk_meal_entries_ai_food_analysis_user", type_="foreignkey")
        batch_op.create_foreign_key(
            "fk_meal_entries_ai_food_analysis_id_ai_food_analyses",
            "ai_food_analyses",
            ["ai_food_analysis_id"],
            ["id"],
            ondelete="SET NULL",
        )

    with op.batch_alter_table("ai_food_analyses", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_ai_food_analyses_status_timestamps_consistent"), type_="check")

    op.create_index("ix_nutrition_days_user_log_date", "nutrition_days", ["user_id", "log_date"], unique=False)

    with op.batch_alter_table("fitness_goals", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_fitness_goals_targets_status_consistent"), type_="check")
        batch_op.drop_constraint(op.f("ck_fitness_goals_targets_status_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_fitness_goals_goal_pace_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_fitness_goals_activity_level_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_fitness_goals_primary_goal_valid"), type_="check")

        batch_op.alter_column(
            "daily_water_target_ml",
            existing_type=sa.Integer(),
            nullable=False,
            server_default=sa.text("2500"),
        )
        batch_op.alter_column(
            "daily_fat_target_grams",
            existing_type=sa.Integer(),
            nullable=False,
            server_default=sa.text("65"),
        )
        batch_op.alter_column(
            "daily_carbs_target_grams",
            existing_type=sa.Integer(),
            nullable=False,
            server_default=sa.text("200"),
        )
        batch_op.alter_column(
            "daily_protein_target_grams",
            existing_type=sa.Integer(),
            nullable=False,
            server_default=sa.text("140"),
        )
        batch_op.alter_column(
            "daily_calorie_target_kcal",
            existing_type=sa.Integer(),
            nullable=False,
            server_default=sa.text("2000"),
        )

        batch_op.drop_column("targets_confirmed_at")
        batch_op.drop_column("targets_status")

        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_goal_pace_valid"),
            "goal_pace IN ('conservative', 'steady', 'assertive')",
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_activity_level_valid"),
            "activity_level IN ('sedentary', 'lightly_active', 'moderately_active', 'very_active', 'extra_active')",
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_primary_goal_valid"),
            "primary_goal IN ('lose_fat', 'maintain_weight', 'build_muscle', 'recomposition')",
        )

    with op.batch_alter_table("user_profiles", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_user_profiles_preferred_theme_palette_valid"), type_="check")
        batch_op.drop_constraint(op.f("ck_user_profiles_biological_sex_valid"), type_="check")

        batch_op.alter_column(
            "preferred_theme_mode",
            existing_type=sa.String(length=16),
            server_default=sa.text("'system'"),
        )
        batch_op.alter_column(
            "preferred_theme_palette",
            existing_type=sa.String(length=24),
            server_default=sa.text("'olive'"),
        )
        batch_op.alter_column(
            "biological_sex",
            existing_type=sa.String(length=24),
            nullable=False,
            server_default=sa.text("'prefer_not_to_say'"),
        )

        batch_op.create_check_constraint(
            op.f("ck_user_profiles_preferred_theme_palette_valid"),
            "preferred_theme_palette IN ('olive', 'cyan', 'orange', 'purple')",
        )
        batch_op.create_check_constraint(
            op.f("ck_user_profiles_biological_sex_valid"),
            "biological_sex IN ('male', 'female', 'other', 'prefer_not_to_say')",
        )
