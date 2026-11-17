"""Bounded natural first-night QA, not a benchmark or a difficulty adjustment tool.

Every seed runs the real application with a fresh isolated profile. Optional,
explicit unlock fixtures only open a requested character/map before the run.
The driver supplies movement and menu/skill intents; defeats remain defeats.
Run only after the current asset/scene writers have reached a stable checkpoint.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

from release_gate import (
    ROOT, import_changes, isolated_environment, make_snapshot, run_check, tree_manifest,
    WindowsJob, stop_process_tree, verify_output,
)


RESULT_PREFIX = "NIGHT_PLAYTEST_RESULT "
EVENT_PREFIX = "NIGHT_PLAYTEST_EVENT "
MAX_BATCH_SECONDS = 540.0


def parse_log(output: str) -> tuple[dict | None, list[dict], list[str]]:
    output = re.sub(r"\x1b\[[0-?]*[ -/]*[@-~]", "", output)
    result = None
    events = []
    diagnostics = []
    for line in output.splitlines():
        if line.startswith((RESULT_PREFIX, EVENT_PREFIX)):
            prefix = RESULT_PREFIX if line.startswith(RESULT_PREFIX) else EVENT_PREFIX
            try:
                value = json.loads(line[len(prefix):])
                if not isinstance(value, dict):
                    raise ValueError("Expected object")
                if prefix == RESULT_PREFIX:
                    if result is not None:
                        diagnostics.append("Multiple terminal playtest reports")
                    result = value
                else:
                    events.append(value)
            except (json.JSONDecodeError, ValueError) as exc:
                diagnostics.append(f"Malformed QA record: {exc}")
        elif re.match(r"\s*(SCRIPT ERROR:|ERROR:|WARNING:|Parse Error:)", line):
            diagnostics.append(line.strip())
    return result, events, diagnostics


def save_report(path: Path, report: dict) -> None:
    temporary = path.with_suffix(".json.tmp")
    temporary.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    temporary.replace(path)


def run_night(command: list[str], environment: dict, snapshot: Path,
              log_path: Path, timeout: float) -> None:
    """Stop on the first engine failure instead of accumulating a frame-by-frame error flood."""
    job = WindowsJob() if os.name == "nt" else None
    process = None
    deadline = time.monotonic() + timeout
    scanned = 0
    carry = b""
    try:
        with log_path.open("wb") as output:
            process = subprocess.Popen(
                command, cwd=snapshot, env=environment, stdout=output, stderr=subprocess.STDOUT,
                start_new_session=os.name != "nt",
                creationflags=0x00000004 if job is not None else 0)
            if job is not None:
                job.attach_and_resume(process)
            while process.poll() is None:
                if time.monotonic() >= deadline:
                    raise RuntimeError("QA wall timeout; process tree terminated")
                with log_path.open("rb") as stream:
                    stream.seek(scanned)
                    chunk = stream.read(65536)
                    scanned += len(chunk)
                text = carry + chunk
                if re.search(rb"(?:^|\n)\s*(?:SCRIPT ERROR:|ERROR:|WARNING:|Parse Error:)", text):
                    raise RuntimeError("QA stopped at first engine diagnostic; inspect log")
                carry = text[-256:]
                time.sleep(0.1)
        # This reads a bounded run's log once, only after the process has exited.
        verify_output(log_path.read_text(encoding="utf-8", errors="replace"),
                      process.returncode, structured=False)
    finally:
        if process is not None:
            stop_process_tree(process, job)
        elif job is not None:
            job.close()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seeds", type=int, nargs="+", default=[1117, 1118, 1119])
    parser.add_argument("--character", choices=("ah_ying", "hua_ling", "xing_chuan", "tong_hu"),
                        default="ah_ying")
    parser.add_argument("--map", dest="map_id", choices=("meadow", "crystal"), default="meadow")
    parser.add_argument("--unlock-fixture", action="store_true",
                        help="Explicit isolated-profile unlock fixture; not earned player progress")
    parser.add_argument("--radius", type=float, default=105.0,
                        help="AI movement circle radius, not a game-stat change (90–120 px)")
    parser.add_argument("--timeout", type=float, default=150.0,
                        help="Wall seconds per seed; maximum 150")
    args = parser.parse_args(argv)
    if (args.character != "ah_ying" or args.map_id != "meadow") and not args.unlock_fixture:
        parser.error("Non-default character/map requires explicit --unlock-fixture")
    if not 1 <= len(args.seeds) <= 3 or len(set(args.seeds)) != len(args.seeds):
        parser.error("Use one to three distinct seeds")
    if any(seed <= 0 or seed > 2147483647 for seed in args.seeds):
        parser.error("Seeds must be positive 32-bit integers")
    if not 90.0 <= args.radius <= 120.0:
        parser.error("Movement radius must be 90–120 pixels")
    if not 20.0 <= args.timeout <= 150.0:
        parser.error("Each run timeout must be 20–150 seconds")
    if sys.platform == "darwin":
        parser.error("This isolated-userdata runner currently supports Windows/Linux")
    executable = os.environ.get("GODOT_BIN") or shutil.which("godot")
    if not executable or not Path(executable).is_file():
        parser.error("Set GODOT_BIN to the Godot 4.7 executable")
    godot = Path(executable).resolve()
    if any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")):
        parser.error("Use a non-portable Godot; self-contained mode bypasses isolated user paths")
    started = time.monotonic()
    deadline = started + MAX_BATCH_SECONDS
    tag = time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}"
    reports = ROOT / "build/playtest_reports" / tag
    reports.mkdir(parents=True)
    report_path = reports / "playtest.json"
    report = {
        "ok": False, "visual_approval": "not_evaluated", "runs": [],
        "requested_seeds": args.seeds, "fresh_profile_per_seed": True,
        "requested_character": args.character, "requested_map": args.map_id,
        "profile_mode": "unlock_fixture" if args.unlock_fixture else "fresh",
        "profile_fixture_is_earned_progress": False,
        "automatic_revives": 0, "max_batch_wall_seconds": MAX_BATCH_SECONDS,
        "performance_caveat": "Headless fixed-60 simulation; timings do not certify rendered FPS.",
        "method": "Real application, real movement actions, offered upgrade choices and skill intents",
    }
    try:
        with tempfile.TemporaryDirectory(prefix="lantern_natural_qa_") as temporary:
            workspace = Path(temporary)
            snapshot = workspace / "source"
            original = make_snapshot(ROOT, snapshot)
            report["input_fingerprint"] = hashlib.sha256(
                json.dumps(original, sort_keys=True).encode("utf-8")).hexdigest()
            save_report(reports / "input_manifest.json", original)
            import_env = isolated_environment(workspace / "import_user", godot)
            import_budget = min(90.0, deadline - time.monotonic())
            if import_budget <= 0:
                raise RuntimeError("Batch deadline exceeded while preparing snapshot")
            run_check("clean_import", [str(godot), "--headless", "--path", str(snapshot), "--import"],
                      import_env, snapshot, reports, timeout=import_budget, structured=False)
            run_check("driver_check", [str(godot), "--headless", "--path", str(snapshot),
                                      "--script", str(snapshot / "tools/playtest_nights.gd"),
                                      "--check-only"],
                      import_env, snapshot, reports, timeout=30, structured=False)
            imported = tree_manifest(snapshot)
            report["import_changes"] = import_changes(original, imported)
            save_report(reports / "source_manifest.json", imported)
            save_report(report_path, report)
            for seed in args.seeds:
                available = min(args.timeout, deadline - time.monotonic())
                if available < 20.0:
                    report["runs"].append({"seed": seed, "technical_ok": False,
                                           "error": "Batch deadline left insufficient time"})
                    break
                environment = isolated_environment(workspace / f"seed_{seed}", godot)
                options = {"seed": seed, "radius": args.radius, "wall_limit": available - 10.0,
                           "character": args.character, "map": args.map_id,
                           "unlock_fixture": args.unlock_fixture,
                           "isolated_user_root": environment["APPDATA"]}
                command = [str(godot), "--headless", "--fixed-fps", "60", "--debug", "--verbose",
                           "--ignore-error-breaks", "--path", str(snapshot),
                           "--script", str(snapshot / "tools/playtest_nights.gd"),
                           "--", json.dumps(options)]
                name = f"seed_{seed}"
                error = None
                try:
                    run_night(command, environment, snapshot, reports / f"{name}.log", available)
                except Exception as exc:
                    error = f"{type(exc).__name__}: {exc}"
                log_path = reports / f"{name}.log"
                output = log_path.read_text(encoding="utf-8") if log_path.exists() else ""
                result, events, diagnostics = parse_log(output)
                if tree_manifest(snapshot) != imported:
                    error = "QA run modified the frozen source; results are not accepted"
                technical_ok = (error is None and not diagnostics and result is not None
                                and result.get("completed") is True
                                and result.get("settled") is True
                                and result.get("returned_to_menu") is True
                                and result.get("revives") == 0
                                and result.get("hero") == args.character
                                and result.get("map") == args.map_id
                                and result.get("depth") == 1
                                and result.get("unlock_fixture") is args.unlock_fixture)
                entry = {"seed": seed, "technical_ok": technical_ok, "result": result,
                         "error": error, "diagnostics": diagnostics, "log": str(log_path),
                         "event_count": len(events), "last_event": events[-1] if events else None}
                report["runs"].append(entry)
                save_report(report_path, report)
                print(json.dumps({"seed": seed, "technical_ok": technical_ok,
                                  "result": result.get("reason") if result else "no_terminal_report",
                                  "game_seconds": result.get("time") if result else None},
                                 ensure_ascii=False), flush=True)
            report["ok"] = (len(report["runs"]) == len(args.seeds)
                            and all(run["technical_ok"] for run in report["runs"]))
            report["natural_completions"] = sum(
                bool((run.get("result") or {}).get("completed")) for run in report["runs"])
            report["victories"] = sum(
                bool((run.get("result") or {}).get("victory")) for run in report["runs"])
    except Exception as exc:
        report["error"] = f"{type(exc).__name__}: {exc}"
    finally:
        report["wall_seconds"] = round(time.monotonic() - started, 3)
        save_report(report_path, report)
    print(json.dumps({"report": str(report_path), "ok": report["ok"],
                      "victories": report.get("victories", 0)}, ensure_ascii=False))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
