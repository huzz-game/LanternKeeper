"""Freeze baseline and focus candidate outside the live tree, without starting Godot."""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
from release_gate import make_snapshot, tree_manifest

if (OUT / "workspace.json").exists():
    raise SystemExit("Existing frozen candidate is preserved; do not rebuild it implicitly")
prepared = json.loads((OUT / "manifest.json").read_text(encoding="utf-8"))
for row in prepared["files"]:
    assert hashlib.sha256((ROOT / row["path"]).read_bytes()).hexdigest() == row["production_sha256"]
work = Path(tempfile.mkdtemp(prefix="lantern_photo_focus_"))
baseline = work / "baseline"
candidate = work / "candidate"
original = make_snapshot(ROOT, baseline)
shutil.copytree(baseline, candidate)
for side in (baseline, candidate):
    test = "ui/run_end/reference_result/test_result_view.gd"
    (side / test).write_bytes((OUT / "candidate" / test).read_bytes())
    (side / "tools/photo_status_capture.gd").write_bytes((OUT / "capture.gd").read_bytes())
runtime = "ui/run_end/reference_result/reference_result.gd"
(candidate / runtime).write_bytes((OUT / "candidate" / runtime).read_bytes())
b, c = tree_manifest(baseline), tree_manifest(candidate)
assert b.keys() == c.keys()
assert [name for name in b if b[name] != c[name]] == [runtime]
(OUT / "original_source_manifest.json").write_text(json.dumps(original, indent=2), encoding="utf-8")
for name, value in [("baseline", b), ("candidate", c)]:
    (OUT / (name + "_source_manifest.json")).write_text(json.dumps(value, indent=2), encoding="utf-8")
workspace = {"baseline": str(baseline), "candidate": str(candidate),
    "status": "frozen_not_imported", "engine_started": False,
    "head_at_freeze": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT).decode().strip(),
    "source_kind": "live inputs copied and reverified; original manifest is authoritative",
    "files_per_side": len(b), "runtime_difference": runtime}
(OUT / "workspace.json").write_text(json.dumps(workspace, indent=2), encoding="utf-8")
print(json.dumps(workspace, indent=2))
