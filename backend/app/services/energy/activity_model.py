"""Scientific Activity Energy Model based on Ainsworth Compendium and ACSM guidelines.

Distinguishes Gross vs. Net energy expenditure and provides a parameter injection
framework with strict approval lifecycle states (CANDIDATE, VALIDATED, APPROVED).

References:
- Ainsworth BE, et al. 2011 Compendium of Physical Activities: A second update of
  codes and MET values. Medicine & Science in Sports & Exercise.
- Heron L, et al. 2024 Adult Compendium of Physical Activities.
- ACSM's Guidelines for Exercise Testing and Prescription (11th ed).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from decimal import Decimal, ROUND_HALF_UP
from typing import TYPE_CHECKING, Sequence

from app.services.energy.models import ActivityParameterApprovalStatus

if TYPE_CHECKING:
    from app.models.activity import UserActivityProfile, UserActivityProfileSport


@dataclass(frozen=True)
class CompendiumActivityReference:
    """Standardized reference from Ainsworth Compendium of Physical Activities."""

    activity_code: str
    description: str
    met_gross_default: float
    met_gross_min: float
    met_gross_max: float


# Default scientific candidate references based on Ainsworth Compendium 2011/2024
DEFAULT_COMPENDIUM_REFERENCES: dict[str, CompendiumActivityReference] = {
    # Resistance training: 02052 (vigorous: 6.0 METs), 02054 (moderate: 3.5 METs)
    "resistance": CompendiumActivityReference(
        activity_code="02052/02054",
        description="Health club exercise, weight lifting / resistance training",
        met_gross_default=5.0,
        met_gross_min=3.5,
        met_gross_max=6.0,
    ),
    # Walking: 17170 (moderate: 3.5 METs), 17190 (brisk: 4.3 METs)
    "walking": CompendiumActivityReference(
        activity_code="17170/17190",
        description="Walking at moderate to brisk pace (2.8 - 3.8 mph)",
        met_gross_default=3.8,
        met_gross_min=3.0,
        met_gross_max=4.5,
    ),
    # General cardio: 12020 (running 5 mph: 8.3 METs) / aerobic general: 6.5 METs
    "cardio": CompendiumActivityReference(
        activity_code="12020/02010",
        description="General cardiovascular / aerobic conditioning",
        met_gross_default=7.0,
        met_gross_min=5.5,
        met_gross_max=9.0,
    ),
    # Sports catalog references
    "swimming": CompendiumActivityReference(
        activity_code="18310",
        description="Swimming, freestyle / laps, moderate effort",
        met_gross_default=6.0,
        met_gross_min=4.8,
        met_gross_max=8.0,
    ),
    "football": CompendiumActivityReference(
        activity_code="15610",
        description="Soccer / football, competitive or casual match",
        met_gross_default=7.0,
        met_gross_min=5.0,
        met_gross_max=10.0,
    ),
    "basketball": CompendiumActivityReference(
        activity_code="15055",
        description="Basketball, game / non-game practice",
        met_gross_default=6.5,
        met_gross_min=4.5,
        met_gross_max=8.0,
    ),
    "volleyball": CompendiumActivityReference(
        activity_code="15711",
        description="Volleyball, non-competitive / competitive play",
        met_gross_default=4.0,
        met_gross_min=3.0,
        met_gross_max=6.0,
    ),
    "tennis": CompendiumActivityReference(
        activity_code="15675",
        description="Tennis, general singles / doubles",
        met_gross_default=5.0,
        met_gross_min=4.0,
        met_gross_max=7.3,
    ),
    "badminton": CompendiumActivityReference(
        activity_code="15010",
        description="Badminton, social singles and doubles",
        met_gross_default=4.5,
        met_gross_min=3.5,
        met_gross_max=7.0,
    ),
    "running": CompendiumActivityReference(
        activity_code="12020",
        description="Running, 5 mph (12 min/mile) to 6 mph",
        met_gross_default=8.0,
        met_gross_min=6.0,
        met_gross_max=11.5,
    ),
    "cycling_outdoor": CompendiumActivityReference(
        activity_code="01015",
        description="Bicycling, general leisure to moderate pace",
        met_gross_default=6.8,
        met_gross_min=4.0,
        met_gross_max=10.0,
    ),
    "cycling_indoor": CompendiumActivityReference(
        activity_code="02015",
        description="Bicycling, stationary / RPM, moderate effort",
        met_gross_default=5.5,
        met_gross_min=3.5,
        met_gross_max=8.5,
    ),
    "yoga": CompendiumActivityReference(
        activity_code="02150",
        description="Yoga, Hatha / general flow",
        met_gross_default=2.5,
        met_gross_min=2.0,
        met_gross_max=4.0,
    ),
    "pilates": CompendiumActivityReference(
        activity_code="02200",
        description="Pilates, general mat work",
        met_gross_default=3.0,
        met_gross_min=2.5,
        met_gross_max=4.5,
    ),
    "martial_arts": CompendiumActivityReference(
        activity_code="15430",
        description="Martial arts, karate / kickboxing / judo",
        met_gross_default=6.5,
        met_gross_min=5.0,
        met_gross_max=10.0,
    ),
    "dance": CompendiumActivityReference(
        activity_code="03015",
        description="Aerobic dancing, general",
        met_gross_default=4.5,
        met_gross_min=3.0,
        met_gross_max=7.0,
    ),
    "hiking": CompendiumActivityReference(
        activity_code="17080",
        description="Hiking, cross country with light pack",
        met_gross_default=5.3,
        met_gross_min=4.0,
        met_gross_max=7.5,
    ),
    "other": CompendiumActivityReference(
        activity_code="00000",
        description="Generic recreational physical activity",
        met_gross_default=4.0,
        met_gross_min=3.0,
        met_gross_max=6.0,
    ),
}


@dataclass(frozen=True)
class ActivityModelParameters:
    """Scientific parameter configuration container with explicit versioning and approval state."""

    approval_status: ActivityParameterApprovalStatus = ActivityParameterApprovalStatus.CANDIDATE
    version: str = "v2.2-unapproved"
    is_approved_for_production: bool = False
    references: dict[str, CompendiumActivityReference] = field(
        default_factory=lambda: dict(DEFAULT_COMPENDIUM_REFERENCES)
    )

    @classmethod
    def unapproved_production_baseline(cls) -> ActivityModelParameters:
        """Production default for Phase 2.2: predictive energy coefficients remain unapproved."""
        return cls(
            approval_status=ActivityParameterApprovalStatus.CANDIDATE,
            version="v2.2-unapproved-baseline",
            is_approved_for_production=False,
            references=dict(DEFAULT_COMPENDIUM_REFERENCES),
        )

    @classmethod
    def create_approved_for_testing(
        cls,
        version: str = "v2.2-test-validated",
        references: dict[str, CompendiumActivityReference] | None = None,
    ) -> ActivityModelParameters:
        """Explicit container for simulation, research, or approved testing environments."""
        return cls(
            approval_status=ActivityParameterApprovalStatus.APPROVED_FOR_PRODUCTION,
            version=version,
            is_approved_for_production=True,
            references=references or dict(DEFAULT_COMPENDIUM_REFERENCES),
        )


@dataclass(frozen=True)
class ActivityEvaluationOutput:
    """Explicit output of weekly structured activity evaluation."""

    gross_daily_exercise_kcal: Decimal | None
    net_daily_exercise_kcal: Decimal | None
    gross_daily_exercise_kcal_min: Decimal | None
    gross_daily_exercise_kcal_max: Decimal | None
    net_daily_exercise_kcal_min: Decimal | None
    net_daily_exercise_kcal_max: Decimal | None

    total_weekly_exercise_minutes: int
    weekly_resistance_minutes: int
    weekly_cardio_minutes: int
    weekly_walking_minutes: int
    weekly_sports_minutes: int

    is_approved_for_production: bool
    parameters_version: str
    status: str
    notes: str


class ActivityModelEvaluator:
    """Evaluates planned UserActivityProfile volume and gross/net exercise expenditure."""

    @classmethod
    def evaluate_profile(
        cls,
        user_activity_profile: UserActivityProfile,
        weight_kg: Decimal | float | None,
        bmr_kcal: int | None = None,
        parameters: ActivityModelParameters | None = None,
    ) -> ActivityEvaluationOutput:
        """Evaluate structured activity profile weekly volume and optional energy expenditure."""
        params = parameters or ActivityModelParameters.unapproved_production_baseline()

        # 1. Calculate weekly volume minutes
        res_days = getattr(user_activity_profile, "resistance_days_per_week", 0) or 0
        res_mins_session = getattr(user_activity_profile, "resistance_minutes_per_session", 0) or 0
        res_mins = res_days * res_mins_session

        walk_days = getattr(user_activity_profile, "walking_days_per_week", 0) or 0
        walk_mins_day = getattr(user_activity_profile, "walking_minutes_per_walking_day", 0) or 0
        walk_mins = walk_days * walk_mins_day

        cardio_sess = getattr(user_activity_profile, "cardio_sessions_per_week", 0) or 0
        cardio_mins_sess = getattr(user_activity_profile, "cardio_minutes_per_session", 0) or 0
        cardio_mins = cardio_sess * cardio_mins_sess
        other_sports_list = []
        try:
            other_sports_list = list(getattr(user_activity_profile, "other_sports", []) or [])
        except Exception:
            other_sports_list = []

        sports_mins = sum(
            (s.sessions_per_week * s.minutes_per_session for s in other_sports_list),
            0,
        )
        total_weekly_mins = res_mins + walk_mins + cardio_mins + sports_mins

        # 2. If unapproved for production, preserve volume metadata and return null kcal
        if not params.is_approved_for_production:
            return ActivityEvaluationOutput(
                gross_daily_exercise_kcal=None,
                net_daily_exercise_kcal=None,
                gross_daily_exercise_kcal_min=None,
                gross_daily_exercise_kcal_max=None,
                net_daily_exercise_kcal_min=None,
                net_daily_exercise_kcal_max=None,
                total_weekly_exercise_minutes=total_weekly_mins,
                weekly_resistance_minutes=res_mins,
                weekly_cardio_minutes=cardio_mins,
                weekly_walking_minutes=walk_mins,
                weekly_sports_minutes=sports_mins,
                is_approved_for_production=False,
                parameters_version=params.version,
                status="insufficient_activity_model",
                notes=(
                    "Scientific activity energy model parameters are unapproved for production in Phase 2.2. "
                    "Weekly exercise volume is preserved without fabricated calorie numbers."
                ),
            )

        # 3. If weight is missing, cannot compute weight-scaled MET expenditure
        if weight_kg is None or float(weight_kg) <= 0.0:
            return ActivityEvaluationOutput(
                gross_daily_exercise_kcal=None,
                net_daily_exercise_kcal=None,
                gross_daily_exercise_kcal_min=None,
                gross_daily_exercise_kcal_max=None,
                net_daily_exercise_kcal_min=None,
                net_daily_exercise_kcal_max=None,
                total_weekly_exercise_minutes=total_weekly_mins,
                weekly_resistance_minutes=res_mins,
                weekly_cardio_minutes=cardio_mins,
                weekly_walking_minutes=walk_mins,
                weekly_sports_minutes=sports_mins,
                is_approved_for_production=True,
                parameters_version=params.version,
                status="missing_weight",
                notes="Valid body weight is required to calculate MET-based activity expenditure.",
            )

        w_kg = float(weight_kg)

        # 4. Compute Gross and Net weekly energy
        # Formula: Energy (kcal) = MET * Weight(kg) * Duration(hours)
        # Net Energy (kcal) = (MET - 1.0) * Weight(kg) * Duration(hours)
        gross_weekly_default = 0.0
        gross_weekly_min = 0.0
        gross_weekly_max = 0.0

        net_weekly_default = 0.0
        net_weekly_min = 0.0
        net_weekly_max = 0.0

        def accumulate(category: str, minutes: int):
            nonlocal gross_weekly_default, gross_weekly_min, gross_weekly_max
            nonlocal net_weekly_default, net_weekly_min, net_weekly_max

            if minutes <= 0:
                return

            ref = params.references.get(category, params.references["other"])
            hours = minutes / 60.0

            gross_weekly_default += ref.met_gross_default * w_kg * hours
            gross_weekly_min += ref.met_gross_min * w_kg * hours
            gross_weekly_max += ref.met_gross_max * w_kg * hours

            net_weekly_default += max(0.0, ref.met_gross_default - 1.0) * w_kg * hours
            net_weekly_min += max(0.0, ref.met_gross_min - 1.0) * w_kg * hours
            net_weekly_max += max(0.0, ref.met_gross_max - 1.0) * w_kg * hours

        accumulate("resistance", res_mins)
        accumulate("walking", walk_mins)
        accumulate("cardio", cardio_mins)

        for sport in other_sports_list:
            sport_mins = sport.sessions_per_week * sport.minutes_per_session
            accumulate(sport.sport_code, sport_mins)

        # Convert to daily averages (weekly / 7.0)
        daily_gross = Decimal(str(round(gross_weekly_default / 7.0, 2)))
        daily_gross_min = Decimal(str(round(gross_weekly_min / 7.0, 2)))
        daily_gross_max = Decimal(str(round(gross_weekly_max / 7.0, 2)))

        daily_net = Decimal(str(round(net_weekly_default / 7.0, 2)))
        daily_net_min = Decimal(str(round(net_weekly_min / 7.0, 2)))
        daily_net_max = Decimal(str(round(net_weekly_max / 7.0, 2)))

        return ActivityEvaluationOutput(
            gross_daily_exercise_kcal=daily_gross,
            net_daily_exercise_kcal=daily_net,
            gross_daily_exercise_kcal_min=daily_gross_min,
            gross_daily_exercise_kcal_max=daily_gross_max,
            net_daily_exercise_kcal_min=daily_net_min,
            net_daily_exercise_kcal_max=daily_net_max,
            total_weekly_exercise_minutes=total_weekly_mins,
            weekly_resistance_minutes=res_mins,
            weekly_cardio_minutes=cardio_mins,
            weekly_walking_minutes=walk_mins,
            weekly_sports_minutes=sports_mins,
            is_approved_for_production=True,
            parameters_version=params.version,
            status="success",
            notes=(
                f"Gross and net activity energy computed using {params.version} "
                f"Ainsworth Compendium parameters ({daily_net} net kcal/day)."
            ),
        )
