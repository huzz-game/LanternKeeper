"""Capture the actual world and fixed-camera occlusion pairs with isolated saves."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = Path(os.environ.get("LANTERN_WORLD_CAPTURE_OUT",
                            str(ROOT / "docs/reviews/2026_11_17_world_view"))).resolve()


def main() -> int:
    godot = Path(os.environ.get("GODOT_BIN", ""))
    if not godot.is_file():
        raise RuntimeError("Set GODOT_BIN to the Godot executable")
    if any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")):
        raise RuntimeError("Portable Godot bypasses the isolated APPDATA directory")
    env = os.environ.copy()
    isolated = Path(tempfile.mkdtemp(prefix="lantern_world_view_"))
    env["APPDATA"] = str(isolated / "roaming")
    env["XDG_DATA_HOME"] = str(isolated / "data")
    env["LANTERN_WORLD_CAPTURE_OUT"] = str(OUTPUT)
    resolution = os.environ.get("LANTERN_WORLD_CAPTURE_RESOLUTION", "1672x941")
    command = [str(godot), "--path", str(ROOT), "--resolution", resolution,
               "--rendering-driver", "opengl3_angle", "--audio-driver", "Dummy",
               "--fixed-fps", "60", "--verbose", "--script", "res://tools/capture_world_view.gd"]
    started = time.time()
    process = subprocess.run(command, env=env, capture_output=True, text=True,
                             encoding="utf-8", errors="replace", timeout=90)
    log = process.stdout + process.stderr
    (OUTPUT / "capture.log").write_text(log, encoding="utf-8")
    diagnostics = [line for line in log.splitlines()
                   if any(token in line for token in ("SCRIPT ERROR:", "ERROR:", "WARNING:"))]
    # Preserve the pre-existing SeededRng script shutdown reference in the report;
    # do not hide it or classify it as a gameplay pass/fail.
    shutdown_reference = ("Resource still in use: res://core/utils/seeded_rng.gd" in log
                          and "Resource still in use: res://" not in
                          log.replace("Resource still in use: res://core/utils/seeded_rng.gd", ""))
    runtime = [line for line in diagnostics if not (shutdown_reference and (
        line.startswith("WARNING: 3 ObjectDB instances were leaked at exit")
        or line.startswith("ERROR: 1 resources still in use at exit")))]
    manifest_path = OUTPUT / "capture_manifest.json"
    fresh = manifest_path.exists() and manifest_path.stat().st_mtime >= started
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if fresh else {}
    valid = process.returncode == 0 and not runtime and fresh
    captures = manifest.get("captures", [])
    valid &= len(captures) == 5
    user_path = Path(manifest.get("user_data_dir", "")).resolve()
    valid &= user_path.is_relative_to(isolated.resolve())
    for capture in captures:
        path = OUTPUT / capture["file"]
        valid &= path.is_file() and path.stat().st_mtime >= started
        capture["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
    report = {"ok": bool(valid), "command": command, "exit_code": process.returncode,
              "runtime_diagnostics": runtime, "raw_diagnostics": diagnostics,
              "known_seeded_rng_shutdown_reference": shutdown_reference,
              "manifest": manifest}
    (OUTPUT / "capture_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2),
                                               encoding="utf-8")
    print(json.dumps({"ok": bool(valid), "report": str(OUTPUT / "capture_report.json")}))
    return 0 if valid else 1


if __name__ == "__main__":
    raise SystemExit(main())
