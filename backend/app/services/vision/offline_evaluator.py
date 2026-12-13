"""Offline Provider Evaluation Framework & Synthetic Test Fixtures for Vision Models.

Allows side-by-side offline evaluation of Gemini and OpenAI adapters, schemas, and parsers
without requiring live network connections, external API keys, or paid inference calls.

EVALUATION BOUNDARIES:
- Adapter Correctness: Verified (100% testable offline via deterministic fake transports).
- Structured Output Schema Validity: Verified (100% testable offline against schemas).
- Real-World Visual Recognition Accuracy: NOT MEASURED (Cannot be claimed without real inference).
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from decimal import Decimal
from typing import Any, Literal

import httpx

from app.services.vision.gemini_provider import GeminiVisionProvider
from app.services.vision.interface import (
    DetectedFoodItem,
    VisionRecognitionRequest,
    VisionRecognitionResult,
)
from app.services.vision.model_registry import (
    PRICING_CATALOG_VERSION,
    estimate_recognition_cost,
    get_model_metadata,
)
from app.services.vision.openai_provider import OpenAIVisionProvider

# 1x1 transparent JPEG byte fixture for synthetic testing (Public Domain)
DUMMY_SYNTHETIC_JPEG = (
    b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00"
    b"\xff\xdb\x00C\x00\xff\xc0\x00\x0b\x08\x00\x0a\x00\x0a\x01\x01\x11\x00\xff\xd9"
)


@dataclass(frozen=True)
class OfflineFixtureCase:
    """A deterministic synthetic meal recognition case for offline evaluation."""

    case_id: str
    category: str
    description: str
    gemini_simulated_items: list[dict[str, Any]]
    openai_simulated_items: list[dict[str, Any]]
    expected_items_count: int
    has_unknown_portions: bool
    has_ambiguous_prep: bool
    is_empty_or_invalid: bool = False
    usage_prompt_tokens: int = 300
    usage_completion_tokens: int = 120


# ==============================================================================
# Synthetic Test Dataset (12 Representative Scenarios)
# ==============================================================================

OFFLINE_FIXTURE_DATASET: list[OfflineFixtureCase] = [
    # 1. Turkish Home Cooking
    OfflineFixtureCase(
        case_id="case_01_turkish_home_cooking",
        category="Turkish Home Cooking",
        description="Karnıyarık (stuffed eggplant with minced beef) and Cacık (cucumber yogurt soup)",
        gemini_simulated_items=[
            {
                "food_name_en": "Stuffed Eggplant with Minced Meat",
                "food_name_tr": "Karnıyarık",
                "description": "Baked eggplant filled with seasoned ground meat and tomatoes",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "piece",
                "estimated_grams": 220.0,
                "preparation_state": "baked",
                "confidence_score": 0.96,
                "uncertainty_notes": "Whole single medium eggplant",
            },
            {
                "food_name_en": "Cucumber Yogurt Dip",
                "food_name_tr": "Cacık",
                "description": "Chilled yogurt soup with cucumber and dried mint",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "bowl",
                "estimated_grams": 180.0,
                "preparation_state": "raw",
                "confidence_score": 0.94,
                "uncertainty_notes": "Small glass bowl serving",
            },
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Stuffed Eggplant with Minced Meat",
                "food_name_tr": "Karnıyarık",
                "description": "Eggplant stuffed with minced meat and garnished with green pepper",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "piece",
                "estimated_grams": 230.0,
                "preparation_state": "baked",
                "confidence_score": 0.95,
                "uncertainty_notes": "Standard restaurant portion",
            },
            {
                "food_name_en": "Cucumber Yogurt Dip",
                "food_name_tr": "Cacık",
                "description": "Turkish style cold yogurt with cucumber",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "bowl",
                "estimated_grams": 175.0,
                "preparation_state": "raw",
                "confidence_score": 0.92,
                "uncertainty_notes": "Side bowl",
            },
        ],
        expected_items_count=2,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 2. Grilled Foods
    OfflineFixtureCase(
        case_id="case_02_grilled_foods",
        category="Grilled Foods",
        description="Grilled Turkish meatballs (Köfte) with charred tomato and pepper",
        gemini_simulated_items=[
            {
                "food_name_en": "Grilled Turkish Meatballs",
                "food_name_tr": "Izgara Köfte",
                "description": "Seasoned ground beef patties with visible char grill marks",
                "estimated_portion_quantity": 5.0,
                "portion_unit": "piece",
                "estimated_grams": 175.0,
                "preparation_state": "grilled",
                "confidence_score": 0.98,
                "uncertainty_notes": "5 distinct patties counted on plate",
            },
            {
                "food_name_en": "Grilled Tomato",
                "food_name_tr": "Közlenmiş Domates",
                "description": "Half grilled tomato",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "piece",
                "estimated_grams": 80.0,
                "preparation_state": "grilled",
                "confidence_score": 0.91,
                "uncertainty_notes": "Half tomato piece",
            },
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Grilled Turkish Meatballs",
                "food_name_tr": "Izgara Köfte",
                "description": "Small grilled meat patties",
                "estimated_portion_quantity": 5.0,
                "portion_unit": "piece",
                "estimated_grams": 180.0,
                "preparation_state": "grilled",
                "confidence_score": 0.97,
                "uncertainty_notes": "Count of 5 pieces",
            },
            {
                "food_name_en": "Grilled Tomato",
                "food_name_tr": "Közlenmiş Domates",
                "description": "Charred half tomato",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "piece",
                "estimated_grams": 85.0,
                "preparation_state": "grilled",
                "confidence_score": 0.90,
                "uncertainty_notes": "Garnish portion",
            },
        ],
        expected_items_count=2,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 3. Rice and Bulgur Dishes
    OfflineFixtureCase(
        case_id="case_03_rice_and_bulgur",
        category="Rice and Bulgur Dishes",
        description="Steamed coarse bulgur pilaf with chickpeas",
        gemini_simulated_items=[
            {
                "food_name_en": "Bulgur Pilaf with Chickpeas",
                "food_name_tr": "Nohutlu Bulgur Pilavı",
                "description": "Steamed cracked wheat bulgur with whole chickpeas",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "cup",
                "estimated_grams": 160.0,
                "preparation_state": "steamed",
                "confidence_score": 0.92,
                "uncertainty_notes": "Side dish mound portion",
            }
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Bulgur Pilaf with Chickpeas",
                "food_name_tr": "Nohutlu Bulgur Pilavı",
                "description": "Cooked bulgur grain and chickpeas",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "cup",
                "estimated_grams": 165.0,
                "preparation_state": "cooked",
                "confidence_score": 0.93,
                "uncertainty_notes": "One standard cup portion",
            }
        ],
        expected_items_count=1,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 4. Soups
    OfflineFixtureCase(
        case_id="case_04_soups",
        category="Soups",
        description="Red lentil soup with lemon wedge",
        gemini_simulated_items=[
            {
                "food_name_en": "Red Lentil Soup",
                "food_name_tr": "Kırmızı Mercimek Çorbası",
                "description": "Pureed yellow/red lentil soup",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "bowl",
                "estimated_grams": 250.0,
                "preparation_state": "boiled",
                "confidence_score": 0.97,
                "uncertainty_notes": "Full soup bowl",
            }
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Red Lentil Soup",
                "food_name_tr": "Kırmızı Mercimek Çorbası",
                "description": "Traditional Turkish lentil soup",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "bowl",
                "estimated_grams": 250.0,
                "preparation_state": "boiled",
                "confidence_score": 0.96,
                "uncertainty_notes": "Standard serving bowl",
            }
        ],
        expected_items_count=1,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 5. Salads
    OfflineFixtureCase(
        case_id="case_05_salads",
        category="Salads",
        description="Shepherd's Salad (Çoban Salatası) with olive oil dressing",
        gemini_simulated_items=[
            {
                "food_name_en": "Shepherd's Salad",
                "food_name_tr": "Çoban Salatası",
                "description": "Diced tomatoes, cucumbers, peppers, onions, parsley",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "bowl",
                "estimated_grams": 200.0,
                "preparation_state": "raw",
                "confidence_score": 0.95,
                "uncertainty_notes": "Dressing volume undetermined",
            }
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Shepherd's Salad",
                "food_name_tr": "Çoban Salatası",
                "description": "Chopped vegetable salad with olive oil dressing",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "bowl",
                "estimated_grams": 190.0,
                "preparation_state": "raw",
                "confidence_score": 0.94,
                "uncertainty_notes": "Medium salad bowl",
            }
        ],
        expected_items_count=1,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 6. Breakfast Foods
    OfflineFixtureCase(
        case_id="case_06_breakfast_foods",
        category="Breakfast Foods",
        description="Menemen skillet with Beyaz Peynir (feta cheese) and Simit",
        gemini_simulated_items=[
            {
                "food_name_en": "Menemen",
                "food_name_tr": "Menemen",
                "description": "Eggs scrambled with tomatoes and green peppers in copper pan",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "serving",
                "estimated_grams": 240.0,
                "preparation_state": "cooked",
                "confidence_score": 0.98,
                "uncertainty_notes": "Single pan serving",
            },
            {
                "food_name_en": "White Cheese / Feta",
                "food_name_tr": "Beyaz Peynir",
                "description": "Square slices of Turkish white brined cheese",
                "estimated_portion_quantity": 2.0,
                "portion_unit": "slice",
                "estimated_grams": 60.0,
                "preparation_state": "raw",
                "confidence_score": 0.92,
                "uncertainty_notes": "Two rectangular slices",
            },
            {
                "food_name_en": "Turkish Sesame Bagel",
                "food_name_tr": "Simit",
                "description": "Circular sesame encrusted bread ring",
                "estimated_portion_quantity": 0.5,
                "portion_unit": "piece",
                "estimated_grams": 50.0,
                "preparation_state": "baked",
                "confidence_score": 0.96,
                "uncertainty_notes": "Half simit piece",
            },
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Menemen",
                "food_name_tr": "Menemen",
                "description": "Egg, tomato and pepper dish",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "serving",
                "estimated_grams": 250.0,
                "preparation_state": "cooked",
                "confidence_score": 0.97,
                "uncertainty_notes": "Served in skillet",
            },
            {
                "food_name_en": "White Cheese / Feta",
                "food_name_tr": "Beyaz Peynir",
                "description": "Feta cheese blocks",
                "estimated_portion_quantity": 2.0,
                "portion_unit": "slice",
                "estimated_grams": 65.0,
                "preparation_state": "raw",
                "confidence_score": 0.91,
                "uncertainty_notes": "Portion size approximate",
            },
            {
                "food_name_en": "Turkish Sesame Bagel",
                "food_name_tr": "Simit",
                "description": "Sesame covered bread",
                "estimated_portion_quantity": 0.5,
                "portion_unit": "piece",
                "estimated_grams": 55.0,
                "preparation_state": "baked",
                "confidence_score": 0.95,
                "uncertainty_notes": "Half portion",
            },
        ],
        expected_items_count=3,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 7. Mixed Plates
    OfflineFixtureCase(
        case_id="case_07_mixed_plates",
        category="Mixed Plates",
        description="Mixed kebab plate with chicken skewer, white rice, and sumac onions",
        gemini_simulated_items=[
            {
                "food_name_en": "Grilled Chicken Skewer",
                "food_name_tr": "Tavuk Şiş",
                "description": "Marinated grilled chicken breast cubes on skewer",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "serving",
                "estimated_grams": 180.0,
                "preparation_state": "grilled",
                "confidence_score": 0.96,
                "uncertainty_notes": "6 chunks on skewer",
            },
            {
                "food_name_en": "Cooked White Rice",
                "food_name_tr": "Pirinç Pilavı",
                "description": "Buttery white rice mound",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "cup",
                "estimated_grams": 140.0,
                "preparation_state": "cooked",
                "confidence_score": 0.91,
                "uncertainty_notes": "Cup shaped mold",
            },
            {
                "food_name_en": "Sumac Onion Salad",
                "food_name_tr": "Sumaklı Soğan Salatası",
                "description": "Thin sliced red onions tossed with purple sumac and parsley",
                "estimated_portion_quantity": 2.0,
                "portion_unit": "tbsp",
                "estimated_grams": 30.0,
                "preparation_state": "raw",
                "confidence_score": 0.88,
                "uncertainty_notes": "Small garnish side",
            },
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Grilled Chicken Skewer",
                "food_name_tr": "Tavuk Şiş",
                "description": "Chicken kebab pieces",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "serving",
                "estimated_grams": 185.0,
                "preparation_state": "grilled",
                "confidence_score": 0.95,
                "uncertainty_notes": "One skewer",
            },
            {
                "food_name_en": "Cooked White Rice",
                "food_name_tr": "Pirinç Pilavı",
                "description": "Cooked white rice portion",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "cup",
                "estimated_grams": 145.0,
                "preparation_state": "cooked",
                "confidence_score": 0.92,
                "uncertainty_notes": "One cup serving",
            },
            {
                "food_name_en": "Sumac Onion Salad",
                "food_name_tr": "Sumaklı Soğan Salatası",
                "description": "Onions with sumac",
                "estimated_portion_quantity": 2.0,
                "portion_unit": "tbsp",
                "estimated_grams": 35.0,
                "preparation_state": "raw",
                "confidence_score": 0.87,
                "uncertainty_notes": "Garnish mound",
            },
        ],
        expected_items_count=3,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 8. Multiple Food Items on Single Tray
    OfflineFixtureCase(
        case_id="case_08_multiple_tray_items",
        category="Multiple Food Items",
        description="Buffet cafeteria tray with 4 distinct compartments",
        gemini_simulated_items=[
            {"food_name_en": "Green Bean Stew", "food_name_tr": "Zeytinyağlı Taze Fasulye", "portion_unit": "bowl", "estimated_portion_quantity": 1.0, "estimated_grams": 180.0, "preparation_state": "cooked", "confidence_score": 0.92},
            {"food_name_en": "Plain Yogurt", "food_name_tr": "Yoğurt", "portion_unit": "bowl", "estimated_portion_quantity": 1.0, "estimated_grams": 150.0, "preparation_state": "raw", "confidence_score": 0.96},
            {"food_name_en": "Bread Roll", "food_name_tr": "Ekmek", "portion_unit": "piece", "estimated_portion_quantity": 1.0, "estimated_grams": 60.0, "preparation_state": "baked", "confidence_score": 0.95},
            {"food_name_en": "Fresh Apple", "food_name_tr": "Taze Elma", "portion_unit": "piece", "estimated_portion_quantity": 1.0, "estimated_grams": 150.0, "preparation_state": "raw", "confidence_score": 0.97},
        ],
        openai_simulated_items=[
            {"food_name_en": "Green Bean Stew", "food_name_tr": "Zeytinyağlı Taze Fasulye", "portion_unit": "bowl", "estimated_portion_quantity": 1.0, "estimated_grams": 175.0, "preparation_state": "cooked", "confidence_score": 0.91},
            {"food_name_en": "Plain Yogurt", "food_name_tr": "Yoğurt", "portion_unit": "bowl", "estimated_portion_quantity": 1.0, "estimated_grams": 150.0, "preparation_state": "raw", "confidence_score": 0.95},
            {"food_name_en": "Bread Roll", "food_name_tr": "Ekmek", "portion_unit": "piece", "estimated_portion_quantity": 1.0, "estimated_grams": 65.0, "preparation_state": "baked", "confidence_score": 0.94},
            {"food_name_en": "Fresh Apple", "food_name_tr": "Taze Elma", "portion_unit": "piece", "estimated_portion_quantity": 1.0, "estimated_grams": 155.0, "preparation_state": "raw", "confidence_score": 0.96},
        ],
        expected_items_count=4,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
    ),
    # 9. Visually Ambiguous Preparation State
    OfflineFixtureCase(
        case_id="case_09_ambiguous_prep",
        category="Ambiguous Preparation",
        description="Egg mixture in dish with ambiguous cooking method (fried vs baked)",
        gemini_simulated_items=[
            {
                "food_name_en": "Egg Casserole",
                "food_name_tr": "Fırında veya Tavada Yumurta",
                "description": "Cooked eggs with cheese and spinach",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "slice",
                "estimated_grams": 120.0,
                "preparation_state": "unknown",
                "confidence_score": 0.72,
                "uncertainty_notes": "Cannot determine if pan-fried or oven-baked from crust appearance.",
            }
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Egg Casserole",
                "food_name_tr": "Fırında veya Tavada Yumurta",
                "description": "Baked or fried egg dish",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "slice",
                "estimated_grams": 125.0,
                "preparation_state": "unknown",
                "confidence_score": 0.70,
                "uncertainty_notes": "Preparation ambiguous between baked and fried.",
            }
        ],
        expected_items_count=1,
        has_unknown_portions=False,
        has_ambiguous_prep=True,
    ),
    # 10. Partially Obscured Foods
    OfflineFixtureCase(
        case_id="case_10_partially_obscured",
        category="Partially Obscured Foods",
        description="Beef stew largely covered by puff pastry dough lid",
        gemini_simulated_items=[
            {
                "food_name_en": "Puff Pastry Crust",
                "food_name_tr": "Milföy Hamuru",
                "description": "Golden baked puff pastry topping",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "piece",
                "estimated_grams": 70.0,
                "preparation_state": "baked",
                "confidence_score": 0.95,
                "uncertainty_notes": "Fully visible topping",
            },
            {
                "food_name_en": "Beef Stew",
                "food_name_tr": "Dana Güveç",
                "description": "Partially visible stew contents underneath pastry lid",
                "estimated_portion_quantity": None,
                "portion_unit": "unknown",
                "estimated_grams": None,
                "preparation_state": "cooked",
                "confidence_score": 0.65,
                "uncertainty_notes": "Stew is largely obscured by pastry lid; volume cannot be determined.",
            },
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Puff Pastry Crust",
                "food_name_tr": "Milföy Hamuru",
                "description": "Pastry cover",
                "estimated_portion_quantity": 1.0,
                "portion_unit": "piece",
                "estimated_grams": 75.0,
                "preparation_state": "baked",
                "confidence_score": 0.93,
                "uncertainty_notes": "Visible lid",
            },
            {
                "food_name_en": "Beef Stew",
                "food_name_tr": "Dana Güveç",
                "description": "Meat stew beneath dough",
                "estimated_portion_quantity": None,
                "portion_unit": "unknown",
                "estimated_grams": None,
                "preparation_state": "cooked",
                "confidence_score": 0.62,
                "uncertainty_notes": "Volume obscured by pastry.",
            },
        ],
        expected_items_count=2,
        has_unknown_portions=True,
        has_ambiguous_prep=False,
    ),
    # 11. Unknown Portion Sizes
    OfflineFixtureCase(
        case_id="case_11_unknown_portion_sizes",
        category="Unknown Portion Sizes",
        description="Deep ceramic jar with roasted chickpeas (Leblebi) without scale marker",
        gemini_simulated_items=[
            {
                "food_name_en": "Roasted Chickpeas",
                "food_name_tr": "Sarı Leblebi",
                "description": "Dry roasted yellow chickpeas inside ceramic jar",
                "estimated_portion_quantity": None,
                "portion_unit": "unknown",
                "estimated_grams": None,
                "preparation_state": "roasted",
                "confidence_score": 0.94,
                "uncertainty_notes": "Container depth is not visible; gram weight and portion unknown.",
            }
        ],
        openai_simulated_items=[
            {
                "food_name_en": "Roasted Chickpeas",
                "food_name_tr": "Sarı Leblebi",
                "description": "Roasted yellow chickpeas",
                "estimated_portion_quantity": None,
                "portion_unit": "unknown",
                "estimated_grams": None,
                "preparation_state": "roasted",
                "confidence_score": 0.93,
                "uncertainty_notes": "Opaque deep container; portion undetermined.",
            }
        ],
        expected_items_count=1,
        has_unknown_portions=True,
        has_ambiguous_prep=False,
    ),
    # 12. Empty or Invalid Food Image
    OfflineFixtureCase(
        case_id="case_12_empty_or_invalid",
        category="Empty or Invalid Food Images",
        description="Clean empty white dining table with zero food items present",
        gemini_simulated_items=[],
        openai_simulated_items=[],
        expected_items_count=0,
        has_unknown_portions=False,
        has_ambiguous_prep=False,
        is_empty_or_invalid=True,
    ),
]


# ==============================================================================
# Offline Evaluation Engine
# ==============================================================================


@dataclass
class CaseEvaluationResult:
    """Outcome of evaluating one offline synthetic fixture against an adapter."""

    case_id: str
    category: str
    provider: str
    model_id: str
    adapter_status: Literal["PASS", "FAIL"]
    schema_status: Literal["PASS", "FAIL"]
    detected_items_count: int
    bilingual_names_valid: bool
    preparation_state_valid: bool
    unknown_portions_preserved: bool
    cost_estimated_usd: Decimal
    error_message: str | None = None


@dataclass
class ProviderOfflineReport:
    """Consolidated offline evaluation report for a provider adapter."""

    provider: str
    model_id: str
    pricing_catalog_version: str
    total_cases: int
    passed_cases: int
    failed_cases: int
    adapter_correctness_pct: float
    schema_compliance_pct: float
    case_results: list[CaseEvaluationResult] = field(default_factory=list)
    average_estimated_cost_usd: Decimal = Decimal("0.0")


async def run_offline_provider_evaluation(
    provider_name: Literal["google_gemini", "openai"],
    model_id: str,
) -> ProviderOfflineReport:
    """Execute all 12 synthetic fixtures through the adapter using a deterministic mock HTTP client.

    Guarantees 100% offline execution with zero API keys and zero network calls.
    """
    case_results: list[CaseEvaluationResult] = []
    total_cost = Decimal("0.0")

    for case in OFFLINE_FIXTURE_DATASET:
        # Build simulated upstream JSON payload matching the provider's exact response structure
        if provider_name == "google_gemini":
            simulated_items = case.gemini_simulated_items
            simulated_body = {
                "candidates": [
                    {
                        "content": {
                            "parts": [{"text": json.dumps({"items": simulated_items})}]
                        },
                        "finishReason": "STOP",
                    }
                ],
                "usageMetadata": {
                    "promptTokenCount": case.usage_prompt_tokens,
                    "candidatesTokenCount": case.usage_completion_tokens,
                    "totalTokenCount": case.usage_prompt_tokens + case.usage_completion_tokens,
                },
            }
        else:
            simulated_items = case.openai_simulated_items
            simulated_body = {
                "id": f"chatcmpl-offline-{case.case_id}",
                "choices": [
                    {
                        "finish_reason": "stop",
                        "message": {
                            "role": "assistant",
                            "content": json.dumps({"items": simulated_items}),
                        },
                    }
                ],
                "usage": {
                    "prompt_tokens": case.usage_prompt_tokens,
                    "completion_tokens": case.usage_completion_tokens,
                    "total_tokens": case.usage_prompt_tokens + case.usage_completion_tokens,
                },
            }

        def mock_handler(req: httpx.Request) -> httpx.Response:
            return httpx.Response(200, json=simulated_body)

        mock_http = httpx.AsyncClient(transport=httpx.MockTransport(mock_handler))

        # Instantiate provider with live_calls_enabled=True only within this mocked transport harness
        if provider_name == "google_gemini":
            provider = GeminiVisionProvider(
                api_key="synthetic-offline-key",
                model_name=model_id,
                live_calls_enabled=True,
                http_client=mock_http,
            )
        else:
            provider = OpenAIVisionProvider(
                api_key="synthetic-offline-key",
                model_name=model_id,
                live_calls_enabled=True,
                http_client=mock_http,
            )

        import uuid
        test_req = VisionRecognitionRequest(
            image_bytes=DUMMY_SYNTHETIC_JPEG,
            mime_type="image/jpeg",
            user_id=uuid.uuid4(),
            meal_type_hint=case.category,
        )

        adapter_pass = True
        schema_pass = True
        err_msg: str | None = None
        bilingual_ok = True
        prep_ok = True
        unknown_portions_ok = True
        detected_count = 0
        cost_val = Decimal("0.0")

        try:
            res: VisionRecognitionResult = await provider.recognize_meal(test_req)
            detected_count = len(res.detected_items)

            if detected_count != case.expected_items_count:
                adapter_pass = False
                err_msg = f"Expected {case.expected_items_count} items, got {detected_count}."

            for it in res.detected_items:
                if not it.food_name_en or not it.food_name_tr:
                    bilingual_ok = False
                    schema_pass = False
                if it.preparation_state not in (
                    "raw", "cooked", "grilled", "fried", "steamed", "baked", "boiled", "roasted", "unknown"
                ):
                    prep_ok = False
                    schema_pass = False

            if case.has_unknown_portions:
                has_unknown = any(
                    it.portion_unit == "unknown" and it.estimated_portion_quantity is None
                    for it in res.detected_items
                )
                if not has_unknown:
                    unknown_portions_ok = False
                    adapter_pass = False
                    err_msg = "Expected at least one item with unknown portion, but none found."

            if case.has_ambiguous_prep:
                has_ambiguous = any(it.preparation_state == "unknown" for it in res.detected_items)
                if not has_ambiguous:
                    prep_ok = False
                    adapter_pass = False
                    err_msg = "Expected item with ambiguous (unknown) preparation state."

            # Verify estimated cost in metadata
            est_cost_meta = res.raw_metadata.get("estimated_cost")
            if est_cost_meta and "total_usd" in est_cost_meta:
                cost_val = Decimal(est_cost_meta["total_usd"])
                total_cost += cost_val

        except Exception as exc:
            adapter_pass = False
            schema_pass = False
            err_msg = f"Adapter raised unexpected exception: {exc}"
        finally:
            await mock_http.aclose()

        overall_adapter_status = "PASS" if adapter_pass else "FAIL"
        overall_schema_status = "PASS" if schema_pass else "FAIL"

        case_results.append(
            CaseEvaluationResult(
                case_id=case.case_id,
                category=case.category,
                provider=provider_name,
                model_id=model_id,
                adapter_status=overall_adapter_status,
                schema_status=overall_schema_status,
                detected_items_count=detected_count,
                bilingual_names_valid=bilingual_ok,
                preparation_state_valid=prep_ok,
                unknown_portions_preserved=unknown_portions_ok,
                cost_estimated_usd=cost_val,
                error_message=err_msg,
            )
        )

    passed_count = sum(1 for r in case_results if r.adapter_status == "PASS" and r.schema_status == "PASS")
    total_count = len(case_results)
    avg_cost = (total_cost / Decimal(total_count)).quantize(Decimal("0.000001")) if total_count > 0 else Decimal("0.0")

    return ProviderOfflineReport(
        provider=provider_name,
        model_id=model_id,
        pricing_catalog_version=PRICING_CATALOG_VERSION,
        total_cases=total_count,
        passed_cases=passed_count,
        failed_cases=total_count - passed_count,
        adapter_correctness_pct=round((passed_count / total_count) * 100.0, 2),
        schema_compliance_pct=round((passed_count / total_count) * 100.0, 2),
        case_results=case_results,
        average_estimated_cost_usd=avg_cost,
    )
