from __future__ import annotations

from typing import Any

from ..reporting.deduplicator import deduplicate_findings


class QAReviewerAgent:
    """Agent 6: Consolidates, deduplicates, and assigns IDs to findings."""

    def finalize(self, raw_findings: list[dict[str, Any]]) -> list[dict[str, Any]]:
        merged = deduplicate_findings(raw_findings)
        for idx, item in enumerate(merged, start=1):
            item.setdefault("id", f"KAI-{idx:03d}")
            item.setdefault("verification_status", "unverified" if item.get("confidence", 0) < 0.75 else "verified")
        return merged
