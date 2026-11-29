from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from qa.ai_test_lab.automation.adb_driver import AdbDriver, UnsafeActionError
from qa.ai_test_lab.providers.model_router import ModelRouter
from qa.ai_test_lab.providers.openrouter import ModelCapability, OpenRouterClient, OpenRouterError
from qa.ai_test_lab.providers.rate_limiter import BudgetExceededError, RateLimiter
from qa.ai_test_lab.reporting.deduplicator import deduplicate_findings
from qa.ai_test_lab.reporting.exporters import export_all


class _FakeClient(OpenRouterClient):
    def __init__(self) -> None:
        super().__init__(api_key="test-key")
        self.calls: list[str] = []

    def fetch_models(self) -> list[ModelCapability]:
        return [
            ModelCapability("nvidia/nemotron-3-ultra-550b-a55b:free", "Nemotron Ultra", True, False, True, 128000),
            ModelCapability("nvidia/nemotron-3.5-super-vl:free", "Nemotron VL", True, True, False, 64000),
            ModelCapability("openrouter/free", "Free Router", True, True, True, 32000),
        ]

    def chat_completion(self, model: str, messages, max_tokens: int = 1000, temperature: float = 0.2):
        self.calls.append(model)
        if model == "nvidia/nemotron-3-ultra-550b-a55b:free":
            raise OpenRouterError("OpenRouter HTTP 429: rate limited")
        return {"choices": [{"message": {"content": "ok"}}], "usage": {"total_tokens": 12}}


class TestKairosAiTestLab(unittest.TestCase):
    def test_rate_limiter_budget(self) -> None:
        limiter = RateLimiter(max_requests_per_run=2, daily_budget_requests=5)
        limiter.acquire_budget()
        limiter.acquire_budget()
        with self.assertRaises(BudgetExceededError):
            limiter.acquire_budget()

    def test_model_router_fallback_on_error(self) -> None:
        client = _FakeClient()
        limiter = RateLimiter(max_retries=0)
        router = ModelRouter(
            client=client,
            limiter=limiter,
            roles={
                "planning": "nvidia/nemotron-3-ultra-550b-a55b:free",
                "vision": "nvidia/nemotron-3.5-super-vl:free",
                "fallback": "openrouter/free",
            },
        )
        router.refresh_catalog()
        used, content, _ = router.complete("planning", [{"role": "user", "content": "hi"}])
        self.assertEqual(used, "openrouter/free")
        self.assertEqual(content, "ok")

    def test_adb_driver_rejects_unsafe_actions(self) -> None:
        driver = AdbDriver()
        with self.assertRaises(UnsafeActionError):
            driver.validate_action({"action": "rm -rf /"})
        with self.assertRaises(UnsafeActionError):
            driver.validate_action({"action": "tap", "x": 99999, "y": 100})
        valid = driver.validate_action({"action": "tap", "x": 540, "y": 1200})
        self.assertEqual(valid["action"], "tap")

    def test_deduplicator_and_exporters(self) -> None:
        merged = deduplicate_findings(
            [
                {"title": "Overflow", "category": "visual", "screen": "Now", "severity": "P2", "confidence": 0.7},
                {"title": "Overflow", "category": "visual", "screen": "Now", "severity": "P1", "confidence": 0.9},
            ]
        )
        self.assertEqual(len(merged), 1)
        self.assertEqual(merged[0]["severity"], "P1")
        self.assertEqual(merged[0]["confidence"], 0.9)

        with tempfile.TemporaryDirectory() as tmp:
            paths = export_all(
                {
                    "run_id": "run_test",
                    "start_time": "2026-11-29T00:00:00Z",
                    "duration_seconds": 1.2,
                    "model": "openrouter/free",
                    "total_tests": 1,
                    "passed_tests": 1,
                    "failed_tests": 0,
                    "findings": merged,
                },
                Path(tmp),
            )
            for p in paths.values():
                self.assertTrue(p.exists())


if __name__ == "__main__":
    unittest.main()
