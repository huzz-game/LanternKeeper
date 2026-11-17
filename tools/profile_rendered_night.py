"""Profile frozen, actually rendered nights after world integration is stable.

No headless or fixed-FPS measurements. Editor-executable runtime measurements are
explicitly distinguished from release-export performance and natural completion QA.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import struct
import sys
import tempfile
import time

from playtest_nights import run_night, save_report
from release_gate import (
    ROOT, import_changes, isolated_environment, make_snapshot, run_check, tree_manifest,
)

CASES = ("normal_new_game", "stress_180_fixture")


def validate_result(result: dict, case: str, user_root: Path, report_path: Path) -> None:
    """Reject invalid measurement conditions instead of laundering them into FPS."""
    if result.get("ok") is not True or result.get("case") != case:
        raise RuntimeError(f"Probe failed or returned wrong case: {result.get('failures')}")
    if result.get("renderer") != "gl_compatibility" or result.get("display_server") == "headless":
        raise RuntimeError("This was not a rendered Compatibility run")
    if result.get("resolution") != [1280, 720] or result.get("max_fps") != 0:
        raise RuntimeError("Unexpected resolution or frame cap")
    if result.get("vsync") != 0:
        raise RuntimeError("VSync must be disabled to measure headroom")
    if not Path(result["user_data_dir"]).resolve().is_relative_to(user_root.resolve()):
        raise RuntimeError("Save isolation was not honored")
    if result.get("sample_frames", 0) < 120:
        raise RuntimeError("Too few observed rendered frames")
    raw = result.get("raw", {})
    for field in ("frame_ms", "draw_calls", "objects", "render_cpu_ms", "render_gpu_ms", "probe_ms"):
        if len(raw.get(field, [])) != result["sample_frames"]:
            raise RuntimeError(f"Missing per-frame samples: {field}")
        if any(not isinstance(value, (int, float)) or not math.isfinite(value) or value < 0
               for value in raw[field]):
            raise RuntimeError(f"Invalid measured values: {field}")
    if max(raw["draw_calls"], default=0) <= 0:
        raise RuntimeError("No draw calls were observed")
    if result.get("sample_actual_seconds", 0) < result.get("sample_requested_seconds", 1):
        raise RuntimeError("Sampling window ended early")
    populations = result.get("population_samples_4hz", [])
    if not populations:
        raise RuntimeError("No visible-enemy observations")
    if case == "stress_180_fixture":
        if result.get("artificial_fixture") is not True or not result.get("fixture_changes"):
            raise RuntimeError("Stress run must disclose its constructed state")
        if any(row.get("active_enemies") != 180 for row in populations):
            raise RuntimeError("Pressure population was not maintained at 180")
    elif result.get("artificial_fixture") is not False or result.get("fixture_changes"):
        raise RuntimeError("Normal new game was altered into a fixture")
    screenshot = Path(result.get("screenshot", "")).resolve()
    if screenshot.parent != report_path.parent.resolve() or not screenshot.is_file():
        raise RuntimeError("Missing real-render screenshot evidence")
    with screenshot.open("rb") as stream:
        header = stream.read(24)
    if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
        raise RuntimeError("Screenshot is not PNG")
    if struct.unpack(">II", header[16:24]) != (1280, 720):
        raise RuntimeError("Rendered screenshot does not match the required resolution")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cases", nargs="+", choices=CASES, default=list(CASES))
    parser.add_argument("--seed", type=int, default=1117)
    parser.add_argument("--warmup", type=float, default=10.0, help="Real warmup seconds per process")
    parser.add_argument("--seconds", type=float, default=20.0, help="Real sampling seconds per process")
    parser.add_argument("--repeats", type=int, default=3, help="Independent fresh processes (1–3)")
    parser.add_argument("--rendering-driver", choices=("opengl3", "opengl3_angle"),
                        help="Explicit Compatibility backend; omitted uses the engine default")
    parser.add_argument("--audio-driver", choices=("WASAPI", "Dummy"),
                        help="Dummy excludes real device audio costs; reported explicitly")
    args = parser.parse_args(argv)
    if not 1 <= args.repeats <= 3 or len(set(args.cases)) != len(args.cases):
        parser.error("Use 1–3 repetitions and distinct cases")
    if not 5.0 <= args.warmup <= 30.0 or not 10.0 <= args.seconds <= 60.0:
        parser.error("Warmup must be 5–30s; measurement must be 10–60s")
    if not 1 <= args.seed <= 2147483647:
        parser.error("Seed must be a positive 32-bit integer")
    if sys.platform == "darwin":
        parser.error("The shared isolated-environment helper currently supports Windows/Linux")
    binary = os.environ.get("GODOT_BIN") or shutil.which("godot")
    if not binary or not Path(binary).is_file():
        parser.error("Set GODOT_BIN to the Godot 4.7 executable")
    godot = Path(binary).resolve()
    if any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")):
        parser.error("Portable Godot bypasses isolated user data and is not supported")
    started = time.monotonic()
    tag = time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}"
    reports = ROOT / "build/rendered_profile" / tag
    reports.mkdir(parents=True)
    summary_path = reports / "summary.json"
    summary = {
        "ok": False, "status": "preparing_frozen_snapshot", "runs": [],
        "seed": args.seed, "cases": args.cases, "repetitions": args.repeats,
        "warmup_seconds": args.warmup, "sample_seconds": args.seconds,
        "budget_60fps_ms": 1000.0 / 60.0,
        "measurement": "Main-thread wall frame interval; not isolated CPU busy time",
        "build_context": "Editor executable standalone runtime, not an exported release",
        "requested_rendering_driver": args.rendering_driver or "engine_default",
        "requested_audio_driver": args.audio_driver or "engine_default",
        "audio_caveat": "Dummy excludes real device audio mixing/output costs"
                        if args.audio_driver == "Dummy" else "Real audio output requested",
        "visual_approval": "not_evaluated", "natural_completion_qa": "not_evaluated",
        "source_version": "frozen at invocation after external integration-stable notice",
    }
    save_report(summary_path, summary)
    # Keep persistent reports, clean only our verified temporary snapshot via stdlib.
    try:
        with tempfile.TemporaryDirectory(prefix="lantern_rendered_profile_") as temporary:
            workspace = Path(temporary)
            snapshot = workspace / "source"
            original = make_snapshot(ROOT, snapshot)
            save_report(reports / "input_manifest.json", original)
            summary["source_sha256"] = hashlib.sha256(
                json.dumps(original, sort_keys=True).encode("utf-8")).hexdigest()
            env = isolated_environment(workspace / "import", godot)
            # Headless is used ONLY for import, never for samples or FPS evidence.
            run_check("import", [str(godot), "--headless", "--path", str(snapshot), "--import"],
                      env, snapshot, reports, timeout=120, structured=False)
            imported = tree_manifest(snapshot)
            summary["import_metadata_changes"] = import_changes(original, imported)
            save_report(reports / "frozen_manifest.json", imported)
            summary["status"] = "sampling"
            save_report(summary_path, summary)
            for repeat in range(1, args.repeats + 1):
                for case in args.cases:
                    label = f"{case}_{repeat}"
                    result_path = reports / f"{label}.json"
                    user_workspace = workspace / label
                    env = isolated_environment(user_workspace, godot)
                    options = {"case": case, "seed": args.seed,
                               "warmup_seconds": args.warmup, "sample_seconds": args.seconds,
                               "report_path": str(result_path),
                               "screenshot_path": str(reports / f"{label}.png")}
                    command = [str(godot), "--path", str(snapshot), "--resolution", "1280x720",
                               "--rendering-method", "gl_compatibility", "--disable-vsync",
                               "--max-fps", "0", "--script", "res://tools/profile_rendered_night.gd",
                               "--", json.dumps(options)]
                    if args.rendering_driver:
                        command[1:1] = ["--rendering-driver", args.rendering_driver]
                    if args.audio_driver:
                        command[1:1] = ["--audio-driver", args.audio_driver]
                    entry = {"case": case, "repeat": repeat, "ok": False, "command": command,
                             "log": str(reports / f"{label}.log")}
                    summary["runs"].append(entry)
                    save_report(summary_path, summary)
                    # Shared runner attaches a kill-on-close Windows Job before resume;
                    # on Unix it starts a process group. Timeout/errors kill the whole tree.
                    run_night(command, env, snapshot, Path(entry["log"]),
                              timeout=args.warmup + args.seconds + 35.0)
                    result = json.loads(result_path.read_text(encoding="utf-8"))
                    validate_result(result, case, user_workspace / "userdata", result_path)
                    if tree_manifest(snapshot) != imported:
                        raise RuntimeError("The benchmark changed the frozen source")
                    entry.update(ok=True, report=str(result_path),
                                 frame_ms=result["main_thread_frame_interval_ms"],
                                 draw_calls=result["draw_calls"], object_count=result["object_count"],
                                 gpu=result["gpu"], renderer=result["renderer"], driver=result["driver"],
                                 audio_driver=result["audio_driver"])
                    entry["p95_within_60fps_budget"] = entry["frame_ms"]["p95"] <= 1000.0 / 60.0
                    save_report(summary_path, summary)
                    print(json.dumps({"case": case, "repeat": repeat,
                                      "frame_ms": entry["frame_ms"], "report": str(result_path)},
                                     ensure_ascii=False), flush=True)
            summary["ok"] = all(run["ok"] for run in summary["runs"])
            summary["status"] = "completed"
    except Exception as error:
        summary["status"] = "failed"
        summary["error"] = f"{type(error).__name__}: {error}"
    finally:
        summary["wall_seconds"] = round(time.monotonic() - started, 3)
        save_report(summary_path, summary)
    print(json.dumps({"ok": summary["ok"], "report": str(summary_path)}, ensure_ascii=False))
    return 0 if summary["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
