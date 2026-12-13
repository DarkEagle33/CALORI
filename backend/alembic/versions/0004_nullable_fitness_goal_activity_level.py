"""Phase 2.6: Nullable fitness_goals.activity_level and updated constraint.

Revision ID: 0004_nullable_fitness_goal_activity_level
Revises: 0003_activity_profile_and_baseline_identity
Create Date: 2026-11-07 16:30:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "0004_nullable_fitness_goal_activity_level"
down_revision: str | None = "0003_activity_profile_and_baseline_identity"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    with op.batch_alter_table("fitness_goals", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_fitness_goals_activity_level_valid"), type_="check")
        batch_op.alter_column(
            "activity_level",
            existing_type=sa.String(length=24),
            nullable=True,
            server_default=None,
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_activity_level_valid"),
            "activity_level IS NULL OR activity_level IN ('sedentary', 'lightly_active', 'moderately_active', 'very_active', 'extremely_active')",
        )


def downgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    # Backfill existing NULLs to 'sedentary' before re-enforcing NOT NULL constraint
    op.execute(
        "UPDATE fitness_goals SET activity_level = 'sedentary' WHERE activity_level IS NULL"
    )

    with op.batch_alter_table("fitness_goals", recreate="always" if is_sqlite else "auto") as batch_op:
        batch_op.drop_constraint(op.f("ck_fitness_goals_activity_level_valid"), type_="check")
        batch_op.alter_column(
            "activity_level",
            existing_type=sa.String(length=24),
            nullable=False,
            server_default=None,
        )
        batch_op.create_check_constraint(
            op.f("ck_fitness_goals_activity_level_valid"),
            "activity_level IN ('sedentary', 'lightly_active', 'moderately_active', 'very_active', 'extremely_active')",
        )
