"""SQLAlchemy 2.0 ORM domain models package for CALORI."""

from app.models.activity import (
    PHASE_2_6_ACTIVITY_TABLES,
    DailyActivityLog,
    UserActivityProfile,
    UserActivityProfileSport,
)
from app.models.analytics import (
    CalorieTargetRecommendation,
    EnergyCalculationSnapshot,
    EnergyEstimate,
    WeightMeasurement,
)
from app.models.base import (
    POSTGRES_NAMING_CONVENTION,
    Base,
    CreatedAtMixin,
    TimestampMixin,
    utc_now,
)
from app.models.nutrition import (
    AIFoodAnalysis,
    AIFoodAnalysisItem,
    FoodCatalogItem,
    MealEntry,
    NutritionDay,
    PHASE_3_4_VISION_TABLES,
)
from app.models.rls import (
    ALL_CALORI_TABLES,
    PHASE_2_2_ENERGY_TABLES,
    SHARED_CATALOG_TABLES,
    STANDARD_USER_OWNED_TABLES,
    build_supabase_conditional_do_block,
    build_supabase_rls_statements,
)
from app.models.settings import (
    AIConversation,
    AIConversationMessage,
    UserSettings,
    UserSubscription,
)
from app.models.user_profile import (
    BodyMeasurement,
    FitnessGoal,
    UserProfile,
)
from app.models.workout import (
    Exercise,
    WorkoutSession,
    WorkoutSessionExercise,
    WorkoutSet,
)

__all__ = [
    "AIConversation",
    "AIConversationMessage",
    "AIFoodAnalysis",
    "AIFoodAnalysisItem",
    "ALL_CALORI_TABLES",
    "Base",
    "BodyMeasurement",
    "CalorieTargetRecommendation",
    "CreatedAtMixin",
    "DailyActivityLog",
    "EnergyCalculationSnapshot",
    "EnergyEstimate",
    "Exercise",
    "FitnessGoal",
    "FoodCatalogItem",
    "MealEntry",
    "NutritionDay",
    "PHASE_2_2_ENERGY_TABLES",
    "PHASE_2_6_ACTIVITY_TABLES",
    "PHASE_3_4_VISION_TABLES",
    "POSTGRES_NAMING_CONVENTION",
    "SHARED_CATALOG_TABLES",
    "STANDARD_USER_OWNED_TABLES",
    "TimestampMixin",
    "UserActivityProfile",
    "UserActivityProfileSport",
    "UserProfile",
    "UserSettings",
    "UserSubscription",
    "WeightMeasurement",
    "WorkoutSession",
    "WorkoutSessionExercise",
    "WorkoutSet",
    "build_supabase_conditional_do_block",
    "build_supabase_rls_statements",
    "utc_now",
]
