"""BMR and REE calculation service for the CALORI Energy Engine."""

from __future__ import annotations

from datetime import date
from decimal import Decimal

from app.models.base import utc_now
from app.services.energy.models import BmrCalculationResult

# Biometric physiological boundary constraints
MIN_WEIGHT_KG = Decimal("25.0")
MAX_WEIGHT_KG = Decimal("350.0")
MIN_HEIGHT_CM = Decimal("50.0")
MAX_HEIGHT_CM = Decimal("260.0")
MIN_ADULT_AGE_YEARS = 19
MAX_AGE_YEARS = 120

# BMR/REE mathematical boundaries for clamp guardrail
MIN_BMR_KCAL = 500
MAX_BMR_KCAL = 6000


class BmrCalculator:
    """Deterministic, literature-attributed Resting Energy Expenditure (REE) calculator.

    Formula Attribution:
    - Mifflin MD, St Jeor ST, Hill JO, Scott BJ, Daugherty SA, Koh YO.
      A new predictive equation for resting energy expenditure in healthy individuals.
      Am J Clin Nutr. 1990;51(2):241-247.

    Scientific & Policy Constraints:
    - Mifflin-St Jeor is an estimated resting energy expenditure (REE) equation, not a
      directly measured basal metabolic rate (BMR).
    - Per CALORI scientific policy, adult energy estimation models are unvalidated for
      populations under 19 years old. Users younger than 19 return an explicit 'age_not_eligible'
      status with null expenditure.
    - Biological sex must be explicitly 'male' or 'female'.
    - Sex-neutral midpoints or probabilistic guesses are strictly prohibited.
    - Missing demographic inputs return explicit insufficient-input results.
    - Integer age from birth_year carries a documented one-sided [0, +5 kcal/day] uncertainty.
    """

    @staticmethod
    def calculate_mifflin_st_jeor(
        weight_kg: Decimal | float | None,
        height_cm: Decimal | float | None,
        birth_year: int | None,
        biological_sex: str | None,
        evaluation_date: date | None = None,
    ) -> BmrCalculationResult:
        """Calculate estimated REE using the Mifflin-St Jeor (1990) equation.

        Returns:
            BmrCalculationResult with calculation metadata and one-sided uncertainty.
        """
        missing_fields: list[str] = []

        if weight_kg is None:
            missing_fields.append("weight_kg")
        if height_cm is None:
            missing_fields.append("height_cm")
        if birth_year is None:
            missing_fields.append("birth_year")
        if biological_sex is None or biological_sex not in ("male", "female"):
            missing_fields.append("biological_sex")

        if missing_fields:
            return BmrCalculationResult(
                bmr_kcal=None,
                is_measured=False,
                is_approximate=False,
                formula_name="mifflin_st_jeor",
                uncertainty_min_kcal=0,
                uncertainty_max_kcal=0,
                status="insufficient_input",
                missing_fields=tuple(missing_fields),
                notes=f"Missing or invalid demographic inputs: {', '.join(missing_fields)}.",
            )

        w_dec = Decimal(str(weight_kg))
        h_dec = Decimal(str(height_cm))

        # Check biological validity boundaries
        if w_dec < MIN_WEIGHT_KG or w_dec > MAX_WEIGHT_KG:
            return BmrCalculationResult(
                bmr_kcal=None,
                status="insufficient_input",
                missing_fields=("weight_kg",),
                notes=f"Weight {w_dec} kg is outside valid physiological range [{MIN_WEIGHT_KG}, {MAX_WEIGHT_KG}] kg.",
            )

        if h_dec < MIN_HEIGHT_CM or h_dec > MAX_HEIGHT_CM:
            return BmrCalculationResult(
                bmr_kcal=None,
                status="insufficient_input",
                missing_fields=("height_cm",),
                notes=f"Height {h_dec} cm is outside valid physiological range [{MIN_HEIGHT_CM}, {MAX_HEIGHT_CM}] cm.",
            )

        current_year = evaluation_date.year if evaluation_date else utc_now().year
        raw_age = current_year - birth_year

        # Age eligibility check: adult model is not validated under 19
        if raw_age < MIN_ADULT_AGE_YEARS:
            return BmrCalculationResult(
                bmr_kcal=None,
                is_measured=False,
                is_approximate=False,
                formula_name="mifflin_st_jeor",
                uncertainty_min_kcal=0,
                uncertainty_max_kcal=0,
                status="age_not_eligible",
                missing_fields=(),
                notes=(
                    f"User age ({raw_age} based on birth year {birth_year}) is under {MIN_ADULT_AGE_YEARS} years old. "
                    "Adult REE estimation models are not validated for pediatric populations."
                ),
            )

        age_years = min(MAX_AGE_YEARS, raw_age)

        # Mifflin-St Jeor formulation:
        # Base: 10 * weight (kg) + 6.25 * height (cm) - 5 * age (years)
        # Male: Base + 5
        # Female: Base - 161
        base_bmr = (
            Decimal("10.0") * w_dec
            + Decimal("6.25") * h_dec
            - Decimal("5.0") * Decimal(age_years)
        )

        sex_constant = Decimal("5.0") if biological_sex == "male" else Decimal("-161.0")
        raw_bmr = base_bmr + sex_constant
        clamped_bmr = int(max(MIN_BMR_KCAL, min(MAX_BMR_KCAL, round(raw_bmr))))

        # Mathematical uncertainty proof:
        # User provides integer birth_year Y_b. If birthday has passed in current year,
        # age is exact (error = 0). If birthday has not yet passed, true age is age - 1,
        # so true age term is -5*(age - 1) = -5*age + 5 kcal.
        # Thus, true BMR is either exact or +5 kcal higher: uncertainty interval is [0, +5] kcal.
        return BmrCalculationResult(
            bmr_kcal=clamped_bmr,
            is_measured=False,
            is_approximate=True,
            formula_name="mifflin_st_jeor",
            uncertainty_min_kcal=0,
            uncertainty_max_kcal=5,
            status="success",
            missing_fields=(),
            notes=(
                f"Estimated resting energy expenditure (REE) calculated using Mifflin-St Jeor (1990) for {biological_sex}. "
                "REE is a predictive estimate, not a directly measured metabolic rate. "
                f"Assumed integer age {age_years} (birth year {birth_year}); "
                f"one-sided precision uncertainty is [0, +5] kcal/day if birthday has not passed."
            ),
        )
