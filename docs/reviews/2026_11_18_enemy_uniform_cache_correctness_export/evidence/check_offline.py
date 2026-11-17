"""Small offline checks only. Never invokes an engine or copies the project."""
from pathlib import Path
import ast
import hashlib
import importlib.util
import json
import sys

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]
source_files = sorted((ROOT / "verification").rglob("*.gd"))
source_files.append(ROOT / "candidate/entities/enemies/shadows/shadow_enemy.gd")
scratch = ROOT / "static_lint_input"
scratch.mkdir(exist_ok=True)
(scratch / "project.godot").write_text("config_version=5\n", encoding="utf-8")
width_errors = []
for source in source_files:
    relative = source.relative_to(ROOT)
    target = scratch / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(source.read_bytes())
    for number, line in enumerate(source.read_text(encoding="utf-8").splitlines(), 1):
        if len(line) > 100:
            width_errors.append(f"{relative}:{number}")

tool = REPO / ".agents/skills/godot/scripts/debug/lint_project.py"
spec = importlib.util.spec_from_file_location("offline_project_linter", tool)
module = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = module
spec.loader.exec_module(module)
report = module.lint_project(scratch, only=["godot3_api", "inference"])
(ROOT / "limited_static_lint.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
for path in [ROOT / "compare_captures.py", ROOT / "prepare_candidate.py", Path(__file__)]:
    ast.parse(path.read_text(encoding="utf-8"))
files = sorted((ROOT / "verification").rglob("*.gd")) + [ROOT / "compare_captures.py"]
manifest = {"status": "prepared_not_engine_validated", "sha256": {
    str(path.relative_to(ROOT)).replace("\\", "/"): hashlib.sha256(path.read_bytes()).hexdigest()
    for path in files}, "timing_order": ["B", "C", "C", "B", "B", "C"],
    "engine_executed": False, "width_errors": width_errors,
    "limited_static_lint_counts": report["counts"],
    "limited_static_lint_categories": ["godot3_api", "inference"]}
(ROOT / "verification_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
print(json.dumps(manifest, indent=2))
raise SystemExit(0 if report["ok"] and not width_errors else 1)
