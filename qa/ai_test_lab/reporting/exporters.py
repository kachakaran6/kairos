from __future__ import annotations

import csv
import html
import io
import json
from pathlib import Path
from typing import Any


def export_all(run_report: dict[str, Any], out_dir: Path) -> dict[str, Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    paths = {
        "json": out_dir / "report.json",
        "markdown": out_dir / "report.md",
        "html": out_dir / "report.html",
        "csv": out_dir / "findings.csv",
    }
    paths["json"].write_text(json.dumps(run_report, indent=2), encoding="utf-8")
    paths["markdown"].write_text(to_markdown(run_report), encoding="utf-8")
    paths["html"].write_text(to_html(run_report), encoding="utf-8")
    paths["csv"].write_text(to_csv(run_report), encoding="utf-8")
    return paths


def to_markdown(run: dict[str, Any]) -> str:
    lines = [
        f"# Kairos AI Test Lab Report — `{run['run_id']}`",
        "",
        f"- **Build:** {run.get('build_version', 'local')} (`{run.get('commit_sha', 'unknown')}`)",
        f"- **Started:** {run['start_time']} ({run['duration_seconds']:.1f}s)",
        f"- **Model:** `{run['model']}`",
        f"- **Tests:** {run['passed_tests']}/{run['total_tests']} passed, {run['failed_tests']} failed, {run.get('blocked_tests', 0)} blocked",
        "",
        "## Findings",
        "",
        "| ID | Severity | Category | Screen | Title | Confidence | Screenshot |",
        "|---|---|---|---|---|---|---|",
    ]
    for f in run.get("findings", []):
        lines.append(
            f"| {f.get('id','')} | {f.get('severity','')} | {f.get('category','')} | "
            f"{f.get('screen','')} | {f.get('title','')} | {f.get('confidence',0):.2f} | "
            f"{f.get('screenshot','—')} |"
        )
    return "\n".join(lines) + "\n"


def to_csv(run: dict[str, Any]) -> str:
    buf = io.StringIO()
    writer = csv.writer(buf)
    writer.writerow(
        ["id", "title", "category", "severity", "device", "screen", "expected", "actual", "confidence", "screenshot", "remediation"]
    )
    for f in run.get("findings", []):
        writer.writerow(
            [
                f.get("id", ""),
                f.get("title", ""),
                f.get("category", ""),
                f.get("severity", ""),
                f.get("device", ""),
                f.get("screen", ""),
                f.get("expected", ""),
                f.get("actual", ""),
                f.get("confidence", ""),
                f.get("screenshot", ""),
                f.get("remediation", ""),
            ]
        )
    return buf.getvalue()


def to_html(run: dict[str, Any]) -> str:
    rows = []
    for f in run.get("findings", []):
        rows.append(
            "<tr>"
            f"<td>{html.escape(str(f.get('id','')))}</td>"
            f"<td>{html.escape(str(f.get('severity','')))}</td>"
            f"<td>{html.escape(str(f.get('category','')))}</td>"
            f"<td>{html.escape(str(f.get('screen','')))}</td>"
            f"<td>{html.escape(str(f.get('title','')))}</td>"
            f"<td>{html.escape(str(f.get('actual','')))}</td>"
            f"<td>{html.escape(str(f.get('screenshot','')))}</td>"
            "</tr>"
        )
    return (
        "<!doctype html><html><head><meta charset='utf-8'>"
        f"<title>Kairos AI Test Lab — {html.escape(str(run['run_id']))}</title>"
        "<style>body{font-family:system-ui;background:#FAF7F2;color:#14120E;padding:24px;}"
        "table{border-collapse:collapse;width:100%;background:#fff;}th,td{border:1px solid #E5DDD2;padding:8px;text-align:left;}</style>"
        "</head><body>"
        f"<h1>Kairos AI Test Lab — {html.escape(str(run['run_id']))}</h1>"
        f"<p>Passed: {run['passed_tests']}/{run['total_tests']} | Failed: {run['failed_tests']} | Model: {html.escape(str(run['model']))}</p>"
        "<table><thead><tr><th>ID</th><th>Severity</th><th>Category</th><th>Screen</th><th>Title</th><th>Actual</th><th>Screenshot</th></tr></thead>"
        f"<tbody>{''.join(rows)}</tbody></table></body></html>"
    )
