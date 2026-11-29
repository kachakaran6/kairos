from __future__ import annotations

import re
import subprocess
import time
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from typing import Any


ALLOWED_ACTIONS = frozenset(
    {"tap", "swipe", "input_text", "back", "home", "launch_app", "wait", "done"}
)


class UnsafeActionError(ValueError):
    """Raised when an LLM proposes an unvalidated or disallowed action."""


@dataclass
class AdbDriver:
    """Safe, allowlisted ADB interaction driver for Android emulators & devices."""

    device_id: str | None = None
    package_name: str = "com.samyukt.kairos"
    activity_name: str = ".MainActivity"

    def _base_cmd(self) -> list[str]:
        cmd = ["adb"]
        if self.device_id:
            cmd.extend(["-s", self.device_id])
        return cmd

    def _run(self, args: list[str], timeout: int = 15) -> subprocess.CompletedProcess[bytes]:
        return subprocess.run(
            self._base_cmd() + args,
            capture_output=True,
            timeout=timeout,
            check=False,
        )

    @staticmethod
    def list_devices() -> list[str]:
        proc = subprocess.run(
            ["adb", "devices"],
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        devices: list[str] = []
        for line in proc.stdout.splitlines()[1:]:
            parts = line.strip().split()
            if len(parts) >= 2 and parts[1] == "device":
                devices.append(parts[0])
        return devices

    def launch_app(self) -> None:
        self._run(
            [
                "shell",
                "am",
                "start",
                "-n",
                f"{self.package_name}/{self.activity_name}",
            ]
        )

    def set_dark_mode(self, enabled: bool) -> None:
        mode = "yes" if enabled else "no"
        self._run(["shell", "cmd", "uimode", "night", mode])

    def set_font_scale(self, scale: float) -> None:
        clamped = max(0.85, min(3.1, float(scale)))
        self._run(["shell", "settings", "put", "system", "font_scale", f"{clamped:.2f}"])

    def dump_ui_nodes(self, max_nodes: int = 40) -> list[dict[str, Any]]:
        try:
            self._run(["shell", "uiautomator", "dump", "/sdcard/kairos_ui.xml"], timeout=25)
            proc = self._run(["shell", "cat", "/sdcard/kairos_ui.xml"], timeout=15)
        except (subprocess.TimeoutExpired, OSError):
            return []
        xml_text = proc.stdout.decode("utf-8", errors="ignore")
        if "<hierarchy" not in xml_text:
            return []
        try:
            root = ET.fromstring(xml_text)
        except ET.ParseError:
            return []

        nodes: list[dict[str, Any]] = []
        bounds_re = re.compile(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]")
        for elem in root.iter("node"):
            text = (elem.attrib.get("text") or "").strip()
            desc = (elem.attrib.get("content-desc") or "").strip()
            clickable = elem.attrib.get("clickable") == "true"
            if not (text or desc or clickable):
                continue
            m = bounds_re.match(elem.attrib.get("bounds", ""))
            if not m:
                continue
            x1, y1, x2, y2 = map(int, m.groups())
            cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
            nodes.append(
                {
                    "text": text[:60],
                    "desc": desc[:60],
                    "clickable": clickable,
                    "center": [cx, cy],
                    "size": [x2 - x1, y2 - y1],
                }
            )
            if len(nodes) >= max_nodes:
                break
        return nodes

    def validate_action(self, action: dict[str, Any]) -> dict[str, Any]:
        kind = str(action.get("action", "")).strip().lower()
        if kind not in ALLOWED_ACTIONS:
            raise UnsafeActionError(f"Disallowed action: {kind!r}")
        if kind == "tap":
            x = int(action["x"])
            y = int(action["y"])
            if not (0 <= x <= 4000 and 0 <= y <= 4000):
                raise UnsafeActionError(f"Tap coordinates out of bounds: {x},{y}")
            return {"action": "tap", "x": x, "y": y}
        if kind == "swipe":
            coords = [int(action[k]) for k in ("x1", "y1", "x2", "y2")]
            if any(not (0 <= v <= 4000) for v in coords):
                raise UnsafeActionError(f"Swipe out of bounds: {coords}")
            return {
                "action": "swipe",
                "x1": coords[0],
                "y1": coords[1],
                "x2": coords[2],
                "y2": coords[3],
            }
        if kind == "input_text":
            raw = str(action.get("text", ""))[:80]
            safe = re.sub(r"[^a-zA-Z0-9 .,:_-]", "", raw)
            return {"action": "input_text", "text": safe}
        return {"action": kind}

    def execute_action(self, action: dict[str, Any]) -> dict[str, Any]:
        clean = self.validate_action(action)
        kind = clean["action"]
        if kind == "tap":
            self._run(["shell", "input", "tap", str(clean["x"]), str(clean["y"])])
        elif kind == "swipe":
            self._run(
                [
                    "shell",
                    "input",
                    "swipe",
                    str(clean["x1"]),
                    str(clean["y1"]),
                    str(clean["x2"]),
                    str(clean["y2"]),
                    "300",
                ]
            )
        elif kind == "input_text":
            escaped = clean["text"].replace(" ", "%s")
            if escaped:
                self._run(["shell", "input", "text", escaped])
        elif kind == "back":
            self._run(["shell", "input", "keyevent", "KEYCODE_BACK"])
        elif kind == "home":
            self._run(["shell", "input", "keyevent", "KEYCODE_HOME"])
        elif kind == "launch_app":
            self.launch_app()
        elif kind == "wait":
            time.sleep(1.5)
        return clean
