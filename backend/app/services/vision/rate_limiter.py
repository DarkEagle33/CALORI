"""Per-user sliding window rate limiter for Vision AI recognition endpoints.

Protects against spamming, denial of service, and excessive resource utilization.
"""

from __future__ import annotations

import threading
import time
import uuid
from collections import defaultdict


class PerUserSlidingWindowRateLimiter:
    """Thread-safe in-memory sliding window rate limiter keyed by user_id."""

    def __init__(self, max_requests: int = 10, window_seconds: float = 60.0) -> None:
        self.max_requests = max_requests
        self.window_seconds = window_seconds
        self._history: dict[uuid.UUID, list[float]] = defaultdict(list)
        self._lock = threading.Lock()

    def acquire(self, user_id: uuid.UUID) -> tuple[bool, int]:
        """Attempt to acquire a request token.

        Returns:
            (allowed: bool, retry_after_seconds: int)
        """
        now = time.monotonic()
        cutoff = now - self.window_seconds

        with self._lock:
            timestamps = self._history[user_id]
            # Evict timestamps outside sliding window
            self._history[user_id] = [t for t in timestamps if t > cutoff]
            current_timestamps = self._history[user_id]

            if len(current_timestamps) >= self.max_requests:
                earliest_active = current_timestamps[0]
                retry_after = max(1, int(earliest_active + self.window_seconds - now + 0.999))
                return False, retry_after

            current_timestamps.append(now)
            return True, 0

    def reset(self, user_id: uuid.UUID | None = None) -> None:
        """Reset rate limiter state (used in testing)."""
        with self._lock:
            if user_id is not None:
                self._history.pop(user_id, None)
            else:
                self._history.clear()


_limiter_lock = threading.Lock()
_global_rate_limiter: PerUserSlidingWindowRateLimiter | None = None


def get_vision_rate_limiter() -> PerUserSlidingWindowRateLimiter:
    """Return the vision endpoint rate limiter initialized from application settings.

    ARCHITECTURAL LIMITATION NOTICE:
    - This rate limiter is strictly process-local and worker-local (in-memory).
    - It is NOT distributed across multiple server instances or worker processes.
    - It is NOT persistent across application restarts.
    - Rate limit thresholds are configurable via VISION_RATE_LIMIT_PER_MINUTE.
    """
    global _global_rate_limiter
    if _global_rate_limiter is None:
        with _limiter_lock:
            if _global_rate_limiter is None:
                from app.core.config import get_settings

                settings = get_settings()
                limit = getattr(settings, "VISION_RATE_LIMIT_PER_MINUTE", 10)
                _global_rate_limiter = PerUserSlidingWindowRateLimiter(
                    max_requests=limit,
                    window_seconds=60.0,
                )
    return _global_rate_limiter

