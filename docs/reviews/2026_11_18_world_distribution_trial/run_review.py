"""Run one baseline/candidate visual comparison; no production mutations."""
from pathlib import Path
import argparse
import hashlib
import json
import sys
import time

BASE = Path(__file__).resolve().parent
ROOT = BASE.parents[1]
SOURCE = BASE / "source"
sys.path.insert(0, str(ROOT / "tools"))
from release_gate import isolated_environment, run_check
from capture_world_view import validate_captures

GODOT = Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
SHADER = "assets/shaders/living_meadow.gdshader"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("variant", choices=["baseline", "candidate"])
    parser.add_argument("--size", default="1672x941", choices=["1672x941", "1280x720"])
    parser.add_argument("--import-first", action="store_true")
    args = parser.parse_args()
    output = BASE / "reports" / (args.variant + "_" + args.size)
    output.mkdir(parents=True, exist_ok=False)
    state = {"ok": False, "variant": args.variant, "resolution": args.size}
    try:
        frozen = json.loads((BASE / "preparation.json").read_text())
        for rel, meta in frozen["runtime_files"].items():
            if rel != SHADER:
                data = (SOURCE / rel).read_bytes()
                assert hashlib.sha256(data).hexdigest() == meta["sha256"], rel
        data = (BASE / (args.variant + ".gdshader")).read_bytes()
        expected = frozen["change"]["before" if args.variant == "baseline" else "after"]
        assert hashlib.sha256(data).hexdigest() == expected
        (SOURCE / SHADER).write_bytes(data)
        workspace = ROOT.parent / ("lk_wdu_" + args.variant[0] + args.size[:4])
        env = isolated_environment(workspace, GODOT)
        # Keep every cache path below the Windows legacy path boundary.
        estimated_longest = Path(env["APPDATA"]) / "Godot/app_userdata/Lantern Keeper/shader_cache" / ("x" * 32) / ("x" * 64) / ("x" * 48)
        assert len(str(estimated_longest)) < 250, str(estimated_longest)
        state["workspace"] = str(workspace)
        state["shader_sha256"] = expected
        if args.import_first:
            state["import"] = run_check("import", [str(GODOT), "--headless", "--path", str(SOURCE), "--import"],
                                        env, SOURCE, output, timeout=180, structured=False)
        env["LANTERN_WORLD_CAPTURE_OUT"] = str(output)
        command = [str(GODOT), "--path", str(SOURCE), "--resolution", args.size,
                   "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle",
                   "--audio-driver", "Dummy", "--fixed-fps", "60", "--verbose",
                   "--script", "res://tools/capture_world_view.gd"]
        started = time.time_ns()
        state["capture"] = run_check("capture", command, env, SOURCE, output, timeout=90, structured=False)
        state["manifest"] = validate_captures(output, workspace, started, tuple(map(int, args.size.split("x"))))
        state["ok"] = True
    except Exception as error:
        state["error"] = repr(error)
        raise
    finally:
        (output / "review.json").write_text(json.dumps(state, indent=2), encoding="utf-8")
        print(json.dumps({k: state[k] for k in ["ok", "variant", "resolution"]}))


if __name__ == "__main__":
    main()
