"""Snapshot persistence design and immutable audit models for the CALORI Energy Engine."""

from __future__ import annotations

from dataclasses import dataclass, asdict
from datetime import datetime
from decimal import Decimal
import json
from typing import Any
import uuid

from app.models.base import utc_now


@dataclass(frozen=True)
class EnergyCalculationSnapshotSchema:
    """Proposed immutable calculation snapshot design.

    Guarantees forensic auditability and user privacy:
    - Immutable once inserted (no UPDATE or DELETE operations permitted).
    - Captures exact demographic and activity inputs at the time of calculation.
    - Captures formula names, parameter versions, and calculation statuses.
    - Governed by PostgreSQL Row Level Security (RLS) on user_id.
    """

    id: uuid.UUID
    user_id: uuid.UUID
    snapshot_timestamp: datetime
    calculation_version: str
    calculation_status: str
    formula_name: str
    parameter_versions: str
    input_demographics: dict[str, Any]
    input_activity: dict[str, Any]
    input_nutrition: dict[str, Any]
    output_bmr_kcal: int | None
    output_activity_tdee_kcal: int | None
    output_adaptive_tdee_kcal: int | None
    output_effective_tdee_kcal: int | None
    uncertainty_min_kcal: int | None
    uncertainty_max_kcal: int | None
    confidence_level: str

    @classmethod
    def create(
        cls,
        user_id: uuid.UUID,
        calculation_version: str,
        calculation_status: str,
        formula_name: str,
        parameter_versions: str,
        input_demographics: dict[str, Any],
        input_activity: dict[str, Any],
        input_nutrition: dict[str, Any],
        output_bmr_kcal: int | None,
        output_activity_tdee_kcal: int | None,
        output_adaptive_tdee_kcal: int | None,
        output_effective_tdee_kcal: int | None,
        uncertainty_min_kcal: int | None,
        uncertainty_max_kcal: int | None,
        confidence_level: str,
    ) -> EnergyCalculationSnapshotSchema:
        return cls(
            id=uuid.uuid4(),
            user_id=user_id,
            snapshot_timestamp=utc_now(),
            calculation_version=calculation_version,
            calculation_status=calculation_status,
            formula_name=formula_name,
            parameter_versions=parameter_versions,
            input_demographics=input_demographics,
            input_activity=input_activity,
            input_nutrition=input_nutrition,
            output_bmr_kcal=output_bmr_kcal,
            output_activity_tdee_kcal=output_activity_tdee_kcal,
            output_adaptive_tdee_kcal=output_adaptive_tdee_kcal,
            output_effective_tdee_kcal=output_effective_tdee_kcal,
            uncertainty_min_kcal=uncertainty_min_kcal,
            uncertainty_max_kcal=uncertainty_max_kcal,
            confidence_level=confidence_level,
        )

    def to_json_dict(self) -> dict[str, Any]:
        return {
            "id": str(self.id),
            "user_id": str(self.user_id),
            "snapshot_timestamp": self.snapshot_timestamp.isoformat(),
            "calculation_version": self.calculation_version,
            "calculation_status": self.calculation_status,
            "formula_name": self.formula_name,
            "parameter_versions": self.parameter_versions,
            "input_demographics": self.input_demographics,
            "input_activity": self.input_activity,
            "input_nutrition": self.input_nutrition,
            "output_bmr_kcal": self.output_bmr_kcal,
            "output_activity_tdee_kcal": self.output_activity_tdee_kcal,
            "output_adaptive_tdee_kcal": self.output_adaptive_tdee_kcal,
            "output_effective_tdee_kcal": self.output_effective_tdee_kcal,
            "uncertainty_min_kcal": self.uncertainty_min_kcal,
            "uncertainty_max_kcal": self.uncertainty_max_kcal,
            "confidence_level": self.confidence_level,
        }


# Proposed PostgreSQL 17 DDL Specification for Phase 2.2 / Approved Migration
PROPOSED_SNAPSHOT_TABLE_DDL = """
CREATE TABLE IF NOT EXISTS energy_calculation_snapshots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES user_profiles(id) ON DELETE CASCADE,
    snapshot_timestamp TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now()),
    calculation_version VARCHAR(32) NOT NULL,
    calculation_status VARCHAR(32) NOT NULL,
    formula_name VARCHAR(64) NOT NULL,
    parameter_versions VARCHAR(128) NOT NULL,
    input_demographics JSONB NOT NULL,
    input_activity JSONB NOT NULL,
    input_nutrition JSONB NOT NULL,
    output_bmr_kcal INTEGER,
    output_activity_tdee_kcal INTEGER,
    output_adaptive_tdee_kcal INTEGER,
    output_effective_tdee_kcal INTEGER,
    uncertainty_min_kcal INTEGER,
    uncertainty_max_kcal INTEGER,
    confidence_level VARCHAR(24) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc', now()),
    CONSTRAINT ck_snapshot_calculation_status CHECK (calculation_status IN ('complete', 'partial_ree_only', 'insufficient_demographics', 'insufficient_activity_model', 'insufficient_evidence', 'uncalibrated')),
    CONSTRAINT ck_snapshot_confidence_level CHECK (confidence_level IN ('insufficient_data', 'low', 'medium', 'high')),
    CONSTRAINT ck_snapshot_bmr_range CHECK (output_bmr_kcal IS NULL OR (output_bmr_kcal >= 500 AND output_bmr_kcal <= 6000)),
    CONSTRAINT ck_snapshot_activity_tdee_range CHECK (output_activity_tdee_kcal IS NULL OR (output_activity_tdee_kcal >= 600 AND output_activity_tdee_kcal <= 10000)),
    CONSTRAINT ck_snapshot_effective_tdee_range CHECK (output_effective_tdee_kcal IS NULL OR (output_effective_tdee_kcal >= 600 AND output_effective_tdee_kcal <= 10000)),
    CONSTRAINT ck_snapshot_uncertainty_min_range CHECK (uncertainty_min_kcal IS NULL OR (uncertainty_min_kcal >= 0 AND uncertainty_min_kcal <= 2000)),
    CONSTRAINT ck_snapshot_uncertainty_max_range CHECK (uncertainty_max_kcal IS NULL OR (uncertainty_max_kcal >= 0 AND uncertainty_max_kcal <= 2000))
);

CREATE INDEX IF NOT EXISTS ix_energy_calculation_snapshots_user_time
    ON energy_calculation_snapshots (user_id, snapshot_timestamp DESC);

ALTER TABLE energy_calculation_snapshots ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can only read own calculation snapshots"
    ON energy_calculation_snapshots
    FOR SELECT
    USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own calculation snapshots"
    ON energy_calculation_snapshots
    FOR INSERT
    WITH CHECK (auth.uid() = user_id);

-- Enforce database-level immutability: block client-side UPDATE and direct DELETE
CREATE POLICY "Snapshots are immutable - no updates allowed"
    ON energy_calculation_snapshots
    FOR UPDATE
    USING (false);

CREATE POLICY "Snapshots are immutable - no client deletes allowed"
    ON energy_calculation_snapshots
    FOR DELETE
    USING (false);

-- Architectural Note on Cascade Deletion & PostgreSQL 17 RLS:
-- Account deletion via user_profiles CASCADE is preserved at table foreign key constraint level.
-- Under PostgreSQL 17, when RLS is active on child tables with ON DELETE CASCADE, parent deletes
-- by non-superuser roles without table bypass require DELETE permission. Application deletion
-- flows for account GDPR removal must execute in privileged service-role context (or database
-- administrative trigger) to ensure parent CASCADE cleans up snapshot history safely.
"""
