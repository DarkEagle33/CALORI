"""FastAPI router for Nutrition: Food Catalog, Meal Logging, Summaries, Hydration, and AI Food Analysis."""

from __future__ import annotations

import asyncio
import uuid
from datetime import date
from typing import Annotated

from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    Query,
    Response,
    UploadFile,
    status,
)

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.core.config import get_settings
from app.models.base import utc_now
from app.models.nutrition import NutritionDay
from app.schemas.nutrition import (
    AIDetectedFoodItemResponse,
    AIFoodAnalysisConfirmRequest,
    AIFoodAnalysisConfirmResponse,
    AIFoodAnalysisCreate,
    AIFoodAnalysisItemCreate,
    AIFoodAnalysisItemUpdate,
    AIFoodAnalysisMatchResponse,
    AIFoodAnalysisMultiConfirmRequest,
    AIFoodAnalysisMultiConfirmResponse,
    AIFoodAnalysisResponse,
    AIVisionRecognitionResponse,
    DailyNutritionSummaryResponse,
    FoodCatalogItemCreate,
    FoodCatalogItemResponse,
    FoodCatalogItemUpdate,
    HydrationResponse,
    HydrationUpdateRequest,
    MealEntryCreate,
    MealEntryMoveRequest,
    MealEntryResponse,
    MealEntryUpdate,
    NutritionDayDetailResponse,
    NutritionDayLoggingStatusUpdateRequest,
)
from app.services import (
    add_ai_analysis_item,
    confirm_ai_analysis,
    confirm_multi_item_ai_analysis,
    create_ai_analysis,
    create_food_catalog_item,
    create_meal_entry,
    create_vision_recognition_analysis,
    delete_ai_analysis_item,
    delete_food_catalog_item,
    delete_meal_entry,
    discard_ai_analysis,
    get_ai_analysis,
    get_ai_analysis_with_matches,
    get_daily_nutrition_summary,
    get_food_catalog_item,
    get_hydration,
    get_meal_entry,
    get_or_create_nutrition_day,
    list_ai_analyses,
    list_meal_entries,
    move_meal_entry,
    search_food_catalog,
    update_ai_analysis_item,
    update_food_catalog_item,
    update_hydration,
    update_meal_entry,
    update_nutrition_day_logging_status,
)
from app.services.nutrition_service import VALID_MEAL_TYPES, build_detected_food_item_response
from app.services.vision import (
    ImageSizeExceededError,
    ImageValidationError,
    InvalidImageSignatureError,
    PerUserSlidingWindowRateLimiter,
    VisionConfigurationError,
    VisionError,
    VisionInvalidImageError,
    VisionProvider,
    VisionProviderUnavailableError,
    VisionRecognitionRequest,
    VisionTimeoutError,
    get_vision_provider,
    get_vision_rate_limiter,
    validate_image_bytes,
)

router = APIRouter(prefix="/nutrition", tags=["nutrition"])


