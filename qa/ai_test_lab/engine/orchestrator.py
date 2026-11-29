from __future__ import annotations

import json
import subprocess
import time
from pathlib import Path
from typing import Any

from ..agents.accessibility import AccessibilityTesterAgent
from ..agents.explorer import ExploratoryTesterAgent
from ..agents.functional import FunctionalTesterAgent
from ..agents.planner import TestPlannerAgent
from ..agents.reviewer import QAReviewerAgent
from ..agents.visual_qa import VisualQAAgent
from ..automation.adb_driver import AdbDriver
from ..automation.logcat import clear_logcat, collect_error_logs
from ..providers.model_router import ModelRouter
from ..providers.openrouter import OpenRouterClient
from ..providers.rate_limiter import RateLimiter
from ..reporting.exporters import export_all
from .execution_loop import run_controlled_loop


def load_config(base_dir: Path) -> dict[str, Any]:
    cfg_dir = base_dir / "config"
    return {
        "models": json.loads((cfg_dir / "models.json").read_text(encoding="utf-8")),
        "devices": json.loads((cfg_dir / "devices.json").read_text(encoding="utf-8")),
        "personas": json.loads((cfg_dir / "personas.json").read_text(encoding="utf-8")),
        "scenarios": json.loads((cfg_dir / "scenarios.json").read_text(encoding="utf-8")),
    }


def _git_sha() -> str:
    try:
        out = subprocess.check_output(
            ["git", "rev-parse", "--short", "HEAD"],
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=5,
        )
        return out.strip()
    except Exception:  # noqa: BLE001
        return "local"


def run_lab(
    base_dir: Path,
    persona_id: str = "minimal_user",
    scenario_id: str = "smoke_navigation",
    device_id: str | None = None,
    max_steps: int = 6,
) -> dict[str, Any]:
    cfg = load_config(base_dir)
    models_cfg = cfg["models"]
    limits = models_cfg["limits"]

    client = OpenRouterClient(
        chat_url=models_cfg["chat_completions_url"],
        models_url=models_cfg["models_url"],
        timeout_seconds=int(limits["timeout_seconds"]),
    )
    limiter = RateLimiter(
        max_concurrency=int(limits["max_concurrency"]),
        max_requests_per_run=int(limits["max_requests_per_run"]),
        daily_budget_requests=int(limits["daily_budget_requests"]),
    )
    router = ModelRouter(client=client, limiter=limiter, roles=models_cfg["roles"])

    persona = next(
        (p for p in cfg["personas"]["personas"] if p["id"] == persona_id),
        cfg["personas"]["personas"][0],
    )
    scenario = next(
        (s for s in cfg["scenarios"]["scenarios"] if s["id"] == scenario_id),
        cfg["scenarios"]["scenarios"][0],
    )

    devices = AdbDriver.list_devices()
    target_device = device_id or (devices[0] if devices else None)
    run_id = time.strftime("run_%Y%m%d_%H%M%S", time.gmtime())
    run_dir = base_dir / "runs" / run_id
    run_dir.mkdir(parents=True, exist_ok=True)
    started_iso = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    t0 = time.monotonic()

    if not target_device:
        report = {
            "run_id": run_id,
            "build_version": "local",
            "commit_sha": _git_sha(),
            "start_time": started_iso,
            "duration_seconds": round(time.monotonic() - t0, 2),
            "devices": [],
            "personas": [persona["id"]],
            "model": router.select_model("planning"),
            "total_tests": 1,
            "passed_tests": 0,
            "failed_tests": 0,
            "blocked_tests": 1,
            "findings": [],
            "note": "No ADB device or emulator connected.",
        }
        export_all(report, run_dir)
        return report

    driver = AdbDriver(device_id=target_device)
    clear_logcat(target_device)

    planner = TestPlannerAgent(router)
    explorer = ExploratoryTesterAgent(router)
    visual_qa = VisualQAAgent(router)
    a11y = AccessibilityTesterAgent()
    functional = FunctionalTesterAgent()
    reviewer = QAReviewerAgent()

    checkpoints = planner.plan(persona, scenario)
    objective = f"{scenario['objective']} Checkpoints: {'; '.join(checkpoints)}"

    loop_res = run_controlled_loop(
        driver=driver,
        explorer=explorer,
        visual_qa=visual_qa,
        a11y=a11y,
        objective=objective,
        persona=persona,
        scenario=scenario,
        run_dir=run_dir,
        max_steps=min(max_steps, int(limits.get("max_steps_per_scenario", 12))),
    )

    error_logs = collect_error_logs(target_device, run_dir / "logcat.txt")
    raw_findings = list(loop_res["findings"])
    raw_findings.extend(
        functional.evaluate_run(
            scenario=scenario,
            error_logs=error_logs,
            completed=loop_res["completed"],
            device_label=target_device,
        )
    )
    final_findings = reviewer.finalize(raw_findings)

    passed = 1 if (loop_res["completed"] and not error_logs) else 0
    failed = 1 - passed

    report = {
        "run_id": run_id,
        "build_version": "local",
        "commit_sha": _git_sha(),
        "start_time": started_iso,
        "duration_seconds": round(time.monotonic() - t0, 2),
        "devices": [target_device],
        "personas": [persona["id"]],
        "model": router.select_model("planning"),
        "total_tests": 1,
        "passed_tests": passed,
        "failed_tests": failed,
        "blocked_tests": 0,
        "findings": final_findings,
        "screenshots": loop_res["screenshots"],
        "rate_limiter_stats": limiter.stats(),
    }
    export_all(report, run_dir)
    return report
