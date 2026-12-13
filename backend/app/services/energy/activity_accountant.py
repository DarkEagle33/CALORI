"""Activity accounting and deduplication service for the CALORI Energy Engine."""

from __future__ import annotations

from datetime import date
from decimal import Decimal
from typing import TYPE_CHECKING, Any, Sequence

from app.services.energy.models import (
    ActivityAccountingResult,
    ActivityObservationState,
    EnergySemantics,
)

if TYPE_CHECKING:
    from app.models.activity import DailyActivityLog, UserActivityProfile
    from app.models.workout import WorkoutSession

SOURCE_PRIORITY = ("apple_health", "health_connect", "garmin", "fitbit", "manual")


class ActivityAccountant:
    """Enforces the Single-Source Exclusivity Hierarchy, validation rules, and tripartite observation states.

    Cardinal Rules:
    - Missing workout records do NOT establish confirmed rest.
    - Missing wearable data does NOT establish zero activity.
    - Missing data must never be inferred as unrecorded active.
    - Steps are activity volume indicators and are never converted into additive calories.
    - UserActivityProfile fields are not converted into kcal until an approved mathematical model exists.
    - Overlapping wearable 24h active energy and workout sessions are never added together.
    - Gross workout energy is NEVER silently treated as net energy.
    - Guard against negative calories, invalid timestamps, and invalid durations.
    """

    @staticmethod
    def validate_workout_session(session: WorkoutSession) -> list[str]:
        """Validate workout session data integrity."""
        errors: list[str] = []
        if session.estimated_calories_burned_kcal is not None and session.estimated_calories_burned_kcal < 0:
            errors.append(f"workout_{session.id}_negative_calories")

        if session.started_at and getattr(session, "completed_at", None):
            if session.completed_at < session.started_at:
                errors.append(f"workout_{session.id}_impossible_timestamps")

        duration = getattr(session, "active_duration_seconds", None)
        if duration is None:
            duration = getattr(session, "duration_seconds", None)
        if duration is not None:
            if duration <= 0 or duration > 86400:  # > 24h
                errors.append(f"workout_{session.id}_impossible_duration")

        return errors

    @staticmethod
    def validate_activity_log(log: DailyActivityLog) -> list[str]:
        """Validate daily activity log data integrity."""
        errors: list[str] = []
        log_id = getattr(log, "id", "unknown")
        gross = getattr(log, "gross_energy_kcal", None)
        if gross is not None and gross < Decimal("0.0"):
            errors.append(f"activity_log_{log_id}_negative_calories")

        duration = getattr(log, "duration_minutes", None)
        cat = getattr(log, "activity_category", None)
        if duration is not None and cat != "steps":
            if duration <= 0 or duration > 1440:
                errors.append(f"activity_log_{log_id}_impossible_duration")

        s_at = getattr(log, "started_at", None)
        e_at = getattr(log, "ended_at", None)
        if s_at and e_at:
            if e_at < s_at:
                errors.append(f"activity_log_{log_id}_impossible_timestamps")

        return errors

    @classmethod
    def evaluate_daily_observation(
        cls,
        log_date: date,
        workout_sessions: Sequence[WorkoutSession] | None = None,
        daily_logs: Sequence[DailyActivityLog] | None = None,
        user_activity_profile: UserActivityProfile | None = None,
        explicit_rest_declared: bool = False,
    ) -> ActivityAccountingResult:
        """Classify daily activity state and extract non-overlapping energy metadata."""
        has_profile = user_activity_profile is not None
        validation_errors: list[str] = []

        # Validate workouts
        for w in (workout_sessions or []):
            validation_errors.extend(cls.validate_workout_session(w))

        # Validate logs
        for l in (daily_logs or []):
            validation_errors.extend(cls.validate_activity_log(l))

        # 1. Confirmed Rest: Requires explicit user affirmation or structured recovery protocol
        if explicit_rest_declared:
            return ActivityAccountingResult(
                observation_state=ActivityObservationState.CONFIRMED_REST,
                source="user_confirmed_rest",
                gross_energy_kcal=Decimal("0.0"),
                net_energy_kcal=Decimal("0.0"),
                is_net_available=True,
                energy_semantics=EnergySemantics.CONFIRMED_ZERO,
                step_count=None,
                has_structured_profile=has_profile,
                has_approved_energy_model=False,
                validation_errors=tuple(validation_errors),
                source_metadata={"declared_rest": True},
                notes="Confirmed rest day declared explicitly by user; non-exercise baseline applies.",
            )

        # 2. Check recorded activity sources
        active_workouts = [
            w for w in (workout_sessions or [])
            if w.status == "completed" and (
                (w.started_at and w.started_at.date() == log_date)
                or (getattr(w, "completed_at", None) and w.completed_at.date() == log_date)
            )
        ]

        active_logs = [
            l for l in (daily_logs or [])
            if l.log_date == log_date and l.dedup_status != "duplicate" and l.source_deleted_at is None
        ]

        # Check for wearable 24h active energy
        wearable_24h_logs = [
            l for l in active_logs
            if l.source in ("apple_health", "health_connect", "garmin", "fitbit")
            and l.activity_category == "daily_active_energy"
            and l.gross_energy_kcal is not None
        ]

        # Check for pedometer step counts
        step_logs = [
            l for l in active_logs
            if l.activity_category == "steps" and l.duration_minutes is not None
        ]

        # MODE A: Wearable 24h Active Energy Dominant
        if wearable_24h_logs:
            # Multi-source priority deduplication
            def sort_key(item: DailyActivityLog) -> int:
                try:
                    return SOURCE_PRIORITY.index(item.source)
                except ValueError:
                    return 99

            sorted_wearable = sorted(wearable_24h_logs, key=sort_key)
            primary_log = sorted_wearable[0]
            wearable_energy = primary_log.gross_energy_kcal
            step_count = primary_log.duration_minutes if primary_log.activity_category == "steps" else None

            # Collect source metadata
            source_meta: dict[str, Any] = {
                "source": primary_log.source,
                "log_id": str(primary_log.id),
                "total_wearable_candidates": len(sorted_wearable),
            }
            if len(sorted_wearable) > 1:
                source_meta["conflicting_sources"] = [l.source for l in sorted_wearable[1:]]

            return ActivityAccountingResult(
                observation_state=ActivityObservationState.ACTIVITY_RECORDED,
                source=f"wearable_24h_{primary_log.source}",
                gross_energy_kcal=wearable_energy,
                net_energy_kcal=wearable_energy,  # Wearable active energy is net expenditure above basal
                is_net_available=True,
                energy_semantics=EnergySemantics.WEARABLE_ACTIVE,
                step_count=step_count,
                has_structured_profile=has_profile,
                has_approved_energy_model=False,
                validation_errors=tuple(validation_errors),
                source_metadata=source_meta,
                notes=(
                    f"24h active energy ingested from {primary_log.source}. "
                    "Single-source exclusivity enforced: workout sessions and steps are not added."
                ),
            )

        # MODE B: Structured Workout Sessions Dominant
        if active_workouts:
            workout_gross = sum(
                (Decimal(str(w.estimated_calories_burned_kcal)) for w in active_workouts if w.estimated_calories_burned_kcal and w.estimated_calories_burned_kcal > 0),
                Decimal("0.0"),
            )
            return ActivityAccountingResult(
                observation_state=ActivityObservationState.ACTIVITY_RECORDED,
                source="workout_sessions",
                gross_energy_kcal=workout_gross if workout_gross > 0 else None,
                net_energy_kcal=None,  # Gross workout energy is NEVER silently treated as net without approved basal subtraction
                is_net_available=False,
                energy_semantics=EnergySemantics.GROSS_EXERCISE,
                step_count=None,
                has_structured_profile=has_profile,
                has_approved_energy_model=False,
                validation_errors=tuple(validation_errors),
                source_metadata={
                    "completed_workout_count": len(active_workouts),
                    "workout_ids": [str(w.id) for w in active_workouts],
                },
                notes=(
                    f"{len(active_workouts)} completed workout session(s) recorded on {log_date}. "
                    "Workout gross energy recorded; net energy unavailable without approved clinical basal subtraction formula."
                ),
            )

        # MODE C: Pedometer Steps Present (Volume Indicator Only)
        if step_logs:
            total_steps = sum((l.duration_minutes for l in step_logs if l.duration_minutes and l.duration_minutes > 0), 0)
            return ActivityAccountingResult(
                observation_state=ActivityObservationState.ACTIVITY_RECORDED,
                source="pedometer_steps",
                gross_energy_kcal=None,
                net_energy_kcal=None,  # Steps are NEVER converted into additive kcal in Phase 2.2
                is_net_available=False,
                energy_semantics=EnergySemantics.UNKNOWN,
                step_count=total_steps,
                has_structured_profile=has_profile,
                has_approved_energy_model=False,
                validation_errors=tuple(validation_errors),
                source_metadata={"step_logs_count": len(step_logs)},
                notes=(
                    f"Step count {total_steps} recorded as activity volume indicator. "
                    "No additive calorie estimation applied."
                ),
            )

        # MODE D: Activity Data Missing / Unknown
        notes = "No activity records or confirmed rest logged for this date. State is unknown."
        if has_profile:
            notes += (
                " UserActivityProfile exists, but structured profile conversion into kcal "
                "remains unapproved."
            )

        return ActivityAccountingResult(
            observation_state=ActivityObservationState.UNKNOWN,
            source="unknown",
            gross_energy_kcal=None,
            net_energy_kcal=None,
            is_net_available=False,
            energy_semantics=EnergySemantics.UNKNOWN,
            step_count=None,
            has_structured_profile=has_profile,
            has_approved_energy_model=False,
            validation_errors=tuple(validation_errors),
            source_metadata={},
            notes=notes,
        )
