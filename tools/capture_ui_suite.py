"""Capture twelve integrated UI states at two sizes from a verified frozen source copy."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

from PIL import Image

from release_gate import make_snapshot, isolated_environment, tree_manifest, import_changes

ROOT = Path(__file__).resolve().parents[1]
EXPECTED_PAGES = {"menu", "shop", "book", "prepare", "pause", "settings", "input_settings",
                  "upgrade", "result", "result_victory", "result_revive", "result_save_failed"}
REFERENCES = {
    "menu": "docs/gdd/images/ui_01_main_menu.jpg",
    "prepare": "docs/gdd/images/ui_02_hero_select.jpg",
    "upgrade": "docs/gdd/images/ui_04_levelup_cards.jpg",
    "settings": "docs/production/reference/settings_close_only_revision.png",
    "result_victory": "docs/production/reference/result_victory_landscape_proposal.png",
    "result_revive": "docs/production/reference/result_revive_landscape_proposal.png",
    "result_save_failed": "docs/production/reference/result_save_failed_landscape_proposal.png",
}


def run(command: list[str], env: dict, log: Path, timeout: int) -> str:
    result = subprocess.run(command, env=env, capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=timeout)
    output = result.stdout + result.stderr
    log.write_text(output, encoding="utf-8")
    bad = [line for line in output.splitlines()
           if any(word in line for word in ("SCRIPT ERROR:", "ERROR:", "WARNING:"))]
    if result.returncode or bad:
        raise RuntimeError(f"Engine diagnostics invalidate batch: {log}: {bad[:8]}")
    return output


def main() -> int:
    godot = Path(os.environ.get("GODOT_BIN", ""))
    if not godot.is_file():
        raise RuntimeError("Set GODOT_BIN")
    if any((godot.parent / flag).exists() for flag in ("_sc_", "._sc_")):
        raise RuntimeError("Portable mode ignores isolated APPDATA")
    folder = ROOT / "build/reports/ui_suite" / (time.strftime("%Y%m%d_%H%M%S") + f"_{os.getpid()}")
    folder.mkdir(parents=True)
    snapshot = Path(tempfile.mkdtemp(prefix="lantern_ui_frozen_"))
    userdata_workspace = Path(tempfile.mkdtemp(prefix="lantern_ui_userdata_"))
    report = {"ok": False, "snapshot": str(snapshot), "source_manifest": "source_manifest.json",
              "userdata_workspace": str(userdata_workspace),
              "commands": [], "sizes": [], "visual_acceptance_passed": False}
    try:
        manifest = make_snapshot(ROOT, snapshot)
        (folder / "source_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
        report["source_manifest_sha256"] = hashlib.sha256(
            (folder / "source_manifest.json").read_bytes()).hexdigest()
        env = isolated_environment(userdata_workspace / "import", godot)
        command = [str(godot), "--headless", "--path", str(snapshot), "--import"]
        report["commands"].append(command)
        run(command, env, folder / "import.log", 120)
        import_changes(manifest, tree_manifest(snapshot))
        frozen = tree_manifest(snapshot)
        for size in ("1280x720", "1920x1080"):
            output = folder / size
            output.mkdir()
            env = isolated_environment(userdata_workspace / size, godot)
            env["LANTERN_UI_CAPTURE_OUT"] = str(output)
            command = [str(godot), "--path", str(snapshot), "--resolution", size,
                       "--fixed-fps", "60", "--debug", "--ignore-error-breaks", "--verbose",
                       "--script", "res://tools/capture_ui_suite.gd"]
            for variable, flag in (("LANTERN_RENDERING_DRIVER", "--rendering-driver"),
                                   ("LANTERN_AUDIO_DRIVER", "--audio-driver")):
                if os.environ.get(variable):
                    command.extend([flag, os.environ[variable]])
            report["commands"].append(command)
            run(command, env, output / "engine.log", 90)
            data = json.loads((output / "manifest.json").read_text(encoding="utf-8"))
            if not Path(data["user_data_dir"]).resolve().is_relative_to(Path(env["APPDATA"]).resolve()):
                raise RuntimeError("Capture escaped isolated user data")
            if (len(data["captures"]) != len(EXPECTED_PAGES)
                    or {item["page"] for item in data["captures"]} != EXPECTED_PAGES):
                raise RuntimeError("Missing or duplicate UI state captures")
            for capture in data["captures"]:
                image = output / capture["file"]
                capture["sha256"] = hashlib.sha256(image.read_bytes()).hexdigest()
                with Image.open(image) as pixels:
                    capture["pixel_summary"] = {
                        "dimensions": list(pixels.size),
                        "alpha_extrema": list(pixels.convert("RGBA").getchannel("A").getextrema()),
                    }
                width, height = capture["logical_size"]
                capture["layout_findings"] = []
                for control in capture["controls"]:
                    x, y, w, h = control["rect"]
                    # Full art rectangles may deliberately extend beyond the screen.
                    # Report text-bearing content, leaving intentional overlaps to review.
                    if control.get("text") and (x < -1 or y < -1 or x + w > width + 1 or y + h > height + 1):
                        capture["layout_findings"].append({"kind": "text_control_offscreen", **control})
                    if (not control.get("scroll_active", False)
                            and control.get("line_count", 0) > control.get("visible_line_count", 0)):
                        capture["layout_findings"].append({"kind": "label_lines_clipped", **control})
                if not capture["focus_stable"] or not capture["focus"]:
                    raise RuntimeError(f"Missing/unstable focus: {size}/{capture['page']}")
                reference = REFERENCES.get(capture["page"])
                if reference:
                    comparison = [sys.executable, str(snapshot / "tools/visual_compare.py"),
                                  str(snapshot / reference), str(image), "--letterbox-reference",
                                  "--out", str(output / (capture["page"] + "_comparison"))]
                    result = subprocess.run(comparison, capture_output=True, text=True,
                                            encoding="utf-8", timeout=60)
                    capture["comparison_command"] = comparison
                    capture["comparison_exit_code"] = result.returncode
                    if result.returncode not in (0, 1):
                        raise RuntimeError(f"Comparison invalid: {result.stderr}")
                else:
                    capture["reference_status"] = "No approved exact page reference; not invented"
            report["sizes"].append(data)
        if tree_manifest(snapshot) != frozen:
            raise RuntimeError("Frozen source mutated during rendered capture")
        report["layout_checks_passed"] = all(
            not capture["layout_findings"] for size in report["sizes"] for capture in size["captures"])
        report["ok"] = report["layout_checks_passed"]
        if not report["ok"]:
            report["failure"] = "Visible text layout checks failed; inspect per-state findings"
    except (RuntimeError, subprocess.TimeoutExpired) as error:
        report["failure"] = str(error)
    (folder / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"ok": report["ok"], "report": str(folder / "report.json")}, ensure_ascii=False))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
