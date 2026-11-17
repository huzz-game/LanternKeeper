"""Run result verification with isolated user data and bounded engine processes."""
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile
import hashlib
import shutil
import time

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "build/result_landscape"
OUT.mkdir(parents=True, exist_ok=True)
env = os.environ.copy()
isolation = Path(tempfile.mkdtemp(prefix="lantern_result_"))
for key, sub in (("TEMP", "temp"), ("TMP", "temp"), ("APPDATA", "roaming"),
                 ("XDG_DATA_HOME", "data")):
    folder = isolation / sub
    folder.mkdir(exist_ok=True)
    env[key] = str(folder)
env["GODOT_BIN"] = "D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
env["PYTHONUTF8"] = "1"
env["LANTERN_RESULT_CAPTURE_DIR"] = str(OUT.resolve())
engine = env["GODOT_BIN"]
dispatcher = str(ROOT / ".agents/skills/godot/scripts/core/dispatcher.gd")
mode = sys.argv[1]
commands = {
    "import": [engine, "--headless", "--path", str(ROOT), "--import"],
    "inspect": [engine, "--headless", "--path", str(ROOT), "--script", dispatcher,
                "inspect_scene", json.dumps({"scene_path":
                    "res://ui/run_end/reference_result/reference_result.tscn"})],
    "validate": [sys.executable, "-X", "utf8",
                 ".agents/skills/godot/scripts/debug/validate_project.py", ".",
                 "--warnings-as-errors", "--timeout", "90"],
    "run": [sys.executable, "-X", "utf8", ".agents/skills/godot/scripts/debug/run_project.py",
            ".", "res://ui/run_end/reference_result/reference_result.tscn",
            "--quit-after", "60", "--timeout", "60"],
    "tests": [sys.executable, "-X", "utf8", ".agents/skills/godot/scripts/test/run_tests.py",
              ".", "--framework", "mini", "--tests-dir", "ui/run_end/reference_result",
              "--strict", "--timeout", "60"],
    "capture": [engine, "--path", str(ROOT), "--audio-driver", "Dummy",
                "--rendering-driver", "opengl3_angle", "--verbose", "--resolution", "1280x720",
                "--script", "res://ui/run_end/reference_result/capture.gd"],
    "scenario": [sys.executable, "-X", "utf8",
                 ".agents/skills/godot/scripts/debug/run_scenario.py", ".",
                 sys.argv[2] if len(sys.argv) > 2 else "", "--headless", "--timeout", "60"],
    "smoke": [sys.executable, "-X", "utf8",
              ".agents/skills/godot/scripts/debug/smoke_scenes.py", ".", "--scenes",
              "res://ui/run_end/reference_result/reference_result.tscn",
              "res://ui/run_end/reference_result/result_flower_map.tscn",
              "--seconds", "2", "--fuzz", "--fuzz-mouse", "--warnings-as-errors",
              "--timeout", "45", "--jobs", "2"],
}
command = ([engine, "--headless", "--path", str(ROOT), "--script", dispatcher,
            sys.argv[2], Path(sys.argv[3]).read_text(encoding="utf-8")]
           if mode == "op" else commands[mode])
source_paths = list((ROOT / "ui/run_end/reference_result").rglob("*.gd"))
source_paths += list((ROOT / "ui/run_end/reference_result").rglob("*.tscn"))
source_paths += list((ROOT / "ui/run_end/reference_result").rglob("*.tres"))
source_paths += list((ROOT / "ui/run_end/reference_result/art").rglob("*.png"))
source_paths += [ROOT / name for name in ("game/bloom/bloom_field.gd",
                "game/bloom/bloom_field.tscn", "assets/shaders/living_meadow.gdshader",
                "game/night/night_world.gd", "game/night/night_world.tscn")]
def hashes():
    return {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in source_paths}
before = hashes()
if mode == "capture" and (OUT / "capture_manifest.json").exists():
    archive = OUT / ("prior_" + str(time.time_ns()))
    archive.mkdir()
    for path in list(OUT.glob("*.png")) + list(OUT.glob("capture*.*")):
        if path.is_file():
            shutil.copy2(path, archive / path.name)
with (OUT / (mode + ".log")).open("w", encoding="utf-8") as output:
    result = subprocess.run(command, cwd=ROOT, env=env, stdout=output,
                            stderr=subprocess.STDOUT, timeout=120)
log = (OUT / (mode + ".log")).read_text(encoding="utf-8")
if mode == "capture":
    after = hashes()
    (OUT / "capture_source_hashes.json").write_text(json.dumps({
        "before": before, "after": after, "stable": before == after}, indent=2), encoding="utf-8")
print(log[-7000:] if mode != "inspect" else log[:1500])
print("exit", result.returncode, "log", OUT / (mode + ".log"))
raise SystemExit(result.returncode)
