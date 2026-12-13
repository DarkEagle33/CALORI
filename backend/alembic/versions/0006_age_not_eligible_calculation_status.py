"""Phase 2.5.2: Add age_not_eligible to energy calculation snapshot statuses.

Revision ID: 0006_age_not_eligible_status
Revises: 0005_energy_snapshots_and_nutrition_completeness
Create Date: 2026-11-08 14:30:00.000000
"""

from __future__ import annotations

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

# revision identifiers, used by Alembic.
revision: str = "0006_age_not_eligible_status"
down_revision: str | None = "0005_energy_snapshots_and_nutrition_completeness"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    if not is_sqlite:
        op.drop_constraint(op.f("ck_snapshot_calculation_status"), "energy_calculation_snapshots", type_="check")
        op.create_check_constraint(
            op.f("ck_snapshot_calculation_status"),
            "energy_calculation_snapshots",
            "calculation_status IN ('complete', 'partial_ree_only', 'insufficient_demographics', 'insufficient_activity_model', 'insufficient_evidence', 'uncalibrated', 'age_not_eligible')",
        )


def downgrade() -> None:
    bind = op.get_bind()
    is_sqlite = bind.dialect.name == "sqlite"

    if not is_sqlite:
        op.drop_constraint(op.f("ck_snapshot_calculation_status"), "energy_calculation_snapshots", type_="check")
        op.create_check_constraint(
            op.f("ck_snapshot_calculation_status"),
            "energy_calculation_snapshots",
            "calculation_status IN ('complete', 'partial_ree_only', 'insufficient_demographics', 'insufficient_activity_model', 'insufficient_evidence', 'uncalibrated')",
        )
