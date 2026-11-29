from __future__ import annotations

import time
from pathlib import Path
from typing import Any

from ..agents.accessibility import AccessibilityTesterAgent
from ..agents.explorer import ExploratoryTesterAgent
from ..agents.visual_qa import VisualQAAgent
from ..automation.adb_driver import AdbDriver, UnsafeActionError
from ..automation.screenshot import capture_screenshot


def run_controlled_loop(
    driver: AdbDriver,
    explorer: ExploratoryTesterAgent,
    visual_qa: VisualQAAgent,
    a11y: AccessibilityTesterAgent,
    objective: str,
    persona: dict[str, Any],
    scenario: dict[str, Any],
    run_dir: Path,
    max_steps: int = 8,
    timeout_seconds: int = 120,
) -> dict[str, Any]:
    """Controlled 11-step execution loop with max-step & timeout guards."""
    history: list[dict[str, Any]] = []
    findings: list[dict[str, Any]] = []
    screenshots: list[str] = []
    started = time.monotonic()
    completed = False
    device_label = str(persona.get("device_config", {}).get("device", "android"))
    screen_name = str(scenario.get("feature", "Kairos"))

    driver.launch_app()
    time.sleep(2.0)

    for step in range(1, max_steps + 1):
        if time.monotonic() - started > timeout_seconds:
            break

        ui_nodes = driver.dump_ui_nodes()
        shot_path = run_dir / "screenshots" / f"{scenario['id']}_step_{step:02d}.png"
        shot_bytes = capture_screenshot(driver.device_id, shot_path)
        if shot_bytes:
            screenshots.append(str(shot_path))

        # Accessibility audit on first and middle steps
        if step in (1, max(2, max_steps // 2)):
            findings.extend(a11y.audit_nodes(ui_nodes, screen_name, device_label))

        # Visual QA on first and last captured screenshot
        if shot_bytes and step in (1, max_steps):
            try:
                vis_findings = visual_qa.inspect_screenshot(
                    shot_bytes, screen_name, persona.get("device_config", {})
                )
                for vf in vis_findings:
                    vf.setdefault("device", device_label)
                    vf.setdefault("screen", screen_name)
                    vf["screenshot"] = str(shot_path)
                    findings.append(vf)
            except Exception:  # noqa: BLE001
                pass

        try:
            proposed = explorer.next_action(objective, persona, ui_nodes, history, step)
            if str(proposed.get("action", "")).lower() == "done":
                completed = True
                history.append({"step": step, "action": "done"})
                break
            executed = driver.execute_action(proposed)
            history.append({"step": step, **executed})
        except UnsafeActionError as exc:
            history.append({"step": step, "blocked_action": str(exc)})
            break
        except Exception as exc:  # noqa: BLE001
            history.append({"step": step, "error": str(exc)})
            break

        time.sleep(1.0)

    return {
        "completed": completed,
        "steps_taken": len(history),
        "history": history,
        "screenshots": screenshots,
        "findings": findings,
    }
