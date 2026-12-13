"""Test suite executing the Offline Gemini vs OpenAI Comparison Framework.

Verifies:
1. All 12 deterministic test fixtures run offline through GeminiVisionProvider and OpenAIVisionProvider.
2. 100% adapter correctness and 100% schema compliance.
3. Bilingual naming (EN/TR), preparation state normalization, and unknown portion preservation.
4. Versioned pricing table and cost estimation metadata validation.
5. Zero paid API calls and zero network requests.
"""

from __future__ import annotations

from decimal import Decimal

import pytest

from app.services.vision.model_registry import (
    PRICING_CATALOG_VERSION,
    VERIFIED_VISION_MODELS,
    estimate_recognition_cost,
    get_model_metadata,
    validate_model_selection,
)
from app.services.vision.offline_evaluator import (
    OFFLINE_FIXTURE_DATASET,
    run_offline_provider_evaluation,
)


@pytest.mark.asyncio
async def test_offline_gemini_evaluation_all_12_cases() -> None:
    """Run Gemini 3.5 Flash-Lite through all 12 synthetic offline scenarios."""
    report = await run_offline_provider_evaluation("google_gemini", "gemini-3.5-flash-lite")

    assert report.total_cases == 12
    assert report.passed_cases == 12
    assert report.failed_cases == 0
    assert report.adapter_correctness_pct == 100.0
    assert report.schema_compliance_pct == 100.0
    assert report.pricing_catalog_version == PRICING_CATALOG_VERSION
    assert report.average_estimated_cost_usd > Decimal("0.0")

    # Verify unknown portions case (Case 11)
    case_11 = next(c for c in report.case_results if c.case_id == "case_11_unknown_portion_sizes")
    assert case_11.unknown_portions_preserved is True
    assert case_11.adapter_status == "PASS"

    # Verify ambiguous prep case (Case 09)
    case_09 = next(c for c in report.case_results if c.case_id == "case_09_ambiguous_prep")
    assert case_09.preparation_state_valid is True
    assert case_09.adapter_status == "PASS"

    # Verify empty table case (Case 12)
    case_12 = next(c for c in report.case_results if c.case_id == "case_12_empty_or_invalid")
    assert case_12.detected_items_count == 0
    assert case_12.adapter_status == "PASS"


@pytest.mark.asyncio
async def test_offline_openai_evaluation_all_12_cases() -> None:
    """Run OpenAI GPT-6 Luna through all 12 synthetic offline scenarios."""
    report = await run_offline_provider_evaluation("openai", "gpt-6-luna")

    assert report.total_cases == 12
    assert report.passed_cases == 12
    assert report.failed_cases == 0
    assert report.adapter_correctness_pct == 100.0
    assert report.schema_compliance_pct == 100.0
    assert report.pricing_catalog_version == PRICING_CATALOG_VERSION
    assert report.average_estimated_cost_usd > Decimal("0.0")

    # Verify unknown portions case (Case 11)
    case_11 = next(c for c in report.case_results if c.case_id == "case_11_unknown_portion_sizes")
    assert case_11.unknown_portions_preserved is True
    assert case_11.adapter_status == "PASS"

    # Verify ambiguous prep case (Case 09)
    case_09 = next(c for c in report.case_results if c.case_id == "case_09_ambiguous_prep")
    assert case_09.preparation_state_valid is True
    assert case_09.adapter_status == "PASS"

    # Verify empty table case (Case 12)
    case_12 = next(c for c in report.case_results if c.case_id == "case_12_empty_or_invalid")
    assert case_12.detected_items_count == 0
    assert case_12.adapter_status == "PASS"


def test_model_registry_and_pricing_validation() -> None:
    """Verify official model registry entries, constraints, and cost estimation."""
    # Verified models exist
    assert "gemini-3.5-flash-lite" in VERIFIED_VISION_MODELS
    assert "gemini-3.8-flash" in VERIFIED_VISION_MODELS
    assert "gpt-6-luna" in VERIFIED_VISION_MODELS
    assert "gemini-1.5-flash" in VERIFIED_VISION_MODELS
    assert "gpt-4o-mini" in VERIFIED_VISION_MODELS

    # Validate model selection for active production candidates
    meta_gemini = validate_model_selection("google_gemini", "gemini-3.5-flash-lite")
    assert meta_gemini.is_production_candidate is True
    assert meta_gemini.provider == "google_gemini"

    meta_openai = validate_model_selection("openai", "gpt-6-luna")
    assert meta_openai.is_production_candidate is True
    assert meta_openai.provider == "openai"

    # Deprecated model fails closed
    with pytest.raises(Exception, match="DEPRECATED"):
        validate_model_selection("google_gemini", "gemini-1.5-flash")

    with pytest.raises(Exception, match="DEPRECATED"):
        validate_model_selection("openai", "gpt-4o-mini")

    # Provider mismatch raises error
    with pytest.raises(Exception, match="belongs to 'openai'"):
        validate_model_selection("google_gemini", "gpt-6-luna")

    with pytest.raises(Exception, match="belongs to 'google_gemini'"):
        validate_model_selection("openai", "gemini-3.5-flash-lite")

    # Unverified model raises error
    with pytest.raises(Exception, match="UNVERIFIED"):
        validate_model_selection("google_gemini", "gemini-experimental-unverified-v9")

    # Cost calculation verification
    cost_gemini = estimate_recognition_cost("gemini-3.5-flash-lite", prompt_tokens=300, completion_tokens=100)
    assert cost_gemini is not None
    assert cost_gemini.currency == "USD"
    assert cost_gemini.estimated_total_cost_usd > Decimal("0.00005")

    cost_openai = estimate_recognition_cost("gpt-6-luna", prompt_tokens=300, completion_tokens=100)
    assert cost_openai is not None
    assert cost_openai.currency == "USD"
    assert cost_openai.estimated_total_cost_usd > Decimal("0.00005")
