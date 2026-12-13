"""Supabase PostgreSQL Row Level Security (RLS) policy definitions and migration helpers."""

from __future__ import annotations

ALL_CALORI_TABLES: tuple[str, ...] = (
    "user_profiles",
    "body_measurements",
    "fitness_goals",
    "food_catalog_items",
    "nutrition_days",
    "ai_food_analyses",
    "meal_entries",
    "exercises",
    "workout_sessions",
    "workout_session_exercises",
    "workout_sets",
    "weight_measurements",
    "energy_estimates",
    "calorie_target_recommendations",
    "ai_conversations",
    "ai_conversation_messages",
    "user_settings",
    "user_subscriptions",
)

STANDARD_USER_OWNED_TABLES: tuple[str, ...] = (
    "body_measurements",
    "fitness_goals",
    "nutrition_days",
    "ai_food_analyses",
    "meal_entries",
    "workout_sessions",
    "workout_session_exercises",
    "workout_sets",
    "weight_measurements",
    "energy_estimates",
    "calorie_target_recommendations",
    "ai_conversations",
    "user_settings",
)

SHARED_CATALOG_TABLES: tuple[str, ...] = (
    "food_catalog_items",
    "exercises",
)

PHASE_2_2_ENERGY_TABLES: tuple[str, ...] = (
    "energy_calculation_snapshots",
)

PHASE_3_4_VISION_TABLES: tuple[str, ...] = (
    "ai_food_analysis_items",
)


def build_supabase_rls_statements() -> list[str]:
    """Return raw PostgreSQL DDL statements enabling RLS and policies for all CALORI tables."""
    statements: list[str] = []

    # 1. Enable RLS on all tables
    for table_name in ALL_CALORI_TABLES:
        statements.append(f"ALTER TABLE {table_name} ENABLE ROW LEVEL SECURITY;")

    # 2. user_profiles (PK `id` matches `auth.uid()`)
    statements.extend(
        [
            "CREATE POLICY rls_user_profiles_select_own ON user_profiles "
            "FOR SELECT TO authenticated USING (id = auth.uid());",
            "CREATE POLICY rls_user_profiles_insert_own ON user_profiles "
            "FOR INSERT TO authenticated WITH CHECK (id = auth.uid());",
            "CREATE POLICY rls_user_profiles_update_own ON user_profiles "
            "FOR UPDATE TO authenticated USING (id = auth.uid()) WITH CHECK (id = auth.uid());",
            "CREATE POLICY rls_user_profiles_delete_own ON user_profiles "
            "FOR DELETE TO authenticated USING (id = auth.uid());",
        ]
    )

    # 3. Standard user-owned tables (`user_id = auth.uid()`)
    for table_name in STANDARD_USER_OWNED_TABLES:
        statements.extend(
            [
                f"CREATE POLICY rls_{table_name}_select_own ON {table_name} "
                "FOR SELECT TO authenticated USING (user_id = auth.uid());",
                f"CREATE POLICY rls_{table_name}_insert_own ON {table_name} "
                "FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());",
                f"CREATE POLICY rls_{table_name}_update_own ON {table_name} "
                "FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());",
                f"CREATE POLICY rls_{table_name}_delete_own ON {table_name} "
                "FOR DELETE TO authenticated USING (user_id = auth.uid());",
            ]
        )

    # 4. Shared catalog tables (global read + user custom item CRUD)
    for table_name in SHARED_CATALOG_TABLES:
        statements.extend(
            [
                f"CREATE POLICY rls_{table_name}_select_visible ON {table_name} "
                "FOR SELECT TO authenticated "
                "USING (created_by_user_id IS NULL OR created_by_user_id = auth.uid());",
                f"CREATE POLICY rls_{table_name}_insert_custom ON {table_name} "
                "FOR INSERT TO authenticated "
                "WITH CHECK (created_by_user_id = auth.uid());",
                f"CREATE POLICY rls_{table_name}_update_custom ON {table_name} "
                "FOR UPDATE TO authenticated "
                "USING (created_by_user_id = auth.uid()) "
                "WITH CHECK (created_by_user_id = auth.uid());",
                f"CREATE POLICY rls_{table_name}_delete_custom ON {table_name} "
                "FOR DELETE TO authenticated "
                "USING (created_by_user_id = auth.uid());",
            ]
        )

    # 5. ai_conversation_messages (clients may only insert role='user' with author_origin='client_user')
    statements.extend(
        [
            "CREATE POLICY rls_ai_conversation_messages_select_own ON ai_conversation_messages "
            "FOR SELECT TO authenticated USING (user_id = auth.uid());",
            "CREATE POLICY rls_ai_conversation_messages_insert_client_user ON ai_conversation_messages "
            "FOR INSERT TO authenticated "
            "WITH CHECK (user_id = auth.uid() AND author_origin = 'client_user' AND role = 'user');",
            "CREATE POLICY rls_ai_conversation_messages_delete_own ON ai_conversation_messages "
            "FOR DELETE TO authenticated USING (user_id = auth.uid());",
        ]
    )

    # 6. user_subscriptions (read-only for authenticated users; writes restricted to backend/service_role)
    statements.append(
        "CREATE POLICY rls_user_subscriptions_select_own ON user_subscriptions "
        "FOR SELECT TO authenticated USING (user_id = auth.uid());"
    )

    return statements


def build_supabase_conditional_do_block() -> str:
    """Return a PostgreSQL DO $$ block that applies auth.users FK and RLS when Supabase auth schema is present."""
    policy_lines = "\n        ".join(build_supabase_rls_statements())
    return f"""
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.tables
        WHERE table_schema = 'auth' AND table_name = 'users'
    ) THEN
        ALTER TABLE user_profiles
            ADD CONSTRAINT fk_user_profiles_id_auth_users
            FOREIGN KEY (id) REFERENCES auth.users (id) ON DELETE CASCADE;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_namespace
        WHERE nspname = 'auth'
    ) AND EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'authenticated'
    ) THEN
        {policy_lines}
    END IF;
END
$$;
""".strip()
