"""Run only when the root coordinator assigns this candidate the engine window."""
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
from release_gate import run_check, isolated_environment, tree_manifest

GODOT = Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")


def main():
    if sys.argv[1:] != ["--execute"]:
        raise SystemExit("Offline by default; require an assigned window and --execute")
    workspace = json.loads((OUT / "workspace.json").read_text())
    reports = OUT / "reports"
    reports.mkdir(exist_ok=True)
    if (reports / "validation.json").exists():
        raise SystemExit("Preserve earlier run; use a new report directory after any failure")
    result = {"ok": False, "source_commit": workspace["source_commit"],
              "production_changed": False, "checks": [], "comparisons": []}
    test_name = "tests/test_bloom_mask_sync.gd"
    candidate = Path(workspace["candidate"])
    baseline = Path(workspace["baseline"])
    (baseline / test_name).write_bytes((candidate / test_name).read_bytes())
    try:
        for variant in ["candidate", "baseline"]:
            project = Path(workspace[variant])
            (project / "tools/bloom_mask_capture.gd").write_bytes((OUT / "capture.gd").read_bytes())
            if variant == "baseline":
                name = test_name + ".uid"
                (project / name).write_bytes((candidate / name).read_bytes())
                # tools/ is deliberately .gdignore; a CLI-only helper need not get a UID.
                name = "tools/bloom_mask_capture.gd.uid"
                if (candidate / name).exists():
                    (project / name).write_bytes((candidate / name).read_bytes())
            report = reports / variant
            report.mkdir(exist_ok=True)
            env = isolated_environment(OUT / "userdata" / variant, GODOT)
            skill = project / ".agents/skills/godot/scripts"
            run_check("lint", [sys.executable, "-X", "utf8", str(skill / "debug/lint_project.py"), str(project)], env, project, report, timeout=30)
            run_check("import", [str(GODOT), "--headless", "--path", str(project), "--import"], env, project, report, timeout=120, structured=False)
            if variant == "candidate":
                run_check("validate", [sys.executable, "-X", "utf8", str(skill / "debug/validate_project.py"), str(project), "--warnings-as-errors"], env, project, report, timeout=120)
            run_check("tests", [sys.executable, "-X", "utf8", str(skill / "test/run_tests.py"), str(project)], env, project, report, timeout=120)
            if variant == "candidate":
                run_check("main", [sys.executable, "-X", "utf8", str(skill / "debug/run_project.py"), str(project), "--quit-after", "300", "--timeout", "90"], env, project, report, timeout=100)
            for width, height in [(1280, 720), (1920, 1080)]:
                captures = report / f"{width}x{height}"
                capture_env = dict(env, BLOOM_MASK_CAPTURE_OUT=str(captures))
                run_check(f"capture_{width}", [str(GODOT), "--path", str(project), "--resolution", f"{width}x{height}", "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle", "--audio-driver", "Dummy", "--script", "res://tools/bloom_mask_capture.gd"], capture_env, project, report, timeout=60, structured=False)
            (report / "source_manifest.json").write_text(json.dumps(tree_manifest(project), indent=2) + "\n", encoding="utf-8")
            result["checks"].append({"variant": variant, "ok": True})
        import numpy as np
        from PIL import Image
        for size in ["1280x720", "1920x1080"]:
            before = reports / "baseline" / size
            after = reports / "candidate" / size
            first = json.loads((before / "captures.json").read_text())
            second = json.loads((after / "captures.json").read_text())
            if first != second:
                raise AssertionError(f"Public field state differs at {size}")
            if len(first) != 17:
                raise AssertionError("Expected all 17 states")
            for item in first:
                label = item["label"]
                if (before / (label + ".rf")).read_bytes() != (after / (label + ".rf")).read_bytes():
                    raise AssertionError(f"RF bytes differ: {size}/{label}")
                a = np.asarray(Image.open(before / (label + ".png")).convert("RGBA"))
                b = np.asarray(Image.open(after / (label + ".png")).convert("RGBA"))
                if a.shape != b.shape:
                    raise AssertionError("Capture sizes differ")
                changed = int(np.count_nonzero(np.any(a != b, axis=2)))
                result["comparisons"].append({"size": size, "state": label,
                    "public_state_equal": True, "rf_bytes_equal": True, "changed_rgba_pixels": changed})
                if changed:
                    raise AssertionError(f"Rendered pixels differ: {size}/{label}: {changed}")
        result["ok"] = True
    except BaseException as error:
        result["failure"] = str(error)
        raise
    finally:
        (reports / "validation.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
        print(json.dumps(result))


if __name__ == "__main__":
    main()
