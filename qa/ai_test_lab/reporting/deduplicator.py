from __future__ import annotations

from typing import Any


def deduplicate_findings(findings: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Merges duplicate findings sharing (category, screen, normalized title)."""
    seen: dict[tuple[str, str, str], dict[str, Any]] = {}
    severity_rank = {"P0": 0, "P1": 1, "P2": 2, "P3": 3}

    for item in findings:
        key = (
            str(item.get("category", "")).lower().strip(),
            str(item.get("screen", "")).lower().strip(),
            str(item.get("title", "")).lower().strip(),
        )
        if key not in seen:
            seen[key] = dict(item)
        else:
            existing = seen[key]
            old_sev = existing.get("severity", "P3")
            new_sev = item.get("severity", "P3")
            if severity_rank.get(new_sev, 3) < severity_rank.get(old_sev, 3):
                existing["severity"] = new_sev
            existing["confidence"] = max(
                float(existing.get("confidence", 0.0)),
                float(item.get("confidence", 0.0)),
            )

    return sorted(
        seen.values(),
        key=lambda x: severity_rank.get(str(x.get("severity", "P3")), 3),
    )
