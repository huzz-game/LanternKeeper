from pathlib import Path
import json
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools"))
import release_gate as gate

engine = Path("D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")
workspace = Path(tempfile.mkdtemp(prefix="lantern_full_export_ab_"))
reports = Path(__file__).parent / workspace.name
reports.mkdir()
(Path(__file__).parent / "full_ab_location.txt").write_text(str(workspace))
baseline = workspace / "baseline"
manifest = gate.make_snapshot(ROOT, baseline)
(reports / "baseline_manifest.json").write_text(json.dumps(manifest, indent=2))
for name in ("preload", "factory"):
    candidate = workspace / name
    shutil.copytree(baseline, candidate)
    if name == "preload":
        path = candidate / "autoloads/game_state.gd"
        source = path.read_text(encoding="utf-8")
        source = source.replace("const DEFAULT_UPGRADES:",
            'const RNG_SCRIPT: Script = preload("res://core/utils/seeded_rng.gd")\n\n'
            "const DEFAULT_UPGRADES:", 1)
    else:
        path = candidate / "core/utils/seeded_rng.gd"
        source = path.read_text(encoding="utf-8").replace("var child := SeededRng.new()",
            "var factory: GDScript = get_script() as GDScript\n"
            "\tvar child: SeededRng = factory.new() as SeededRng")
    path.write_text(source, encoding="utf-8")
summary = {}
for name in ("baseline", "preload", "factory"):
    source = workspace / name
    env = gate.isolated_environment(workspace / (name + "_user"), engine)
    gate.copy_windows_templates(engine, "4.7.2.stable.official.ed1daf0bf", env)
    out = workspace / (name + "_binary")
    out.mkdir()
    executable = out / "LanternKeeper.exe"
    steps = [
        ("import", [str(engine), "--headless", "--path", str(source), "--import"], 150),
        ("export", [str(engine), "--headless", "--path", str(source), "--export-release",
                    "Windows Desktop (Steam)", str(executable)], 150),
        ("binary", [str(executable), "--headless", "--quit-after", "90", "--verbose"], 60),
    ]
    summary[name] = {}
    for label, command, timeout in steps:
        try:
            gate.run_check(label, command, env, out, reports / name, timeout, False)
            summary[name][label] = "pass"
        except Exception as error:
            summary[name][label] = str(error)
            print(name, label, str(error), flush=True)
            if label != "binary":
                break
    (reports / "summary.json").write_text(json.dumps(summary, indent=2))
print(reports)
