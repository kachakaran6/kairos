from __future__ import annotations

import json
from typing import Any

from ..providers.model_router import ModelRouter


def extract_json_block(text: str) -> Any:
    """Safely extracts JSON from an LLM response, returning None on failure."""
    stripped = text.strip()
    if "```" in stripped:
        parts = stripped.split("```")
        for part in parts:
            cand = part.strip()
            if cand.startswith("json"):
                cand = cand[4:].strip()
            if cand.startswith("{") or cand.startswith("["):
                try:
                    return json.loads(cand)
                except json.JSONDecodeError:
                    continue
    for start_char, end_char in (("{", "}"), ("[", "]")):
        s = stripped.find(start_char)
        e = stripped.rfind(end_char)
        if s != -1 and e > s:
            try:
                return json.loads(stripped[s : e + 1])
            except json.JSONDecodeError:
                pass
    return None


class TestPlannerAgent:
    """Agent 1: Generates concise, Kairos-specific test objectives."""

    def __init__(self, router: ModelRouter) -> None:
        self.router = router

    def plan(self, persona: dict[str, Any], scenario: dict[str, Any]) -> list[str]:
        prompt = (
            "You are Agent 1 (Test Planner) for the Kairos Flutter app "
            "(tabs: Moments, Now, Widgets; instruments: Alarm, Timer, Stopwatch, Focus, World Clock, Settings).\n"
            f"Persona: {persona['name']} — {persona['profile']}\n"
            f"Scenario: {scenario['name']} — {scenario['objective']}\n"
            "Return a JSON array of 3 to 5 short, concrete test checkpoints."
        )
        try:
            _, content, _ = self.router.complete(
                "planning",
                [{"role": "user", "content": prompt}],
                max_tokens=400,
            )
            parsed = extract_json_block(content)
            if isinstance(parsed, list) and parsed:
                return [str(x) for x in parsed[:5]]
        except Exception:  # noqa: BLE001
            pass
        return [scenario.get("objective", "Verify core screen flow")]
