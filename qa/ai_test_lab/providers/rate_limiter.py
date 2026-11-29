from __future__ import annotations

import random
import threading
import time
from dataclasses import dataclass, field


class BudgetExceededError(RuntimeError):
    """Raised when per-run or daily API request budgets are exhausted."""


@dataclass
class RateLimiter:
    """Thread-safe rate limiter with concurrency cap, backoff+jitter,
    per-model 429 cooldowns, and daily/per-run request budgets."""

    max_concurrency: int = 2
    max_requests_per_run: int = 40
    daily_budget_requests: int = 200
    base_backoff_seconds: float = 1.5
    max_retries: int = 2
    cooldown_seconds: float = 60.0

    _lock: threading.Lock = field(default_factory=threading.Lock, init=False)
    _semaphore: threading.Semaphore = field(init=False)
    _run_requests: int = field(default=0, init=False)
    _daily_requests: int = field(default=0, init=False)
    _day_key: str = field(default="", init=False)
    _cooldown_until: dict[str, float] = field(default_factory=dict, init=False)

    def __post_init__(self) -> None:
        self._semaphore = threading.Semaphore(max(1, self.max_concurrency))
        self._day_key = time.strftime("%Y-%m-%d", time.gmtime())

    def _roll_day_if_needed(self) -> None:
        today = time.strftime("%Y-%m-%d", time.gmtime())
        if today != self._day_key:
            self._day_key = today
            self._daily_requests = 0

    def is_cooled_down(self, model_id: str) -> bool:
        with self._lock:
            until = self._cooldown_until.get(model_id, 0.0)
            return time.monotonic() < until

    def mark_rate_limited(self, model_id: str) -> None:
        with self._lock:
            self._cooldown_until[model_id] = time.monotonic() + self.cooldown_seconds

    def acquire_budget(self) -> None:
        with self._lock:
            self._roll_day_if_needed()
            if self._run_requests >= self.max_requests_per_run:
                raise BudgetExceededError(
                    f"Per-run budget reached ({self.max_requests_per_run} requests)."
                )
            if self._daily_requests >= self.daily_budget_requests:
                raise BudgetExceededError(
                    f"Daily budget reached ({self.daily_budget_requests} requests)."
                )
            self._run_requests += 1
            self._daily_requests += 1

    def stats(self) -> dict[str, int]:
        with self._lock:
            self._roll_day_if_needed()
            return {
                "run_requests": self._run_requests,
                "max_requests_per_run": self.max_requests_per_run,
                "daily_requests": self._daily_requests,
                "daily_budget_requests": self.daily_budget_requests,
            }

    def run_with_limits(self, model_id: str, fn):
        """Executes `fn()` under concurrency & budget limits with jittered backoff."""
        self.acquire_budget()
        with self._semaphore:
            last_exc: Exception | None = None
            for attempt in range(self.max_retries + 1):
                try:
                    return fn()
                except Exception as exc:  # noqa: BLE001
                    last_exc = exc
                    msg = str(exc)
                    if "429" in msg:
                        self.mark_rate_limited(model_id)
                        raise
                    if attempt >= self.max_retries:
                        raise
                    delay = self.base_backoff_seconds * (2**attempt)
                    jitter = random.uniform(0.1, 0.6)
                    time.sleep(delay + jitter)
            assert last_exc is not None
            raise last_exc
