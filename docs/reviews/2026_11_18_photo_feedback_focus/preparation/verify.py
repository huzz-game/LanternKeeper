"""Focused tests and real UI captures; runs only in an explicitly assigned window."""
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
from release_gate import run_check, isolated_environment, tree_manifest, import_changes

GODOT = Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")


def main():
    if sys.argv[1:] != ["--execute"]:
        raise SystemExit("Require coordinator engine window and --execute")
    workspace = json.loads((OUT / "workspace.json").read_text(encoding="utf-8"))
    reports = OUT / "reports"
    if reports.exists():
        raise SystemExit("Preserve existing reports; do not rerun implicitly")
    reports.mkdir()
    result = {"status": "running", "checks": [], "comparisons": [], "production_changed": False}
    try:
        for side in ["baseline", "candidate"]:
            project = Path(workspace[side])
            before = json.loads((OUT / (side + "_source_manifest.json")).read_text(encoding="utf-8"))
            assert tree_manifest(project) == before, side + " frozen source changed"
            report = reports / side
            env = isolated_environment(OUT / "userdata" / side, GODOT)
            skill = project / ".agents/skills/godot/scripts"
            result["checks"].append(run_check(side + "_import", [str(GODOT), "--headless",
                "--path", str(project), "--import"], env, project, report, 120, structured=False))
            if side == "candidate":
                result["checks"].append(run_check("lint", [sys.executable, "-X", "utf8",
                    str(skill / "debug/lint_project.py"), str(project)], env, project, report, 30))
                result["checks"].append(run_check("result_tests", [sys.executable, "-X", "utf8",
                    str(skill / "test/run_tests.py"), str(project), "--tests-dir",
                    "ui/run_end/reference_result", "--strict", "--timeout", "90"],
                    env, project, report, 100))
                result["checks"].append(run_check("validate", [sys.executable, "-X", "utf8",
                    str(skill / "debug/validate_project.py"), str(project), "--warnings-as-errors"],
                    env, project, report, 120))
                result["checks"].append(run_check("result_scene", [sys.executable, "-X", "utf8",
                    str(skill / "debug/run_project.py"), str(project),
                    "res://ui/run_end/reference_result/reference_result.tscn", "--quit-after", "120",
                    "--timeout", "45"], env, project, report, 55))
            for width, height in [(1280, 720), (1672, 941)]:
                capture = report / str(width)
                capture.mkdir(parents=True)
                capture_env = dict(env, PHOTO_FOCUS_CAPTURE_OUT=str(capture))
                result["checks"].append(run_check("capture_" + str(width), [str(GODOT),
                    "--path", str(project), "--resolution", f"{width}x{height}",
                    "--fixed-fps", "60", "--rendering-method", "gl_compatibility",
                    "--rendering-driver", "opengl3_angle", "--audio-driver", "Dummy",
                    "--script", "res://tools/photo_status_capture.gd"],
                    capture_env, project, report, 60, structured=False))
            result[side + "_import_changes"] = import_changes(before, tree_manifest(project))
        import numpy as np
        from PIL import Image
        for width in [1280, 1672]:
            base = reports / "baseline" / str(width)
            cand = reports / "candidate" / str(width)
            b = json.loads((base / "captures.json").read_text(encoding="utf-8"))["frames"]
            c = json.loads((cand / "captures.json").read_text(encoding="utf-8"))["frames"]
            assert len(b) == len(c) == 3
            for index, (left, right) in enumerate(zip(b, c)):
                assert left["file"] == right["file"]
                for field in ["photo_rect", "feedback_rect", "feedback_visible", "image_size"]:
                    assert left[field] == right[field], (width, index, field)
                first = np.asarray(Image.open(base / left["file"]).convert("RGBA"))
                second = np.asarray(Image.open(cand / right["file"]).convert("RGBA"))
                assert first.shape == second.shape
                changed = int(np.any(first != second, axis=2).sum())
                if index != 1:
                    assert left == right and changed == 0, (width, index, "unrelated state changed")
                else:
                    assert left["focus"].endswith("PhotoStatus")
                    assert right["focus"].endswith("SavedRetry")
                    assert left["feedback_text"] == right["feedback_text"] == ""
                    assert right["feedback_tooltip"] == "" and right["feedback_focus_mode"] == 0
                    assert left["feedback_focus_mode"] == 2 and changed > 0
                result["comparisons"].append({"width": width, "frame": left["file"],
                    "changed_pixels": changed, "expected_focus_change": index == 1})
        result["status"] = "passed_pending_manual_image_review"
    except Exception as error:
        result["status"] = "failed_stop"
        result["error"] = repr(error)
        raise
    finally:
        (reports / "validation.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps({"status": result["status"], "comparisons": result["comparisons"]}, indent=2))


if __name__ == "__main__":
    main()
