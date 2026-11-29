from __future__ import annotations

import subprocess
from pathlib import Path


def capture_screenshot(device_id: str | None, out_path: Path) -> bytes:
    """Captures a PNG screenshot from the connected Android device/emulator."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = ["adb"]
    if device_id:
        cmd.extend(["-s", device_id])
    cmd.extend(["exec-out", "screencap", "-p"])
    try:
        proc = subprocess.run(cmd, capture_output=True, timeout=35, check=False)
    except (subprocess.TimeoutExpired, OSError):
        return b""
    data = proc.stdout
    if data.startswith(b"\x89PNG"):
        out_path.write_bytes(data)
        return data
    return b""
