from __future__ import annotations

from typing import Any


class AccessibilityTesterAgent:
    """Agent 4: Deterministic + heuristic accessibility audit on UI hierarchy."""

    def audit_nodes(
        self,
        ui_nodes: list[dict[str, Any]],
        screen_name: str,
        device_label: str,
    ) -> list[dict[str, Any]]:
        findings: list[dict[str, Any]] = []
        small_targets: list[str] = []
        unlabeled: list[str] = []

        for node in ui_nodes:
            if not node.get("clickable"):
                continue
            w, h = node.get("size", [0, 0])
            text = (node.get("text") or "").strip()
            desc = (node.get("desc") or "").strip()
            if 0 < w < 96 or 0 < h < 96:
                small_targets.append(text or desc or "unnamed_button")
            if not text and not desc:
                unlabeled.append(f"@{node.get('center')}")

        if small_targets:
            findings.append(
                {
                    "title": f"Small touch targets on {screen_name}",
                    "category": "accessibility",
                    "severity": "P2",
                    "device": device_label,
                    "screen": screen_name,
                    "expected": "All interactive controls >= 48dp",
                    "actual": f"Small clickable elements: {', '.join(small_targets[:4])}",
                    "confidence": 0.78,
                    "remediation": "Ensure minimum 48dp x 48dp hit target.",
                }
            )
        if len(unlabeled) >= 3:
            findings.append(
                {
                    "title": f"Missing semantic labels on {screen_name}",
                    "category": "accessibility",
                    "severity": "P2",
                    "device": device_label,
                    "screen": screen_name,
                    "expected": "Interactive icons have Semantics labels",
                    "actual": f"{len(unlabeled)} clickable nodes lack text/content-desc",
                    "confidence": 0.75,
                    "remediation": "Wrap icon buttons in Semantics(label: ...).",
                }
            )
        return findings
