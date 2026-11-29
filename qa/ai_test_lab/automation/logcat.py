from __future__ import annotations

import subprocess
from pathlib import Path


def clear_logcat(device_id: str | None) -> None:
    cmd = ["adb"]
    if device_id:
        cmd.extend(["-s", device_id])
    cmd.extend(["logcat", "-c"])
    subprocess.run(cmd, capture_output=True, timeout=10, check=False)


def collect_error_logs(device_id: str | None, out_path: Path) -> list[str]:
    """Dumps logcat and extracts Flutter/Android crash or error lines."""
    cmd = ["adb"]
    if device_id:
        cmd.extend(["-s", device_id])
    cmd.extend(["logcat", "-d", "-t", "400"])
    proc = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="ignore",
        timeout=15,
        check=False,
    )
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(proc.stdout, encoding="utf-8")

    markers = ("FATAL EXCEPTION", "FlutterError", "ANR in com.samyukt.kairos", "Unhandled Exception")
    errors = [
        line.strip()
        for line in proc.stdout.splitlines()
        if any(m in line for m in markers)
    ]
    return errors[:25]
