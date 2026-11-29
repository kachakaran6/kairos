from __future__ import annotations

import json
from typing import Any

from ..providers.model_router import ModelRouter
from .planner import extract_json_block


class ExploratoryTesterAgent:
    """Agent 2: Chooses the next safe UI action based on UI hierarchy & goal."""

    def __init__(self, router: ModelRouter) -> None:
        self.router = router

    def next_action(
        self,
        objective: str,
        persona: dict[str, Any],
        ui_nodes: list[dict[str, Any]],
        history: list[dict[str, Any]],
        step: int,
    ) -> dict[str, Any]:
        prompt = (
            "You are Agent 2 (Exploratory Tester) testing the Kairos Android app.\n"
            f"Persona: {persona['name']} ({persona['behavior']})\n"
            f"Objective: {objective}\n"
            f"Step: {step}\n"
            f"Recent actions: {json.dumps(history[-4:])}\n"
            f"Visible UI nodes: {json.dumps(ui_nodes[:25])}\n"
            "Respond ONLY with one JSON object for the next action using one of:\n"
            '{"action":"tap","x":540,"y":1200,"reason":"..."}\n'
            '{"action":"swipe","x1":540,"y1":1600,"x2":540,"y2":700,"reason":"..."}\n'
            '{"action":"input_text","text":"Morning","reason":"..."}\n'
            '{"action":"back","reason":"..."}\n'
            '{"action":"wait","reason":"..."}\n'
            '{"action":"done","reason":"objective verified"}'
        )
        _, content, _ = self.router.complete(
            "planning",
            [{"role": "user", "content": prompt}],
            max_tokens=250,
        )
        parsed = extract_json_block(content)
        if isinstance(parsed, dict) and "action" in parsed:
            return parsed
        return {"action": "wait", "reason": "fallback wait on unparsed response"}
