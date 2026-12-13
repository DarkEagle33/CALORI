"""Catalog Matching Service for CALORI Food Recognition.

Matches detected food items from AI vision analysis against verified and user-owned
FoodCatalogItem records using bilingual names (EN & TR), preparation state cues,
and fuzzy lexical matching.

SAFETY GUARANTEES:
- Does NOT hallucinate catalog items or invent nutrient numbers.
- Raw and cooked foods are NEVER treated as nutritionally equivalent; conflicting preparation
  states are penalized to prevent misleading matches.
- Verified catalog items receive priority tie-breakers over unverified custom items.
- Configurable thresholds via application settings.
"""

from __future__ import annotations

import re
import uuid
from dataclasses import dataclass
from decimal import Decimal
from typing import Sequence

from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import get_settings
from app.models.nutrition import AIFoodAnalysis, AIFoodAnalysisItem, FoodCatalogItem

# Normalization mapping for Turkish characters
_TR_CHAR_MAP = str.maketrans({
    "ç": "c",
    "ğ": "g",
    "ı": "i",
    "ö": "o",
    "ş": "s",
    "ü": "u",
    "İ": "i",
    "I": "i",
    "Ç": "c",
    "Ğ": "g",
    "Ö": "o",
    "Ş": "s",
    "Ü": "u",
})

PREPARATION_KEYWORDS: dict[str, set[str]] = {
    "raw": {"raw", "cig", "taze", "fresh"},
    "cooked": {"cooked", "pismis", "yemegi", "haslama", "pisme"},
    "grilled": {"grilled", "izgara", "barbecue", "bbq", "mangal"},
    "fried": {"fried", "kizarmis", "kizartma", "pane", "frito"},
    "steamed": {"steamed", "buharda"},
    "baked": {"baked", "firinda", "firin"},
    "boiled": {"boiled", "haslanmis", "haslama"},
    "roasted": {"roasted", "kavrulmus", "kozlenmis", "roast"},
}

COOKED_STATES = {"cooked", "grilled", "fried", "steamed", "baked", "boiled", "roasted"}


def normalize_text(text: str | None) -> str:
    """Normalize text by lowering, translating Turkish chars, and removing non-alphanumeric chars."""
    if not text:
        return ""
    lowered = text.translate(_TR_CHAR_MAP).lower()
    cleaned = re.sub(r"[^\w\s]", " ", lowered)
    return " ".join(cleaned.split())


def _extract_tokens(text: str) -> set[str]:
    """Extract word tokens of length >= 2."""
    normalized = normalize_text(text)
    return {token for token in normalized.split() if len(token) >= 2}


@dataclass(frozen=True)
class CatalogMatchCandidate:
    """Evaluated catalog match candidate for a detected food item."""

    food_catalog_item_id: uuid.UUID
    name_en: str
    name_tr: str
    category: str
    default_portion_grams: Decimal
    calories_per_100g: Decimal
    protein_per_100g: Decimal
    carbs_per_100g: Decimal
    fat_per_100g: Decimal
    fiber_per_100g: Decimal | None
    is_verified: bool
    match_score: float
    match_type: str  # 'exact', 'fuzzy', 'unmatched'


def compute_match_score(
    detected_en: str,
    detected_tr: str,
    preparation_state: str,
    catalog_item: FoodCatalogItem,
) -> tuple[float, str]:
    """Compute normalized match score (0.0 to 1.0) and match classification.

    Applies preparation state sensitivity and verified item tie-breakers.
    """
    settings = get_settings()
    exact_threshold = getattr(settings, "CATALOG_MATCH_EXACT_THRESHOLD", 0.90)
    min_score = getattr(settings, "CATALOG_MATCH_MIN_SCORE", 0.45)

    norm_det_en = normalize_text(detected_en)
    norm_det_tr = normalize_text(detected_tr)
    norm_cat_en = normalize_text(catalog_item.name_en)
    norm_cat_tr = normalize_text(catalog_item.name_tr)

    # 1. Exact Name Match (Bilingual)
    if (norm_det_en and norm_det_en == norm_cat_en) or (norm_det_tr and norm_det_tr == norm_cat_tr):
        score = 1.0
    else:
        # 2. Token & Substring Similarity
        tokens_det_en = _extract_tokens(detected_en)
        tokens_cat_en = _extract_tokens(catalog_item.name_en)
        tokens_det_tr = _extract_tokens(detected_tr)
        tokens_cat_tr = _extract_tokens(catalog_item.name_tr)

        def dice_coefficient(s1: set[str], s2: set[str]) -> float:
            if not s1 or not s2:
                return 0.0
            return (2.0 * len(s1 & s2)) / (len(s1) + len(s2))

        score_en = dice_coefficient(tokens_det_en, tokens_cat_en)
        score_tr = dice_coefficient(tokens_det_tr, tokens_cat_tr)

        # Substring bonus if one name is fully contained in another
        if norm_det_en and norm_cat_en and (norm_det_en in norm_cat_en or norm_cat_en in norm_det_en):
            ratio = min(len(norm_det_en), len(norm_cat_en)) / max(len(norm_det_en), len(norm_cat_en))
            score_en = max(score_en, 0.80 + 0.15 * ratio)

        if norm_det_tr and norm_cat_tr and (norm_det_tr in norm_cat_tr or norm_cat_tr in norm_det_tr):
            ratio = min(len(norm_det_tr), len(norm_cat_tr)) / max(len(norm_det_tr), len(norm_cat_tr))
            score_tr = max(score_tr, 0.80 + 0.15 * ratio)

        score = max(score_en, score_tr)

    # 3. Preparation State Sensitivity
    prep = (preparation_state or "unknown").lower().strip()
    cat_all_text = f"{norm_cat_en} {norm_cat_tr} {normalize_text(catalog_item.category)}"
    cat_tokens = _extract_tokens(cat_all_text)

    if prep in PREPARATION_KEYWORDS:
        target_keywords = PREPARATION_KEYWORDS[prep]
        has_matching_keyword = bool(target_keywords & cat_tokens)

        if has_matching_keyword:
            score += 0.08
        else:
            # Check for conflicting preparation states
            # Conflicting case A: detected is raw, but catalog item has cooked/grilled/fried cues
            if prep == "raw":
                all_cooked_keywords = set().union(*[PREPARATION_KEYWORDS[s] for s in COOKED_STATES])
                if cat_tokens & all_cooked_keywords:
                    score -= 0.35
            # Conflicting case B: detected is cooked/grilled/etc., but catalog item explicitly says raw/cig
            elif prep in COOKED_STATES:
                raw_keywords = PREPARATION_KEYWORDS["raw"]
                if cat_tokens & raw_keywords:
                    score -= 0.35

    # 4. Verified Item Tie-Breaker
    if catalog_item.is_verified:
        score += 0.02

    # Clamp score to [0.0, 1.0]
    final_score = max(0.0, min(1.0, round(score, 3)))

    if final_score >= exact_threshold:
        match_type = "exact"
    elif final_score >= min_score:
        match_type = "fuzzy"
    else:
        match_type = "unmatched"

    return final_score, match_type


