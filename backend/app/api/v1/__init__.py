"""API v1 router registration."""

from fastapi import APIRouter

from app.api.v1.activity import router as activity_router
from app.api.v1.analytics import router as analytics_router
from app.api.v1.kibo import router as kibo_router
from app.api.v1.nutrition import router as nutrition_router
from app.api.v1.onboarding import router as onboarding_router
from app.api.v1.profile import router as profile_router
from app.api.v1.settings import router as settings_router
from app.api.v1.workout import router as workout_router

api_v1_router = APIRouter(prefix="/api/v1")
api_v1_router.include_router(profile_router)
api_v1_router.include_router(settings_router)
api_v1_router.include_router(onboarding_router)
api_v1_router.include_router(nutrition_router)
api_v1_router.include_router(workout_router)
api_v1_router.include_router(analytics_router)
api_v1_router.include_router(activity_router)
api_v1_router.include_router(kibo_router)

__all__ = ["api_v1_router"]
