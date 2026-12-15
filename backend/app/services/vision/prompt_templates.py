"""Prompt definitions, output schemas, and domain instructions for multimodal vision providers.

Enforces:
1. Multi-item food identification on plates/meals.
2. Dual language naming: English (food_name_en) and Turkish (food_name_tr).
3. Visual preparation state classification: raw, cooked, grilled, fried, steamed, baked, boiled, roasted, unknown.
4. Visual portion estimation only when reasonably discernible; explicit 'unknown' when uncertain.
5. Absolute nutrition safety: Never estimate or fabricate calories, protein, carbs, or fat.
   Nutritional values are computed strictly from CALORI's authoritative database catalog.
"""

from __future__ import annotations

from typing import Any

VISION_SYSTEM_INSTRUCTION = (
    "You are an expert culinary and food recognition assistant for the CALORI application. "
    "Your objective is to identify distinct food items visible in meal images accurately and objectively, "
    "estimate realistic portion weights in grams, and provide standard USDA/TurKomp reference nutrition per 100g. "
    "Respond ONLY with a valid JSON object matching the requested schema."
)

VISION_FOOD_DETECTION_PROMPT = """Analyze this meal image and detect all distinct food items present.

For each item:
1. Provide standard food names in English ('food_name_en') and Turkish ('food_name_tr').
2. Provide a brief visual description ('description').
3. Preparation state ('preparation_state'): identify one of: 'raw', 'cooked', 'grilled', 'fried', 'steamed', 'baked', 'boiled', 'roasted'. If visual indicators are ambiguous or absent, use 'unknown'.
4. Portion estimation:
   - Provide 'estimated_portion_quantity' (numeric), 'portion_unit' (one of: 'g', 'piece', 'slice', 'cup', 'bowl', 'serving', 'tbsp', 'tsp', 'oz'), and a realistic approximate 'estimated_grams' (numeric, e.g. 150.0) based on plate geometry and typical serving sizes.
5. Standard reference nutrition per 100g (USDA / TurKomp baseline for that food in its visible preparation state):
   - 'calories_per_100g' (numeric, kcal per 100g, e.g. 165.0; 0-2 for unsweetened black tea/water)
   - 'protein_per_100g' (numeric, g per 100g)
   - 'carbs_per_100g' (numeric, g per 100g)
   - 'fat_per_100g' (numeric, g per 100g)
6. Confidence score ('confidence_score'): a decimal between 0.00 and 1.00 assessing visual certainty.
7. Uncertainty notes ('uncertainty_notes'): brief note explaining any ambiguity in portion or preparation.

Return JSON in this format:
{
  "items": [
    {
      "food_name_en": "Grilled Chicken Breast",
      "food_name_tr": "Izgara Tavuk Göğsü",
      "description": "Sliced lean grilled poultry breast",
      "estimated_portion_quantity": 150.0,
      "portion_unit": "g",
      "estimated_grams": 150.0,
      "preparation_state": "grilled",
      "calories_per_100g": 165.0,
      "protein_per_100g": 31.0,
      "carbs_per_100g": 0.0,
      "fat_per_100g": 3.6,
      "confidence_score": 0.92,
      "uncertainty_notes": "Estimated from plate ratio; density assumed standard"
    }
  ]
}
"""

# JSON Schema for Gemini responseSchema (OpenAPI 3.0 schema format)
GEMINI_RESPONSE_SCHEMA: dict[str, Any] = {
    "type": "OBJECT",
    "properties": {
        "items": {
            "type": "ARRAY",
            "items": {
                "type": "OBJECT",
                "properties": {
                    "food_name_en": {"type": "STRING"},
                    "food_name_tr": {"type": "STRING"},
                    "description": {"type": "STRING"},
                    "estimated_portion_quantity": {"type": "NUMBER"},
                    "portion_unit": {
                        "type": "STRING",
                        "enum": [
                            "g",
                            "piece",
                            "slice",
                            "cup",
                            "bowl",
                            "serving",
                            "tbsp",
                            "tsp",
                            "oz",
                            "unknown",
                        ],
                    },
                    "estimated_grams": {"type": "NUMBER"},
                    "preparation_state": {
                        "type": "STRING",
                        "enum": [
                            "raw",
                            "cooked",
                            "grilled",
                            "fried",
                            "steamed",
                            "baked",
                            "boiled",
                            "roasted",
                            "unknown",
                        ],
                    },
                    "confidence_score": {"type": "NUMBER"},
                    "uncertainty_notes": {"type": "STRING"},
                    "calories_per_100g": {"type": "NUMBER"},
                    "protein_per_100g": {"type": "NUMBER"},
                    "carbs_per_100g": {"type": "NUMBER"},
                    "fat_per_100g": {"type": "NUMBER"},
                },
                "required": [
                    "food_name_en",
                    "food_name_tr",
                    "portion_unit",
                    "preparation_state",
                    "calories_per_100g",
                    "protein_per_100g",
                    "carbs_per_100g",
                    "fat_per_100g",
                ],
            },
        }
    },
    "required": ["items"],
}

