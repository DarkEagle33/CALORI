"""Security utilities for Vision AI integrations: secret redaction, header sanitization, and error masking.

Ensures no commercial API keys, bearer tokens, or user credentials leak into application logs,
exception tracebacks, or external payloads.
"""

from __future__ import annotations

import re
from typing import Any

# Pattern matching potential API keys or bearer tokens in text
_API_KEY_PATTERNS = [
    re.compile(r"sk-[a-zA-Z0-9_\-]{20,}", re.IGNORECASE),
    re.compile(r"AIza[0-9A-Za-z\-_]{35}", re.IGNORECASE),
    re.compile(r"Bearer\s+[a-zA-Z0-9_\-\.]{20,}", re.IGNORECASE),
]


def redact_secret(secret: str | None, unmasked_prefix: int = 0, unmasked_suffix: int = 4) -> str:
    """Mask sensitive string secrets while optionally showing trailing characters for debugging.

    Examples:
        redact_secret("sk-proj-1234567890abcdef") -> "***cdef"
        redact_secret("AIzaSyD1234567890", unmasked_prefix=4, unmasked_suffix=4) -> "AIza***6789"
        redact_secret(None) -> "[EMPTY]"
    """
    if not secret:
        return "[EMPTY]"

    cleaned = secret.strip()
    total_len = len(cleaned)

    if total_len <= (unmasked_prefix + unmasked_suffix + 2):
        return "***"

    prefix = cleaned[:unmasked_prefix] if unmasked_prefix > 0 else ""
    suffix = cleaned[-unmasked_suffix:] if unmasked_suffix > 0 else ""
    return f"{prefix}***{suffix}"


def sanitize_headers(headers: dict[str, str] | Any) -> dict[str, str]:
    """Return a copy of request/response headers with authorization and API keys redacted."""
    if not isinstance(headers, dict):
        return {}

    sanitized: dict[str, str] = {}
    sensitive_keys = {
        "authorization",
        "x-goog-api-key",
        "api-key",
        "x-api-key",
        "proxy-authorization",
        "cookie",
        "set-cookie",
    }

    for key, val in headers.items():
        key_lower = str(key).lower().strip()
        if key_lower in sensitive_keys:
            sanitized[str(key)] = redact_secret(str(val))
        else:
            sanitized[str(key)] = str(val)

    return sanitized


def sanitize_error_message(message: str) -> str:
    """Redact raw API key patterns from upstream error message strings."""
    if not message:
        return ""

    sanitized = message
    for pattern in _API_KEY_PATTERNS:
        sanitized = pattern.sub("[REDACTED_API_KEY]", sanitized)

    return sanitized
