"""Per-user daily AI Vision quota and monthly platform spend kill-switch.

Provides thread-safe enforcement of:
1. Per-user daily scan caps (e.g., 10 meal scans/day).
2. Platform-wide monthly USD spend ceiling (fail-closed kill-switch; defaults to $0.00).
"""

from __future__ import annotations

import threading
import uuid
from dataclasses import dataclass
from datetime import date, datetime, timezone
from decimal import Decimal
from typing import Protocol

from app.services.vision.interface import (
    VisionConfigurationError,
    VisionRateLimitExceededError,
)


class QuotaStore(Protocol):
    """Pluggable backing store protocol (in-memory, Redis, or PostgreSQL)."""

    def get_user_daily_count(self, user_id: uuid.UUID, day: date) -> int: ...

    def increment_user_daily_count(self, user_id: uuid.UUID, day: date) -> int: ...

    def get_monthly_spend_usd(self, year_month: str) -> Decimal: ...

    def add_monthly_spend_usd(self, year_month: str, amount_usd: Decimal) -> Decimal: ...


class InMemoryQuotaStore:
    """Thread-safe in-memory quota store for single-worker and deterministic test environments."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._user_daily: dict[tuple[uuid.UUID, date], int] = {}
        self._monthly_spend: dict[str, Decimal] = {}

    def get_user_daily_count(self, user_id: uuid.UUID, day: date) -> int:
        with self._lock:
            return self._user_daily.get((user_id, day), 0)

    def increment_user_daily_count(self, user_id: uuid.UUID, day: date) -> int:
        with self._lock:
            key = (user_id, day)
            new_val = self._user_daily.get(key, 0) + 1
            self._user_daily[key] = new_val
            return new_val

    def get_monthly_spend_usd(self, year_month: str) -> Decimal:
        with self._lock:
            return self._monthly_spend.get(year_month, Decimal("0.00"))

    def add_monthly_spend_usd(self, year_month: str, amount_usd: Decimal) -> Decimal:
        with self._lock:
            new_val = self._monthly_spend.get(year_month, Decimal("0.00")) + amount_usd
            self._monthly_spend[year_month] = new_val
            return new_val


@dataclass(frozen=True)
class QuotaDecision:
    """Audit snapshot of a quota and budget check."""

    allowed: bool
    user_daily_used: int
    user_daily_limit: int
    monthly_spend_usd: Decimal
    monthly_budget_usd: Decimal


class VisionQuotaManager:
    """Enforces daily per-user quotas and the monthly platform USD spend kill-switch."""

    def __init__(
        self,
        *,
        daily_user_limit: int = 10,
        monthly_budget_usd: Decimal = Decimal("0.00"),
        store: QuotaStore | None = None,
    ) -> None:
        if daily_user_limit < 0:
            raise ValueError("daily_user_limit must be >= 0")
        if monthly_budget_usd < Decimal("0.00"):
            raise ValueError("monthly_budget_usd must be >= 0.00")

        self._daily_user_limit = daily_user_limit
        self._monthly_budget_usd = monthly_budget_usd
        self._store: QuotaStore = store or InMemoryQuotaStore()
        self._lock = threading.Lock()

    def check_and_record(
        self,
        user_id: uuid.UUID,
        estimated_cost_usd: Decimal,
        *,
        now: datetime | None = None,
    ) -> QuotaDecision:
        """Atomically verify daily user quota + monthly budget cap and record usage.

        Fails closed when:
        - `monthly_budget_usd == 0` and `estimated_cost_usd > 0` (zero-budget guard).
        - `current_monthly_spend + estimated_cost_usd > monthly_budget_usd` (kill-switch).
        - `user_daily_used >= daily_user_limit` (per-user daily rate limit).
        """
        if estimated_cost_usd < Decimal("0.00"):
            raise ValueError("estimated_cost_usd cannot be negative.")

        ref = now or datetime.now(timezone.utc)
        day = ref.date()
        year_month = f"{day.year:04d}-{day.month:02d}"

        with self._lock:
            current_spend = self._store.get_monthly_spend_usd(year_month)
            if current_spend + estimated_cost_usd > self._monthly_budget_usd:
                raise VisionConfigurationError(
                    "Monthly AI vision budget cap reached (kill-switch active). "
                    "Commercial vision calls are halted until the next billing cycle or budget review.",
                    provider_name="cost_governance",
                )

            current_count = self._store.get_user_daily_count(user_id, day)
            if current_count >= self._daily_user_limit:
                raise VisionRateLimitExceededError(
                    f"Daily AI meal scan quota exceeded ({self._daily_user_limit} scans/day). "
                    "You can continue logging meals manually via the food catalog.",
                    provider_name="quota_manager",
                )

            new_count = self._store.increment_user_daily_count(user_id, day)
            new_spend = self._store.add_monthly_spend_usd(year_month, estimated_cost_usd)

            return QuotaDecision(
                allowed=True,
                user_daily_used=new_count,
                user_daily_limit=self._daily_user_limit,
                monthly_spend_usd=new_spend,
                monthly_budget_usd=self._monthly_budget_usd,
            )