async def find_catalog_matches_for_item(
    session: AsyncSession,
    user_id: uuid.UUID,
    food_name_en: str,
    food_name_tr: str,
    preparation_state: str = "unknown",
    limit: int | None = None,
) -> list[CatalogMatchCandidate]:
    """Search the food catalog and return scored candidate matches for a detected food item."""
    settings = get_settings()
    max_limit = limit or getattr(settings, "CATALOG_MATCH_MAX_CANDIDATES", 5)
    min_score = getattr(settings, "CATALOG_MATCH_MIN_SCORE", 0.45)

    # Extract search tokens
    tokens_en = _extract_tokens(food_name_en)
    tokens_tr = _extract_tokens(food_name_tr)
    all_tokens = tokens_en | tokens_tr

    # Base query: visible catalog items (verified global OR owned by current user)
    base_filter = or_(
        FoodCatalogItem.is_verified.is_(True),
        FoodCatalogItem.created_by_user_id == user_id,
    )

    conditions = []
    for tok in list(all_tokens)[:8]:
        if len(tok) >= 3:
            conditions.append(FoodCatalogItem.name_en.ilike(f"%{tok}%"))
            conditions.append(FoodCatalogItem.name_tr.ilike(f"%{tok}%"))

    if conditions:
        stmt = (
            select(FoodCatalogItem)
            .where(base_filter, or_(*conditions))
            .limit(100)
        )
    else:
        # Fallback to broader selection if no valid tokens
        stmt = select(FoodCatalogItem).where(base_filter).limit(100)

    result = await session.execute(stmt)
    candidates_pool = result.scalars().all()

    evaluated: list[CatalogMatchCandidate] = []
    for cat_item in candidates_pool:
        score, match_type = compute_match_score(
            detected_en=food_name_en,
            detected_tr=food_name_tr,
            preparation_state=preparation_state,
            catalog_item=cat_item,
        )
        if score >= min_score:
            evaluated.append(
                CatalogMatchCandidate(
                    food_catalog_item_id=cat_item.id,
                    name_en=cat_item.name_en,
                    name_tr=cat_item.name_tr,
                    category=cat_item.category,
                    default_portion_grams=cat_item.default_portion_grams,
                    calories_per_100g=cat_item.calories_per_100g,
                    protein_per_100g=cat_item.protein_per_100g,
                    carbs_per_100g=cat_item.carbs_per_100g,
                    fat_per_100g=cat_item.fat_per_100g,
                    fiber_per_100g=cat_item.fiber_per_100g,
                    is_verified=cat_item.is_verified,
                    match_score=score,
                    match_type=match_type,
                )
            )

    # Sort descending by match_score, then verified first
    evaluated.sort(key=lambda c: (c.match_score, c.is_verified), reverse=True)
    return evaluated[:max_limit]


async def run_catalog_matching_for_analysis(
    session: AsyncSession,
    user_id: uuid.UUID,
    analysis: AIFoodAnalysis,
    auto_link_exact: bool = True,
) -> dict[uuid.UUID, list[CatalogMatchCandidate]]:
    """Execute catalog matching across all items in an AI food analysis draft.

    Optionally links items to exact matches if not already linked.
    Returns a dictionary mapping item_id -> list of candidate matches.
    """
    matches_by_item: dict[uuid.UUID, list[CatalogMatchCandidate]] = {}

    for item in analysis.items:
        candidates = await find_catalog_matches_for_item(
            session=session,
            user_id=user_id,
            food_name_en=item.food_name_en,
            food_name_tr=item.food_name_tr,
            preparation_state=item.preparation_state,
        )
        matches_by_item[item.id] = candidates

        # Auto-link if exact match exists and item has no catalog item selected
        if auto_link_exact and item.candidate_food_catalog_item_id is None and candidates:
            top_match = candidates[0]
            if top_match.match_type == "exact":
                item.candidate_food_catalog_item_id = top_match.food_catalog_item_id

    await session.flush()
    return matches_by_item
