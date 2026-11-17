"""Validate, export and package the Windows playtest. Run from any directory."""
from pathlib import Path
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
REPORTS = ROOT / "build/reports"
OUTPUT = ROOT / "build/windows"
SKILL = ROOT / ".agents/skills/godot/scripts"
VERSION = "0.5.0"


def run(name, args, env, timeout=120, cwd=ROOT):
    result = subprocess.run(args, cwd=cwd, env=env, capture_output=True,
                            text=True, encoding="utf-8", errors="replace", timeout=timeout)
    output = result.stdout + "\n" + result.stderr
    (REPORTS / (name + ".log")).write_text(output, encoding="utf-8")
    if result.returncode or "SCRIPT ERROR:" in output or "ERROR:" in result.stderr:
        raise RuntimeError(f"{name} failed; inspect {REPORTS / (name + '.log')}")
    print(f"PASS {name}", flush=True)
    return result.stdout


def main():
    godot = os.environ.get("GODOT_BIN") or shutil.which("godot")
    if not godot:
        raise RuntimeError("Set GODOT_BIN to your Godot 4.7 executable first.")
    godot = str(Path(godot).resolve())
    env = dict(os.environ, GODOT_BIN=godot, PYTHONUTF8="1")
    REPORTS.mkdir(parents=True, exist_ok=True)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    py = sys.executable
    run("build_lint", [py, str(SKILL / "debug/lint_project.py"), str(ROOT)], env)
    run("build_import", [godot, "--headless", "--path", str(ROOT), "--import"], env)
    run("build_validate", [py, str(SKILL / "debug/validate_project.py"), str(ROOT),
                           "--warnings-as-errors"], env)
    # Never exercise save migrations or settlements against the developer's profile.
    with tempfile.TemporaryDirectory(prefix="lantern_tests_") as isolated:
        test_env = dict(env, APPDATA=isolated)
        run("build_tests", [py, str(SKILL / "test/run_tests.py"), str(ROOT)], test_env)
    exe = OUTPUT / "LanternKeeper.exe"
    run("build_export", [py, str(SKILL / "export/export_project.py"), str(ROOT),
                         "Windows Desktop (Steam)", str(exe)], env)
    with tempfile.TemporaryDirectory(prefix="lantern_launch_") as clean_cwd:
        run("build_standalone", [str(exe), "--headless", "--quit-after", "30",
                                 "--log-file", str(REPORTS / "standalone.log")],
            env, timeout=45, cwd=clean_cwd)
    shutil.copyfile(ROOT / "docs/v0_5_delivery.md", OUTPUT / "README.md")
    shutil.copyfile(ROOT / "docs/asset_licenses.md", OUTPUT / "ASSET_SOURCES.md")
    shutil.copyfile(ROOT / "docs/v0_5_asset_generation.md", OUTPUT / "ART_GENERATION.md")
    legal = OUTPUT / "licenses"
    legal.mkdir(exist_ok=True)
    shutil.copyfile(ROOT / "assets/fonts/noto_sans_sc/ofl.txt", legal / "noto_sans_sc_ofl.txt")
    for source in (ROOT / "docs/licenses").glob("*.txt"):
        shutil.copyfile(source, legal / source.name)
    manifest = {"version": VERSION, "platform": "Windows x86_64", "files": {}}
    for path in sorted(OUTPUT.rglob("*")):
        if path.is_file() and path.name != "manifest.json":
            manifest["files"][path.relative_to(OUTPUT).as_posix()] = {
                "bytes": path.stat().st_size,
                "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            }
    (OUTPUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    archive = ROOT / f"build/LanternKeeper-v{VERSION}-windows.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for path in sorted(OUTPUT.rglob("*")):
            if path.is_file():
                bundle.write(path, "LanternKeeper/" + path.relative_to(OUTPUT).as_posix())
    print(f"READY {exe}\nREADY {archive}")


if __name__ == "__main__":
    main()
