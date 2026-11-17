"""Render twelve real-world effects fixtures with isolated saves and strict diagnostics."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import time

from release_gate import isolated_environment

ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    godot = Path(os.environ.get("GODOT_BIN", ""))
    if not godot.is_file():
        raise RuntimeError("Set GODOT_BIN to the Godot executable")
    if any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")):
        raise RuntimeError("Portable Godot does not honor isolated save paths")
    run_dir = ROOT / "build/reports/effects_runs" / (time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}")
    run_dir.mkdir(parents=True)
    env = isolated_environment(run_dir, godot)
    command = [str(godot), "--path", str(ROOT), "--resolution", "1280x720",
               "--fixed-fps", "60", "--script", "res://tools/capture_effects_suite.gd"]
    report = {"ok": False, "kind": "controlled_real_engine_vfx_fixtures", "command": command}
    started = time.time()
    try:
        process = subprocess.run(command, env=env, capture_output=True, text=True,
                                 encoding="utf-8", errors="replace", timeout=90)
        output = process.stdout + process.stderr
        (run_dir / "engine.log").write_text(output, encoding="utf-8")
        report["exit_code"] = process.returncode
        diagnostics = [line for line in output.splitlines()
                       if any(token in line for token in ["SCRIPT ERROR:", "ERROR:", "WARNING:"])]
        report["diagnostics"] = diagnostics
        if process.returncode != 0 or diagnostics:
            raise RuntimeError("Engine diagnostics invalidate this fixture batch; inspect engine.log")
        folder = ROOT / "build/reports/effects"
        manifest_path = folder / "manifest.json"
        if manifest_path.stat().st_mtime < started:
            raise RuntimeError("Fixture manifest was not refreshed by this run")
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        if not Path(manifest["user_data_dir"]).resolve().is_relative_to((run_dir / "userdata").resolve()):
            raise RuntimeError("Godot did not use the isolated user-data directory")
        if len(manifest["captures"]) != 12:
            raise RuntimeError("Missing effect cases")
        for capture in manifest["captures"]:
            path = folder / capture["file"]
            if path.stat().st_mtime < started:
                raise RuntimeError(f"Stale screenshot: {path.name}")
            capture["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
        report.update(ok=True, manifest=manifest)
    except (RuntimeError, subprocess.TimeoutExpired) as error:
        report["failure"] = str(error)
    (run_dir / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"ok": report["ok"], "report": str(run_dir / "report.json")}, ensure_ascii=False))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
