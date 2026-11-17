"""Capture actual gameplay and occlusion pairs; reject every engine diagnostic."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import re
import struct
import tempfile
import time

from release_gate import isolated_environment, run_check

ROOT = Path(__file__).resolve().parents[1]
EXPECTED_FILES = {
    "world_gameplay.png", "tree_behind.png", "tree_front.png",
    "rock_behind.png", "rock_front.png",
}


def diagnostics(log: str) -> list[str]:
    clean = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", log)
    markers = ("SCRIPT ERROR:", "SHADER ERROR:", "ERROR:", "WARNING:", "Parse Error:",
               "Resource still in use:", "Leaked instance:")
    return [line for line in clean.splitlines()
            if any(marker in line for marker in markers)
            or ("ObjectDB" in line and "leaked" in line)]


def validate_captures(output: Path, workspace: Path, started_ns: int,
                      resolution: tuple[int, int]) -> dict:
    manifest_path = output / "capture_manifest.json"
    if not manifest_path.is_file() or manifest_path.stat().st_mtime_ns < started_ns:
        raise RuntimeError("Missing or stale capture manifest")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("resolution") != list(resolution):
        raise RuntimeError("Manifest resolution does not match the requested viewport")
    if not manifest.get("user_data_dir"):
        raise RuntimeError("Missing isolated user data path")
    user_path = Path(manifest["user_data_dir"]).resolve()
    if not user_path.is_relative_to((workspace / "userdata").resolve()):
        raise RuntimeError("Capture used a profile outside its isolated workspace")
    captures = manifest.get("captures", [])
    if (len(captures) != len(EXPECTED_FILES)
            or {item.get("file") for item in captures} != EXPECTED_FILES):
        raise RuntimeError("Expected exactly five distinct gameplay/occlusion captures")
    for capture in captures:
        path = output / capture["file"]
        if path.is_symlink() or not path.is_file() or path.stat().st_mtime_ns < started_ns:
            raise RuntimeError(f"Missing, stale, or linked capture: {path.name}")
        data = path.read_bytes()
        if (len(data) < 24 or data[:8] != b"\x89PNG\r\n\x1a\n"
                or struct.unpack(">II", data[16:24]) != resolution):
            raise RuntimeError(f"Capture is not a PNG at the requested resolution: {path.name}")
        capture["sha256"] = hashlib.sha256(data).hexdigest()
    return manifest


def main() -> int:
    godot = Path(os.environ.get("GODOT_BIN", "")).resolve()
    if not godot.is_file():
        raise RuntimeError("Set GODOT_BIN to the Godot executable")
    if any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")):
        raise RuntimeError("Portable Godot bypasses isolated user data")
    size = os.environ.get("LANTERN_WORLD_CAPTURE_RESOLUTION", "1672x941")
    if re.fullmatch(r"[1-9]\d*x[1-9]\d*", size) is None:
        raise ValueError("Capture resolution must be WIDTHxHEIGHT")
    width, height = (int(value) for value in size.split("x"))
    tag = time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}"
    output = Path(os.environ.get("LANTERN_WORLD_CAPTURE_OUT",
                                str(ROOT / "build/reports/world_view" / tag))).resolve()
    if output.exists() and any(output.iterdir()):
        raise RuntimeError("Capture output must be empty; existing evidence will not be overwritten")
    output.mkdir(parents=True, exist_ok=True)
    workspace = Path(tempfile.mkdtemp(prefix="lantern_world_view_"))
    env = isolated_environment(workspace, godot)
    env["LANTERN_WORLD_CAPTURE_OUT"] = str(output)
    command = [str(godot), "--path", str(ROOT), "--resolution", size,
               "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle",
               "--audio-driver", "Dummy", "--fixed-fps", "60", "--verbose",
               "--script", "res://tools/capture_world_view.gd"]
    report: dict = {"ok": False, "command": command, "workspace": str(workspace),
                    "exit_code": None, "manifest": {}, "raw_diagnostics": [],
                    "runtime_diagnostics": [], "measurement": "Visual capture, not a benchmark"}
    started_ns = time.time_ns()
    try:
        # Shared runner owns the process tree and preserves timeout output. It fails
        # on every engine warning/error, including all shutdown leak diagnostics.
        report["execution"] = run_check("capture", command, env, ROOT, output,
                                        timeout=90, structured=False)
        report["exit_code"] = 0
        log = (output / "capture.log").read_text(encoding="utf-8")
        if diagnostics(log):
            raise RuntimeError("Capture contains engine or shutdown diagnostics")
        report["manifest"] = validate_captures(output, workspace, started_ns, (width, height))
        report["ok"] = True
    except Exception as error:
        report["error"] = f"{type(error).__name__}: {error}"
    finally:
        log_path = output / "capture.log"
        if log_path.is_file():
            found = diagnostics(log_path.read_text(encoding="utf-8", errors="replace"))
            report["raw_diagnostics"] = found
            report["runtime_diagnostics"] = found
        (output / "capture_report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"ok": report["ok"], "report": str(output / "capture_report.json")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