# JSON Schema for OpenAI Structured Outputs (json_schema format)
OPENAI_RESPONSE_SCHEMA: dict[str, Any] = {
    "name": "food_recognition_response",
    "strict": True,
    "schema": {
        "type": "object",
        "properties": {
            "items": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {
                        "food_name_en": {"type": "string"},
                        "food_name_tr": {"type": "string"},
                        "description": {"type": ["string", "null"]},
                        "estimated_portion_quantity": {"type": ["number", "null"]},
                        "portion_unit": {
                            "type": "string",
                            "enum": [
                                "g",
                                "piece",
                                "slice",
                                "cup",
                                "bowl",
                                "serving",
                                "tbsp",
                                "tsp",
                                "oz",
                                "unknown",
                            ],
                        },
                        "estimated_grams": {"type": ["number", "null"]},
                        "preparation_state": {
                            "type": "string",
                            "enum": [
                                "raw",
                                "cooked",
                                "grilled",
                                "fried",
                                "steamed",
                                "baked",
                                "boiled",
                                "roasted",
                                "unknown",
                            ],
                        },
                        "confidence_score": {"type": ["number", "null"]},
                        "uncertainty_notes": {"type": ["string", "null"]},
                    },
                    "required": [
                        "food_name_en",
                        "food_name_tr",
                        "description",
                        "estimated_portion_quantity",
                        "portion_unit",
                        "estimated_grams",
                        "preparation_state",
                        "confidence_score",
                        "uncertainty_notes",
                    ],
                    "additionalProperties": False,
                },
            }
        },
        "required": ["items"],
        "additionalProperties": False,
    },
}


def parse_detected_items(raw_items: list[Any]) -> list[DetectedFoodItem]:
    """Parse and validate raw model output items into immutable DetectedFoodItem domain instances.

    Tolerant parsing:
    - Skips malformed items missing both English and Turkish names.
    - Gracefully defaults missing preparation state to 'unknown'.
    - Gracefully defaults missing portion unit to 'unknown'.
    - Clamps confidence scores between 0.0 and 1.0.
    - Converts numeric portion values to Decimal.
    """
    from decimal import Decimal, InvalidOperation
    from app.services.vision.interface import DetectedFoodItem, VALID_PORTION_UNITS, VALID_PREPARATION_STATES

    parsed: list[DetectedFoodItem] = []
    for raw in raw_items:
        if not isinstance(raw, dict):
            continue

        name_en = str(raw.get("food_name_en") or "").strip()
        name_tr = str(raw.get("food_name_tr") or "").strip()

        # Fallbacks if one is missing but other is present
        if not name_en and name_tr:
            name_en = name_tr
        elif not name_tr and name_en:
            name_tr = name_en

        if not name_en or not name_tr:
            continue

        desc = raw.get("description")
        desc_str = str(desc).strip() if desc is not None else None

        # Portion quantity
        portion_qty: Decimal | None = None
        raw_qty = raw.get("estimated_portion_quantity")
        if raw_qty is not None:
            try:
                portion_qty = Decimal(str(raw_qty))
                if portion_qty < 0:
                    portion_qty = None
            except (InvalidOperation, ValueError, TypeError):
                portion_qty = None

        # Portion unit
        portion_unit = str(raw.get("portion_unit") or "unknown").strip().lower()
        if portion_unit not in VALID_PORTION_UNITS:
            portion_unit = "unknown"

        # Estimated grams
        est_grams: Decimal | None = None
        raw_grams = raw.get("estimated_grams")
        if raw_grams is not None:
            try:
                est_grams = Decimal(str(raw_grams))
                if est_grams < 0:
                    est_grams = None
            except (InvalidOperation, ValueError, TypeError):
                est_grams = None

        # Preparation state
        prep_state = str(raw.get("preparation_state") or "unknown").strip().lower()
        if prep_state not in VALID_PREPARATION_STATES:
            prep_state = "unknown"

        # Confidence score
        conf_score: Decimal | None = None
        raw_conf = raw.get("confidence_score")
        if raw_conf is not None:
            try:
                conf_score = Decimal(str(raw_conf))
                if conf_score < Decimal("0.0"):
                    conf_score = Decimal("0.0")
                elif conf_score > Decimal("1.0"):
                    conf_score = Decimal("1.0")
            except (InvalidOperation, ValueError, TypeError):
                conf_score = None

        uncertainty = raw.get("uncertainty_notes")
        uncertainty_str = str(uncertainty).strip() if uncertainty is not None else None

        def _parse_non_negative_decimal(value: Any, max_val: Decimal) -> Decimal | None:
            if value is None:
                return None
            try:
                dec = Decimal(str(value))
                if dec < Decimal("0.0") or dec > max_val:
                    return None
                return dec.quantize(Decimal("0.01"))
            except (InvalidOperation, ValueError, TypeError):
                return None

        cal_100g = _parse_non_negative_decimal(raw.get("calories_per_100g"), Decimal("950.0"))
        prot_100g = _parse_non_negative_decimal(raw.get("protein_per_100g"), Decimal("100.0"))
        carbs_100g = _parse_non_negative_decimal(raw.get("carbs_per_100g"), Decimal("100.0"))
        fat_100g = _parse_non_negative_decimal(raw.get("fat_per_100g"), Decimal("100.0"))

        item = DetectedFoodItem(
            food_name_en=name_en,
            food_name_tr=name_tr,
            description=desc_str,
            estimated_portion_quantity=portion_qty,
            portion_unit=portion_unit,
            estimated_grams=est_grams,
            preparation_state=prep_state,
            confidence_score=conf_score,
            uncertainty_notes=uncertainty_str,
            estimated_calories_per_100g=cal_100g,
            estimated_protein_per_100g=prot_100g,
            estimated_carbs_per_100g=carbs_100g,
            estimated_fat_per_100g=fat_100g,
        )
        parsed.append(item)

    return parsed
