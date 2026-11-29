from __future__ import annotations

from typing import Any

from ..providers.model_router import ModelRouter
from ..providers.openrouter import OpenRouterClient
from .planner import extract_json_block


class VisualQAAgent:
    """Agent 3: Analyzes screenshots using a vision-capable OpenRouter model."""

    def __init__(self, router: ModelRouter) -> None:
        self.router = router

    def inspect_screenshot(
        self,
        screenshot_bytes: bytes,
        screen_name: str,
        device_config: dict[str, Any],
    ) -> list[dict[str, Any]]:
        if not screenshot_bytes:
            return []
        prompt = (
            "You are Agent 3 (Visual QA Tester) for Kairos.\n"
            f"Screen: {screen_name}\nDevice: {device_config}\n"
            "Inspect the screenshot ONLY for real visual defects: overlapping widgets, "
            "text overflow/clipping, unreadable contrast, misaligned icons, or broken layout.\n"
            "Return a JSON array of findings (empty array [] if clean). Each item:\n"
            '{"title":"...","category":"visual","severity":"P1|P2|P3",'
            '"expected":"...","actual":"...","confidence":0.85,"remediation":"..."}'
        )
        messages = OpenRouterClient.encode_image_message(prompt, screenshot_bytes)
        _, content, _ = self.router.complete(
            "vision",
            messages,
            max_tokens=600,
            require_vision=True,
        )
        parsed = extract_json_block(content)
        if isinstance(parsed, list):
            return [x for x in parsed if isinstance(x, dict)]
        return []
