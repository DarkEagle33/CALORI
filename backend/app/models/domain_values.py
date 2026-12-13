"""Canonical persisted identifier values shared by ORM CHECK constraints.

Values marked "Flutter storageKey" must stay byte-identical to the
``storageKey`` / ``languageCode`` strings used by the existing Flutter
domain enums so client data can round-trip without translation.
"""

from __future__ import annotations

from collections.abc import Iterable

# Flutter storageKey: mobile/lib/core/theme/calori_theme_palette.dart (CaloriThemePalette)
THEME_PALETTES: tuple[str, ...] = (
    "green_natural",
    "deep_blue",
    "amber_warm",
    "teal_turquoise",
)
# Flutter default: AppTheme.defaultPalette = CaloriThemePalette.amberWarm (Amber Warm Premium)
DEFAULT_THEME_PALETTE = "amber_warm"

THEME_MODES: tuple[str, ...] = ("system", "light", "dark")
# Flutter currently renders ThemeMode.light only (mobile/lib/app/calori_app.dart)
DEFAULT_THEME_MODE = "light"

# Flutter languageCode: SupportedAppLanguage
LANGUAGE_CODES: tuple[str, ...] = ("en", "tr")

# Flutter storageKey: BiologicalSex (nullable; only required for weight_based estimation)
BIOLOGICAL_SEXES: tuple[str, ...] = ("female", "male")

# Flutter storageKey: FitnessGoalType
PRIMARY_GOALS: tuple[str, ...] = (
    "lose_weight",
    "maintain_weight",
    "gain_weight",
    "build_muscle",
    "improve_general_fitness",
)

# Flutter storageKey: ActivityLevel
ACTIVITY_LEVELS: tuple[str, ...] = (
    "sedentary",
    "lightly_active",
    "moderately_active",
    "very_active",
    "extremely_active",
)

# Flutter storageKey: GoalPace
GOAL_PACES: tuple[str, ...] = ("gradual", "steady", "focused")

# Target lifecycle for FitnessGoal daily calorie/macro targets (backend-only concept)
TARGET_STATUSES: tuple[str, ...] = (
    "not_set",
    "user_set",
    "recommendation_accepted",
    "legacy_unconfirmed",
)

# Flutter storageKey: KiboCommunicationPersonality
KIBO_PERSONALITIES: tuple[str, ...] = ("friendly", "analytical", "energetic", "supportive")
DEFAULT_KIBO_PERSONALITY = "friendly"

# Flutter storageKey: AiProviderType
AI_PROVIDERS: tuple[str, ...] = ("google_gemini", "openai", "custom_api")
DEFAULT_AI_PROVIDER = "google_gemini"

# Flutter ExerciseCategory (compound, isolation, bodyweight, coreStability) is mapped at the
# API boundary; the database keeps its descriptive superset and adds core_stability.
EXERCISE_CATEGORIES: tuple[str, ...] = (
    "compound_strength",
    "isolation_strength",
    "bodyweight",
    "core_stability",
    "cardio",
    "mobility",
)

# Phase 2.6 / Task 06.2.1: BodyMeasurement origin, weight loss strategy, and structured activity values
MEASUREMENT_ORIGINS: tuple[str, ...] = ("onboarding", "manual", "import")

WEIGHT_LOSS_STRATEGIES: tuple[str, ...] = ("standard", "muscle_preservation")
DEFAULT_WEIGHT_LOSS_STRATEGY = "standard"

LIFESTYLE_ACTIVITY_LEVELS: tuple[str, ...] = (
    "mostly_sitting",
    "lightly_active",
    "mostly_standing",
    "physically_demanding",
)
DEFAULT_LIFESTYLE_ACTIVITY_LEVEL = "mostly_sitting"

SPORTS_EXPERIENCE_LEVELS: tuple[str, ...] = ("beginner", "intermediate", "advanced")
DEFAULT_SPORTS_EXPERIENCE_LEVEL = "beginner"

SPORT_CODES: tuple[str, ...] = (
    "swimming",
    "football",
    "basketball",
    "volleyball",
    "tennis",
    "badminton",
    "running",
    "cycling_outdoor",
    "cycling_indoor",
    "yoga",
    "pilates",
    "martial_arts",
    "dance",
    "hiking",
    "other",
)

ACTIVITY_CATEGORIES: tuple[str, ...] = (
    "resistance",
    "cardio",
    "walking",
    "sport",
    "other",
)

ACTIVITY_SOURCES: tuple[str, ...] = (
    "manual",
    "calori_workout",
    "apple_health",
    "health_connect",
)
DEFAULT_ACTIVITY_SOURCE = "manual"

DEDUP_STATUSES: tuple[str, ...] = ("primary", "duplicate", "needs_review")
DEFAULT_DEDUP_STATUS = "primary"

DEDUP_RULES: tuple[str, ...] = (
    "external_id",
    "overlap_auto",
    "user_confirmed",
    "user_rejected",
)

MAX_OTHER_SPORTS_PER_USER = 10

# Phase 2.2: Explicit Daily Nutrition Completeness and Snapshot States
NUTRITION_LOGGING_STATUSES: tuple[str, ...] = (
    "no_records",
    "partial",
    "completed",
    "confirmed_zero",
)
DEFAULT_NUTRITION_LOGGING_STATUS = "no_records"

SNAPSHOT_CALCULATION_STATUSES: tuple[str, ...] = (
    "complete",
    "partial_ree_only",
    "insufficient_demographics",
    "insufficient_activity_model",
    "insufficient_evidence",
    "uncalibrated",
    "age_not_eligible",
)

SNAPSHOT_CONFIDENCE_LEVELS: tuple[str, ...] = (
    "insufficient_data",
    "low",
    "medium",
    "high",
)


def sql_in(column: str, values: Iterable[str]) -> str:
    """Render a deterministic SQL ``column IN ('a', 'b')`` expression."""
    rendered = ", ".join(f"'{value}'" for value in values)
    return f"{column} IN ({rendered})"
