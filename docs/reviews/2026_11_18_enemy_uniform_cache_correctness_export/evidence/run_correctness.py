"""Explicit, bounded correctness stages only. Contains no performance runner."""
from pathlib import Path
import argparse
import json
import os
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parent
GODOT = Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
parser = argparse.ArgumentParser()
parser.add_argument("side", choices=["baseline", "candidate"])
parser.add_argument("stage", choices=["import", "focus", "validate", "test", "test-direct", "capture"])
parser.add_argument("label")
parser.add_argument("--select", default="")
parser.add_argument("--width", type=int, default=1280)
args = parser.parse_args()
project = ROOT / (args.side + "_project")
folder = ROOT / "runs" / args.label
folder.mkdir(parents=True, exist_ok=False)
env_root = ROOT / "isolated_env" / args.label
env = os.environ.copy()
for key, leaf in [("TEMP", "temp"), ("TMP", "temp"), ("APPDATA", "appdata"),
                  ("LOCALAPPDATA", "localappdata")]:
    path = env_root / leaf
    path.mkdir(parents=True, exist_ok=True)
    env[key] = str(path)
env.update(GODOT_BIN=str(GODOT), PYTHONUTF8="1", PYTHONIOENCODING="utf-8")
debug = project / ".agents/skills/godot/scripts/debug"
test = project / ".agents/skills/godot/scripts/test/run_tests.py"
timeout = 180
if args.stage == "import":
    command = [str(GODOT), "--headless", "--path", str(project), "--import"]
elif args.stage in ("focus", "test"):
    selection = "test_enemy_uniform_contract" if args.stage == "focus" else args.select
    if not selection:
        raise SystemExit("Explicit test selection required")
    command = [sys.executable, "-X", "utf8", str(test), str(project), "--framework", "mini",
               "--godot-bin", str(GODOT), "--select", selection, "--timeout", "100",
               "--test-timeout", "30", "--log-file", str(folder / "engine.log"), "--pretty"]
    timeout = 120
elif args.stage == "test-direct":
    if not args.select:
        raise SystemExit("Explicit test selection required")
    runner = project / ".agents/skills/godot/scripts/test/mini_test_runner.gd"
    config = {"tests_dir": "tests", "select": args.select,
              "test_timeout_seconds": 30.0, "strict": False}
    command = [str(GODOT), "--verbose", "--headless", "--debug", "--ignore-error-breaks",
               "--path", str(project), "--script", str(runner), json.dumps(config)]
    timeout = 120
elif args.stage == "validate":
    command = [sys.executable, "-X", "utf8", str(debug / "validate_project.py"), str(project),
               "--godot-bin", str(GODOT), "--timeout", "150", "--warnings-as-errors", "--pretty"]
elif args.stage == "capture":
    height = 720 if args.width == 1280 else 1080
    env.update(UNIFORM_CAPTURE_DIR=str(folder / "captures"),
               UNIFORM_CAPTURE_WIDTH=str(args.width), UNIFORM_CAPTURE_HEIGHT=str(height))
    command = [str(GODOT), "--verbose", "--path", str(project), "--rendering-method", "gl_compatibility",
               "--audio-driver", "Dummy",
               "--resolution", f"{args.width}x{height}", "--position", "40,40",
               "--script", "res://tools/capture_enemy_uniform_contract.gd"]
    timeout = 120

(folder / "invocation.json").write_text(json.dumps({"command": command,
    "cwd": str(project), "timeout_seconds": timeout,
    "stdout_sink": "memory_then_utf8_archive" if args.stage == "test-direct" else "file",
    "environment": {k: env[k] for k in ["TEMP", "TMP", "APPDATA", "LOCALAPPDATA"]}}, indent=2),
    encoding="utf-8")
started = time.monotonic()
timed_out = False
log_path = folder / "stdout.log"
with log_path.open("wb") as log:
    process = subprocess.Popen(command, cwd=project, env=env,
        stdout=subprocess.PIPE if args.stage == "test-direct" else log, stderr=subprocess.STDOUT,
        creationflags=subprocess.CREATE_NO_WINDOW | subprocess.CREATE_NEW_PROCESS_GROUP)
    try:
        if args.stage == "test-direct":
            captured, _ = process.communicate(timeout=timeout)
            log.write(captured)
            code = process.returncode
        else:
            code = process.wait(timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                       capture_output=True, timeout=15)
        if args.stage == "test-direct":
            captured, _ = process.communicate(timeout=15)
            log.write(captured)
        else:
            process.wait(timeout=15)
        code = 124
raw = log_path.read_text(encoding="utf-8", errors="replace")
parsed = None
try:
    parsed = json.loads(raw)
except json.JSONDecodeError:
    markers = [line[len("[MINI_TEST_RESULT] "):] for line in raw.splitlines()
               if line.startswith("[MINI_TEST_RESULT] ")]
    if markers:
        parsed = json.loads(markers[-1])
engine_log = folder / "engine.log"
engine_raw = engine_log.read_text(encoding="utf-8", errors="replace") if engine_log.exists() else raw
errors = [line for line in engine_raw.splitlines()
          if re.search(r"SCRIPT ERROR:|Parse Error:|^ERROR:", line)]
warnings = [line for line in engine_raw.splitlines() if line.startswith("WARNING:")]
summary = {"side": args.side, "stage": args.stage, "exit_code": code, "timeout": timed_out,
    "elapsed_wall_seconds": round(time.monotonic() - started, 2), "errors": errors,
    "warnings": warnings, "result_path": str(folder), "engine_pid": process.pid,
    "parsed_ok": parsed.get("ok") if isinstance(parsed, dict) else None,
    "parsed_counts": parsed.get("counts") if isinstance(parsed, dict) else None}
(folder / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
print(json.dumps(summary, indent=2))
if isinstance(parsed, dict):
    print(json.dumps({k: v for k, v in parsed.items()
                     if k in ["summary", "errors", "tests", "totals"]}, ensure_ascii=False)[:5000])
raise SystemExit(1 if code or errors or warnings or summary["parsed_ok"] is False else 0)