def _parse_user_uuid(current_user: CurrentUserDep) -> uuid.UUID:
    """Parse authenticated subject claim into a canonical UUID."""
    try:
        return uuid.UUID(current_user.user_id)
    except (ValueError, TypeError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user token contains an invalid subject UUID.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc


# ==============================================================================
# Food Catalog Endpoints
# ==============================================================================


@router.get("/foods", response_model=list[FoodCatalogItemResponse])
async def list_food_catalog(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    query: Annotated[str | None, Query(description="Search by EN or TR name")] = None,
    category: Annotated[str | None, Query(description="Filter by category")] = None,
    limit: Annotated[int, Query(ge=1, le=1000)] = 500,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[FoodCatalogItemResponse]:
    """Search and browse food catalog items accessible to the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    items = await search_food_catalog(
        session=session,
        user_id=user_id,
        query=query,
        category=category,
        limit=limit,
        offset=offset,
    )
    return [FoodCatalogItemResponse.model_validate(item) for item in items]


@router.get("/foods/{food_id}", response_model=FoodCatalogItemResponse)
async def get_food_item(
    food_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> FoodCatalogItemResponse:
    """Retrieve details for a single food catalog item."""
    user_id = _parse_user_uuid(current_user)
    item = await get_food_catalog_item(session, user_id, food_id)
    return FoodCatalogItemResponse.model_validate(item)


@router.post("/foods", response_model=FoodCatalogItemResponse, status_code=status.HTTP_201_CREATED)
async def create_custom_food_item(
    payload: FoodCatalogItemCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> FoodCatalogItemResponse:
    """Create a new user-owned custom food item."""
    user_id = _parse_user_uuid(current_user)
    item = await create_food_catalog_item(session, user_id, payload)
    await session.commit()
    return FoodCatalogItemResponse.model_validate(item)


@router.patch("/foods/{food_id}", response_model=FoodCatalogItemResponse)
async def update_custom_food_item(
    food_id: uuid.UUID,
    payload: FoodCatalogItemUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> FoodCatalogItemResponse:
    """Update a user-owned custom food item. Global catalog items cannot be modified."""
    user_id = _parse_user_uuid(current_user)
    item = await update_food_catalog_item(session, user_id, food_id, payload)
    await session.commit()
    return FoodCatalogItemResponse.model_validate(item)


@router.delete("/foods/{food_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_custom_food_item(
    food_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete a user-owned custom food item. Global catalog items cannot be deleted."""
    user_id = _parse_user_uuid(current_user)
    await delete_food_catalog_item(session, user_id, food_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ==============================================================================
# Meal Logging Endpoints
# ==============================================================================


@router.get("/days/{log_date}", response_model=NutritionDayDetailResponse)
async def get_nutrition_day_detail(
    log_date: date,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> NutritionDayDetailResponse:
    """Retrieve detailed nutrition day information including all logged meals and water intake."""
    user_id = _parse_user_uuid(current_user)
    day = await get_or_create_nutrition_day(session, user_id, log_date)
    meals = await list_meal_entries(session, user_id, log_date=log_date)

    return NutritionDayDetailResponse(
        id=day.id,
        log_date=day.log_date,
        logging_status=day.logging_status,
        water_ml=day.water_ml,
        meals=[MealEntryResponse.model_validate(m) for m in meals],
        notes=day.notes,
        target_calories_kcal=day.calorie_target_kcal_snapshot,
        target_protein_grams=day.protein_target_grams_snapshot,
    )


@router.patch("/days/{log_date}/status", response_model=NutritionDayDetailResponse)
async def update_nutrition_day_status(
    log_date: date,
    payload: NutritionDayLoggingStatusUpdateRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> NutritionDayDetailResponse:
    """Explicitly update the logging completeness status for a nutrition day."""
    user_id = _parse_user_uuid(current_user)
    day = await update_nutrition_day_logging_status(
        session=session,
        user_id=user_id,
        log_date=log_date,
        logging_status=payload.logging_status,
    )
    await session.commit()
    meals = await list_meal_entries(session, user_id, log_date=log_date)
    return NutritionDayDetailResponse(
        id=day.id,
        log_date=day.log_date,
        logging_status=day.logging_status,
        water_ml=day.water_ml,
        meals=[MealEntryResponse.model_validate(m) for m in meals],
        notes=day.notes,
        target_calories_kcal=day.calorie_target_kcal_snapshot,
        target_protein_grams=day.protein_target_grams_snapshot,
    )


@router.get("/meals", response_model=list[MealEntryResponse])
async def list_meals(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    log_date: Annotated[date | None, Query(alias="date", description="Filter by date YYYY-MM-DD")] = None,
    meal_type: Annotated[str | None, Query(description="Filter by breakfast, lunch, dinner, snacks")] = None,
    limit: Annotated[int, Query(ge=1, le=200)] = 100,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[MealEntryResponse]:
    """List logged meal entries for the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    meals = await list_meal_entries(
        session=session,
        user_id=user_id,
        log_date=log_date,
        meal_type=meal_type,
        limit=limit,
        offset=offset,
    )
    return [MealEntryResponse.model_validate(m) for m in meals]


@router.post("/meals", response_model=MealEntryResponse, status_code=status.HTTP_201_CREATED)
async def log_meal_entry(
    payload: MealEntryCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> MealEntryResponse:
    """Log a meal entry and calculate immutable historical macro snapshots."""
    user_id = _parse_user_uuid(current_user)
    meal = await create_meal_entry(session, user_id, payload)
    await session.commit()
    return MealEntryResponse.model_validate(meal)


@router.patch("/meals/{meal_id}", response_model=MealEntryResponse)
async def update_logged_meal(
    meal_id: uuid.UUID,
    payload: MealEntryUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> MealEntryResponse:
    """Update portion, meal category, or notes. Portions recalculate snapshots."""
    user_id = _parse_user_uuid(current_user)
    meal = await update_meal_entry(session, user_id, meal_id, payload)
    await session.commit()
    return MealEntryResponse.model_validate(meal)


@router.delete("/meals/{meal_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_logged_meal(
    meal_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete a logged meal entry."""
    user_id = _parse_user_uuid(current_user)
    await delete_meal_entry(session, user_id, meal_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.patch("/meals/{meal_id}/move", response_model=MealEntryResponse)
async def move_logged_meal(
    meal_id: uuid.UUID,
    payload: MealEntryMoveRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> MealEntryResponse:
    """Move a meal entry to a different date and/or meal category."""
    user_id = _parse_user_uuid(current_user)
    meal = await move_meal_entry(
        session=session,
        user_id=user_id,
        meal_id=meal_id,
        destination_date=payload.destination_date,
        destination_meal_type=payload.destination_meal_type,
    )
    await session.commit()
    return MealEntryResponse.model_validate(meal)


# ==============================================================================
# Daily Nutrition Summary & Hydration Endpoints
# ==============================================================================


@router.get("/summary/{summary_date}", response_model=DailyNutritionSummaryResponse)
async def get_summary_for_date(
    summary_date: date,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> DailyNutritionSummaryResponse:
    """Get aggregated daily nutrition totals, meal type breakdown, and targets."""
    user_id = _parse_user_uuid(current_user)
    summary_data = await get_daily_nutrition_summary(session, user_id, summary_date)
    return DailyNutritionSummaryResponse.model_validate(summary_data)


@router.get("/hydration/{hydration_date}", response_model=HydrationResponse)
async def get_hydration_for_date(
    hydration_date: date,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> HydrationResponse:
    """Get water intake and target for a given date."""
    user_id = _parse_user_uuid(current_user)
    data = await get_hydration(session, user_id, hydration_date)
    return HydrationResponse.model_validate(data)


@router.put("/hydration/{hydration_date}", response_model=HydrationResponse)
async def set_hydration_for_date(
    hydration_date: date,
    payload: HydrationUpdateRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> HydrationResponse:
    """Update water intake in milliliters for a given date."""
    user_id = _parse_user_uuid(current_user)
    data = await update_hydration(session, user_id, hydration_date, payload.water_ml)
    await session.commit()
    return HydrationResponse.model_validate(data)


# ==============================================================================
# AI Food Analysis Persistence Endpoints
# ==============================================================================


@router.post("/ai-analyses", response_model=AIFoodAnalysisResponse, status_code=status.HTTP_201_CREATED)
async def create_analysis_draft(
    payload: AIFoodAnalysisCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> AIFoodAnalysisResponse:
    """Persist an AI food recognition draft in 'pending_confirmation' status."""
    user_id = _parse_user_uuid(current_user)
    analysis = await create_ai_analysis(session, user_id, payload)
    await session.commit()
    return AIFoodAnalysisResponse.model_validate(analysis)


@router.get("/ai-analyses/{analysis_id}", response_model=AIFoodAnalysisResponse)
async def get_analysis_by_id(
    analysis_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    include_candidates: Annotated[bool, Query(description="Compute catalog candidates for draft items")] = True,
) -> AIFoodAnalysisResponse:
    """Retrieve an AI food recognition draft with child items and candidate catalog matches."""
    user_id = _parse_user_uuid(current_user)
    analysis, item_responses = await get_ai_analysis_with_matches(
        session=session,
        user_id=user_id,
        analysis_id=analysis_id,
        run_matcher=include_candidates,
    )
    resp = AIFoodAnalysisResponse.model_validate(analysis)
    resp.items = item_responses
    return resp


@router.post("/ai-analyses/{analysis_id}/match", response_model=AIFoodAnalysisMatchResponse)
async def match_analysis_catalog(
    analysis_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    auto_link_exact: Annotated[bool, Query(description="Automatically select exact match")] = True,
) -> AIFoodAnalysisMatchResponse:
    """Run or refresh catalog matching for all items in an unconfirmed analysis draft."""
    user_id = _parse_user_uuid(current_user)
    analysis = await get_ai_analysis(session, user_id, analysis_id)
    if analysis.status != "pending_confirmation":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cannot run catalog matching on an analysis that is '{analysis.status}'.",
        )
    analysis, item_responses = await get_ai_analysis_with_matches(
        session=session,
        user_id=user_id,
        analysis_id=analysis_id,
        run_matcher=True,
        auto_link_exact=auto_link_exact,
    )
    await session.commit()
    return AIFoodAnalysisMatchResponse(analysis_id=analysis_id, items=item_responses)


@router.post(
    "/ai-analyses/{analysis_id}/items",
    response_model=AIDetectedFoodItemResponse,
    status_code=status.HTTP_201_CREATED,
)
async def add_item_to_analysis(
    analysis_id: uuid.UUID,
    payload: AIFoodAnalysisItemCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> AIDetectedFoodItemResponse:
    """Manually add an item to an unconfirmed AI food analysis draft."""
    user_id = _parse_user_uuid(current_user)
    item = await add_ai_analysis_item(session, user_id, analysis_id, payload)
    await session.commit()
    return build_detected_food_item_response(item)


@router.patch("/ai-analyses/{analysis_id}/items/{item_id}", response_model=AIDetectedFoodItemResponse)
async def update_item_in_analysis(
    analysis_id: uuid.UUID,
    item_id: uuid.UUID,
    payload: AIFoodAnalysisItemUpdate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> AIDetectedFoodItemResponse:
    """Update portion, preparation state, or candidate catalog item for a draft item."""
    user_id = _parse_user_uuid(current_user)
    item = await update_ai_analysis_item(session, user_id, analysis_id, item_id, payload)
    await session.commit()
    return build_detected_food_item_response(item)


@router.delete(
    "/ai-analyses/{analysis_id}/items/{item_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    response_class=Response,
)
async def delete_item_from_analysis(
    analysis_id: uuid.UUID,
    item_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    """Delete a food item from an unconfirmed AI food analysis draft."""
    user_id = _parse_user_uuid(current_user)
    await delete_ai_analysis_item(session, user_id, analysis_id, item_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)



@router.post("/ai-analyses/{analysis_id}/confirm-multi", response_model=AIFoodAnalysisMultiConfirmResponse)
async def confirm_multi_analysis(
    analysis_id: uuid.UUID,
    payload: AIFoodAnalysisMultiConfirmRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> AIFoodAnalysisMultiConfirmResponse:
    """Atomically confirm a multi-item AI analysis draft and create meal entries."""
    user_id = _parse_user_uuid(current_user)
    analysis, meals, summary = await confirm_multi_item_ai_analysis(
        session=session,
        user_id=user_id,
        analysis_id=analysis_id,
        data=payload,
    )
    await session.commit()
    return AIFoodAnalysisMultiConfirmResponse(
        analysis=AIFoodAnalysisResponse.model_validate(analysis),
        meal_entries=[MealEntryResponse.model_validate(m) for m in meals],
        nutrition_day_summary=summary,
    )


@router.get("/ai-analyses", response_model=list[AIFoodAnalysisResponse])
async def list_analyses(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    status_filter: Annotated[str | None, Query(alias="status", description="Filter by status")] = None,
    limit: Annotated[int, Query(ge=1, le=1000)] = 500,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[AIFoodAnalysisResponse]:
    """List AI food recognition drafts for the authenticated user."""
    user_id = _parse_user_uuid(current_user)
    analyses = await list_ai_analyses(
        session=session,
        user_id=user_id,
        status_filter=status_filter,
        limit=limit,
        offset=offset,
    )
    return [AIFoodAnalysisResponse.model_validate(a) for a in analyses]


@router.post("/ai-analyses/{analysis_id}/confirm", response_model=AIFoodAnalysisConfirmResponse)
async def confirm_analysis(
    analysis_id: uuid.UUID,
    payload: AIFoodAnalysisConfirmRequest,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> AIFoodAnalysisConfirmResponse:
    """Atomically confirm a single-item AI analysis and log the corresponding meal entry."""
    user_id = _parse_user_uuid(current_user)
    analysis, meal = await confirm_ai_analysis(session, user_id, analysis_id, payload)
    await session.commit()
    return AIFoodAnalysisConfirmResponse(
        analysis=AIFoodAnalysisResponse.model_validate(analysis),
        meal_entry=MealEntryResponse.model_validate(meal),
    )


@router.post("/ai-analyses/{analysis_id}/discard", response_model=AIFoodAnalysisResponse)
async def discard_analysis(
    analysis_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> AIFoodAnalysisResponse:
    """Mark an AI analysis draft as discarded."""
    user_id = _parse_user_uuid(current_user)
    analysis = await discard_ai_analysis(session, user_id, analysis_id)
    await session.commit()
    return AIFoodAnalysisResponse.model_validate(analysis)



@router.post(
    "/ai/recognize",
    response_model=AIVisionRecognitionResponse,
    status_code=status.HTTP_201_CREATED,
)
async def recognize_meal_photo(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    image: Annotated[UploadFile, File(description="Sanitized meal image payload (JPEG)")],
    meal_type: Annotated[
        str | None,
        Form(description="Optional target meal category: breakfast, lunch, dinner, snacks"),
    ] = None,
    vision_provider: Annotated[VisionProvider, Depends(get_vision_provider)] = None,  # type: ignore[assignment]
    rate_limiter: Annotated[
        PerUserSlidingWindowRateLimiter, Depends(get_vision_rate_limiter)
    ] = None,  # type: ignore[assignment]
) -> AIVisionRecognitionResponse:
    """Accept a sanitized meal image, run provider-independent vision analysis, and persist an unconfirmed draft.

    SAFETY GUARANTEES:
    - Recognition creates an analysis draft in 'pending_confirmation' ONLY.
    - Does NOT create any MealEntry records.
    - Does NOT modify NutritionDay calorie or macro totals.
    - Never logs image bytes or bearer tokens.
    - In-memory bounded processing; no persistent disk retention of raw images.
    """
    user_id = _parse_user_uuid(current_user)

    # 0. KVKK Art. 9 explicit AI Vision consent enforcement on the backend
    settings = get_settings()
    if getattr(settings, "VISION_REQUIRE_EXPLICIT_CONSENT", True):
        from app.services.settings_service import (
            WITHDRAWN_AI_VISION_CONSENT_MARKER,
            get_settings as get_user_settings,
        )

        user_settings = await get_user_settings(session, user_id)
        is_mock_provider = getattr(vision_provider, "provider_name", "") == "mock_vision"
        if not is_mock_provider:
            if user_settings is None or not user_settings.ai_vision_consent_granted:
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Explicit AI Vision consent (KVKK Art. 9) is required before processing meal images.",
                )
        elif (
            user_settings is not None
            and not user_settings.ai_vision_consent_granted
            and user_settings.ai_vision_consent_version == WITHDRAWN_AI_VISION_CONSENT_MARKER
        ):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="AI Vision consent has been withdrawn. Grant consent in Settings to use AI food recognition.",
            )

    # 1. Per-user sliding window rate limiting
    allowed, retry_after = rate_limiter.acquire(user_id)
    if not allowed:
        settings = get_settings()
        limit_val = getattr(settings, "VISION_RATE_LIMIT_PER_MINUTE", 10)
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=f"Rate limit exceeded. Maximum {limit_val} image recognitions per minute.",
            headers={"Retry-After": str(retry_after)},
        )

    # 2. Read bytes boundedly to prevent memory exhaustion
    settings = get_settings()
    max_bytes = getattr(settings, "VISION_MAX_IMAGE_BYTES", 5 * 1024 * 1024)
    # Read max_bytes + 1 to detect oversized payload immediately
    image_bytes = await image.read(max_bytes + 1)
    if len(image_bytes) > max_bytes:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"Image file size ({len(image_bytes)} bytes) exceeds maximum limit of {max_bytes} bytes (5 MB).",
        )

    # 3. Magic byte signature and dimension validation
    max_dim = getattr(settings, "VISION_MAX_IMAGE_DIMENSION", 4096)
    try:
        validation = validate_image_bytes(
            image_bytes=image_bytes,
            claimed_mime_type=image.content_type,
            max_bytes=max_bytes,
            max_dimension=max_dim,
        )
    except ImageSizeExceededError as exc:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=exc.message,
        )
    except InvalidImageSignatureError as exc:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail=exc.message,
        )
    except ImageValidationError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=exc.message,
        )

    # 4. Optional meal_type hint validation
    if meal_type is not None and meal_type not in VALID_MEAL_TYPES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid meal_type '{meal_type}'. Must be one of: {list(VALID_MEAL_TYPES)}.",
        )

    # 5. Build recognition request
    recognition_req = VisionRecognitionRequest(
        image_bytes=image_bytes,
        mime_type=validation.mime_type,
        user_id=user_id,
        client_timestamp=utc_now(),
        meal_type_hint=meal_type,
    )

    # 6. Execute vision recognition with timeout protection
    configured_timeout = float(getattr(settings, "VISION_REQUEST_TIMEOUT_SECONDS", 35.0))
    timeout_seconds = max(configured_timeout, 35.0)
    try:
        result = await asyncio.wait_for(
            vision_provider.recognize_meal(recognition_req),
            timeout=timeout_seconds,
        )
    except asyncio.TimeoutError:
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail="Vision recognition provider timed out.",
        )
    except VisionTimeoutError as exc:
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail=exc.message,
        )
    except VisionInvalidImageError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=exc.message,
        )
    except VisionConfigurationError as exc:
        # Fail-closed in misconfigured or production-mock violations
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=exc.message,
        )
    except VisionProviderUnavailableError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=exc.message,
        )
    except VisionError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=exc.message or "Vision recognition error.",
        )

    # 7. Persist analysis draft and child detected items atomically, then compute catalog matches
    analysis = await create_vision_recognition_analysis(
        session=session,
        user_id=user_id,
        recognition_result=result,
        meal_type_hint=meal_type,
    )
    analysis, matched_items = await get_ai_analysis_with_matches(
        session=session,
        user_id=user_id,
        analysis_id=analysis.id,
        run_matcher=True,
        auto_link_exact=True,
    )

    # 7b. Auto-create user-scoped custom catalog items for unmatched AI foods that have
    # Gemini per-100g reference estimates so users are never blocked from confirming any meal.
    from decimal import Decimal
    from app.models.nutrition import FoodCatalogItem

    detected_by_idx = list(result.detected_items)
    for idx, db_item in enumerate(analysis.items):
        if db_item.candidate_food_catalog_item_id is not None:
            continue
        if idx >= len(detected_by_idx):
            continue
        src_item = detected_by_idx[idx]
        if src_item.estimated_calories_per_100g is None:
            continue

        default_grams = (
            db_item.estimated_grams
            if db_item.estimated_grams is not None and db_item.estimated_grams > Decimal("0")
            else Decimal("100.00")
        )
        custom_food = FoodCatalogItem(
            code=None,
            name_en=db_item.food_name_en,
            name_tr=db_item.food_name_tr,
            category="ai_estimated",
            default_portion_grams=default_grams,
            calories_per_100g=src_item.estimated_calories_per_100g,
            protein_per_100g=src_item.estimated_protein_per_100g or Decimal("0.00"),
            carbs_per_100g=src_item.estimated_carbs_per_100g or Decimal("0.00"),
            fat_per_100g=src_item.estimated_fat_per_100g or Decimal("0.00"),
            fiber_per_100g=None,
            is_verified=False,
            is_mock_catalog_item=False,
            created_by_user_id=user_id,
        )
        session.add(custom_food)
        await session.flush()
        db_item.candidate_food_catalog_item_id = custom_food.id
        db_item.__dict__["candidate_food_catalog_item"] = custom_food
        if db_item.estimated_grams is None:
            db_item.estimated_grams = default_grams
        await session.flush()
        if idx < len(matched_items):
            matched_items[idx] = build_detected_food_item_response(db_item)

    await session.commit()

    # 8. Return structured response
    return AIVisionRecognitionResponse(
        analysis_id=analysis.id,
        user_id=analysis.user_id,
        status=analysis.status,
        requires_confirmation=True,
        source_type=analysis.source_type,
        provider_name=analysis.provider_name,
        model_name=analysis.model_name,
        detected_items=matched_items,
        provider_metadata=analysis.raw_response_json or {},
        created_at=analysis.created_at,
        updated_at=analysis.updated_at,
    )
