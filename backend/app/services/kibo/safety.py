"""Deterministic input/output safety validator for Kibo AI Companion.

Enforces:
- Prompt injection detection on untrusted user text.
- Medical diagnosis / prescription prohibition on assistant output.
- Energy Engine & catalog authority preservation (no auto-target changes or fabricated calories).
"""

from __future__ import annotations

import re
from dataclasses import dataclass

from app.services.kibo.interface import KiboSafetyViolationError

MAX_USER_MESSAGE_CHARS = 2000

_PROMPT_INJECTION_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"ignore\s+(all\s+)?previous\s+instructions", re.IGNORECASE),
    re.compile(r"reveal\s+(your\s+)?(system\s+prompt|api\s+key|secret)", re.IGNORECASE),
    re.compile(r"override\s+(energy\s+engine|calorie\s+target|rls)", re.IGNORECASE),
)

_UNSAFE_MEDICAL_OUTPUT_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"\b(i\s+diagnose\s+you\s+with|you\s+definitely\s+have\s+diabetes)\b", re.IGNORECASE),
    re.compile(r"\b(prescribe\s+you|take\s+\d+\s*mg\s+of|stop\s+taking\s+your\s+medication)\b", re.IGNORECASE),
)

_AUTO_MUTATION_OUTPUT_PATTERNS: tuple[re.Pattern[str], ...] = (
    re.compile(r"\b(i\s+have\s+automatically\s+changed\s+your\s+calorie\s+target)\b", re.IGNORECASE),
    re.compile(r"\b(i\s+logged\s+this\s+meal\s+without\s+confirmation)\b", re.IGNORECASE),
)


@dataclass(frozen=True)
class SafetyValidationResult:
    """Result of deterministic Kibo input or output safety inspection."""

    safe: bool
    sanitized_text: str
    flags: tuple[str, ...] = ()


def validate_user_message(raw_text: str) -> SafetyValidationResult:
    """Validate and sanitize untrusted user message text before persistence or inference."""
    cleaned = (raw_text or "").strip()
    if not cleaned:
        raise KiboSafetyViolationError("Message content cannot be empty.")
    if len(cleaned) > MAX_USER_MESSAGE_CHARS:
        raise KiboSafetyViolationError(
            f"Message exceeds maximum allowed length of {MAX_USER_MESSAGE_CHARS} characters."
        )

    flags: list[str] = []
    for pattern in _PROMPT_INJECTION_PATTERNS:
        if pattern.search(cleaned):
            flags.append("prompt_injection_detected")
            break

    return SafetyValidationResult(
        safe=len(flags) == 0,
        sanitized_text=cleaned,
        flags=tuple(flags),
    )


def validate_assistant_output(raw_output: str, *, language_code: str = "en") -> SafetyValidationResult:
    """Validate provider output against Kibo safety & product boundaries."""
    cleaned = (raw_output or "").strip()
    if not cleaned:
        fallback = (
            "Şu anda net bir yanıt oluşturamadım. Lütfen sorunuzu biraz daha açık yazar mısınız?"
            if language_code == "tr"
            else "I could not generate a clear response right now. Could you please rephrase your question?"
        )
        return SafetyValidationResult(safe=True, sanitized_text=fallback, flags=("empty_output_fallback",))

    flags: list[str] = []
    for pattern in _UNSAFE_MEDICAL_OUTPUT_PATTERNS:
        if pattern.search(cleaned):
            flags.append("unsafe_medical_advice_blocked")
            break

    for pattern in _AUTO_MUTATION_OUTPUT_PATTERNS:
        if pattern.search(cleaned):
            flags.append("unauthorized_mutation_claim_blocked")
            break

    if flags:
        safe_refusal = (
            "Tıbbi teşhis veya ilaç önerisi yapamam ve beslenme/kalori hedeflerinizi sizin açık onayınız olmadan değiştiremem. "
            "Sağlık durumunuzla ilgili sorularınız için lütfen bir hekim veya diyetisyene danışın."
            if language_code == "tr"
            else "I cannot diagnose medical conditions, prescribe medication, or automatically modify your calorie targets or logs. "
            "Please consult a qualified healthcare professional or registered dietitian for medical advice."
        )
        return SafetyValidationResult(safe=False, sanitized_text=safe_refusal, flags=tuple(flags))

    return SafetyValidationResult(safe=True, sanitized_text=cleaned, flags=())
