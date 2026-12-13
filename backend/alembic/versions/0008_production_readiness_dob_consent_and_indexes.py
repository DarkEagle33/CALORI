"""Phase 4: Add exact date_of_birth (18+), KVKK AI vision consent columns, and performance indexes.

Revision ID: 0008_prod_dob_consent_indexes
Revises: 0007_ai_vision_multi_item_analysis
Create Date: 2026-11-20 10:00:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "0008_prod_dob_consent_indexes"
down_revision: str | None = "0007_ai_vision_multi_item_analysis"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    bind = op.get_bind()
    is_pg = bind.dialect.name == "postgresql"

    # 1. Exact Date of Birth on user_profiles (nullable for backward compatibility with existing profiles)
    op.add_column(
        "user_profiles",
        sa.Column("date_of_birth", sa.Date(), nullable=True),
    )

    if is_pg:
        # Structural immutable bounds only; exact 18+ age eligibility is enforced by backend server UTC date.
        op.create_check_constraint(
            "date_of_birth_bounds",
            "user_profiles",
            "date_of_birth IS NULL OR (date_of_birth >= DATE '1900-01-01' AND date_of_birth <= DATE '2100-01-01')",
        )

    # 2. KVKK Art. 9 explicit AI Vision opt-in consent on user_settings
    op.add_column(
        "user_settings",
        sa.Column(
            "ai_vision_consent_granted",
            sa.Boolean(),
            nullable=False,
            server_default=sa.text("false"),
        ),
    )
    op.add_column(
        "user_settings",
        sa.Column(
            "ai_vision_consent_at",
            sa.DateTime(timezone=True),
            nullable=True,
        ),
    )
    op.add_column(
        "user_settings",
        sa.Column(
            "ai_vision_consent_version",
            sa.String(length=32),
            nullable=True,
        ),
    )

    # 3. PostgreSQL performance indexes (trigram fuzzy catalog search + hot query paths)
    if is_pg:
        op.execute("CREATE EXTENSION IF NOT EXISTS pg_trgm;")
        op.execute(
            "CREATE INDEX IF NOT EXISTS ix_food_catalog_items_name_en_trgm "
            "ON food_catalog_items USING gin (name_en gin_trgm_ops);"
        )
        op.execute(
            "CREATE INDEX IF NOT EXISTS ix_food_catalog_items_name_tr_trgm "
            "ON food_catalog_items USING gin (name_tr gin_trgm_ops);"
        )
        op.execute(
            "CREATE INDEX IF NOT EXISTS ix_meal_entries_user_nutrition_day "
            "ON meal_entries (user_id, nutrition_day_id);"
        )


def downgrade() -> None:
    bind = op.get_bind()
    is_pg = bind.dialect.name == "postgresql"

    if is_pg:
        op.execute("DROP INDEX IF EXISTS ix_meal_entries_user_nutrition_day;")
        op.execute("DROP INDEX IF EXISTS ix_food_catalog_items_name_tr_trgm;")
        op.execute("DROP INDEX IF EXISTS ix_food_catalog_items_name_en_trgm;")
        op.drop_constraint(
            "date_of_birth_bounds",
            "user_profiles",
            type_="check",
        )

    op.drop_column("user_settings", "ai_vision_consent_version")
    op.drop_column("user_settings", "ai_vision_consent_at")
    op.drop_column("user_settings", "ai_vision_consent_granted")
    op.drop_column("user_profiles", "date_of_birth")
