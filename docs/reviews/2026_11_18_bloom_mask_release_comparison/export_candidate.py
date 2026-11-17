"""Complete smoke and build a diagnostic candidate package in an assigned engine window."""
from pathlib import Path
import json
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
import release_gate as gate

GODOT = Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")


def main():
    if sys.argv[1:] != ["--execute"]:
        raise SystemExit("Offline by default: require an assigned window and --execute")
    validation = json.loads((OUT / "reports/validation.json").read_text())
    frozen = json.loads((OUT / "candidate_freeze.json").read_text())
    assert validation["ok"] and len(validation["comparisons"]) == 34
    project = OUT / "candidate"
    tested = json.loads((OUT / "reports/candidate/source_manifest.json").read_text())
    assert gate.tree_manifest(project) == tested, "Tested inputs changed"
    reports = OUT / "release_export"
    assert not reports.exists(), "Preserve prior attempt"
    reports.mkdir()
    work = Path(tempfile.mkdtemp(prefix="lantern_mask_release_"))
    env = gate.isolated_environment(work / "user", GODOT)
    skill = project / ".agents/skills/godot/scripts"
    result = {"ok": False, "source_commit": frozen["commit"],
              "baseline_commit": frozen["base_commit"], "workspace": str(work),
              "purpose": "Diagnostic candidate package; not an adopted delivery", "checks": []}

    def check(name, commands, **kwargs):
        cwd = kwargs.pop("cwd", project)
        item = gate.run_check(name, commands, env, cwd, reports, **kwargs)
        result["checks"].append(item)
        return item

    try:
        check("version", [str(GODOT), "--version"], timeout=20, structured=False)
        version = (reports / "version.log").read_text().strip()
        result["templates"] = gate.copy_windows_templates(GODOT, version, env)
        check("smoke", [sys.executable, "-X", "utf8", str(skill / "debug/smoke_scenes.py"),
            str(project), "--seconds", "2", "--jobs", "4", "--fuzz"], timeout=300)
        binary = work / "windows"
        binary.mkdir()
        check("export", [sys.executable, "-X", "utf8", str(skill / "export/export_project.py"),
            str(project), "Windows Desktop (Steam)", str(binary / "LanternKeeper.exe")],
            timeout=120, structured=False)
        shutil.copyfile(project / "docs/asset_licenses.md", binary / "ASSET_SOURCES.md")
        shutil.copytree(project / "docs/licenses", binary / "licenses")
        gate.copy_font_licenses(project, binary)
        (binary / "README.txt").write_text("Isolated mask-cache timing candidate; not final delivery.\n", encoding="utf-8")
        archive = reports / "mask_candidate_windows.zip"
        result["package_manifest"] = gate.archive_tree(binary, archive)
        result["package_zip"] = str(archive)
        result["package_zip_fingerprint"] = gate.fingerprint(archive)
        result["original_package"] = str(binary)
        result["exe_fingerprint"] = gate.fingerprint(binary / "LanternKeeper.exe")
        cwd = gate.standalone_workdir(work)
        check("standalone", [str(binary / "LanternKeeper.exe"), "--headless", "--quit-after", "90",
            "--log-file", str(reports / "standalone_engine.log")], cwd=cwd, timeout=60, structured=False)
        check("standalone_rendered", [str(binary / "LanternKeeper.exe"), "--audio-driver", "Dummy", "--verbose",
            "--log-file", str(reports / "standalone_rendered_engine.log")], cwd=cwd, timeout=60,
            structured=False, close_window_log=reports / "standalone_rendered_engine.log")
        for name in ["standalone_engine.log", "standalone_rendered_engine.log"]:
            gate.verify_output((reports / name).read_text(encoding="utf-8"), 0, False)
        assert gate.tree_manifest(project) == tested, "Export mutated tested source"
        result["ok"] = True
    except BaseException as error:
        result["failure"] = str(error)
        raise
    finally:
        (reports / "report.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
        print(json.dumps({key: value for key, value in result.items() if key != "package_manifest"}))


if __name__ == "__main__":
    main()
