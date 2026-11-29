from __future__ import annotations

from typing import Any


class FunctionalTesterAgent:
    """Agent 5: Verifies runtime logs & scenario completion status."""

    def evaluate_run(
        self,
        scenario: dict[str, Any],
        error_logs: list[str],
        completed: bool,
        device_label: str,
    ) -> list[dict[str, Any]]:
        findings: list[dict[str, Any]] = []
        if error_logs:
            findings.append(
                {
                    "title": f"Runtime error/crash during {scenario['name']}",
                    "category": "crash",
                    "severity": "P0",
                    "device": device_label,
                    "screen": scenario.get("feature", "Unknown"),
                    "expected": "Zero FATAL EXCEPTION or FlutterError in logcat",
                    "actual": error_logs[0][:220],
                    "confidence": 0.98,
                    "remediation": "Inspect attached logcat snippet and fix exception.",
                }
            )
        if not completed:
            findings.append(
                {
                    "title": f"Scenario did not complete within step budget: {scenario['name']}",
                    "category": "functional",
                    "severity": "P1",
                    "device": device_label,
                    "screen": scenario.get("feature", "Unknown"),
                    "expected": scenario.get("objective", ""),
                    "actual": "Step budget exhausted before objective completion.",
                    "confidence": 0.70,
                    "remediation": "Review action trace and UI reachability.",
                }
            )
        return findings
