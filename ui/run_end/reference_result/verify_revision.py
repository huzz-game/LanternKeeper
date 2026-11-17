"""Freeze shared sources once and compare this UI revision against its prior commit."""
from pathlib import Path
import importlib.util
import json
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "build/result_landscape/transparency_revision"
POINTER = OUT / "source.json"
CHANGED = ["ui/run_end/reference_result/reference_result.tscn",
           "ui/run_end/reference_result/reference_result.gd"]
BASELINE = "a256cccb6be68b8afdee55b50391c7f80a7aef8c"
spec = importlib.util.spec_from_file_location("release_gate", ROOT / "tools/release_gate.py")
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

mode = sys.argv[1]
if mode == "freeze":
    snapshot = Path(tempfile.mkdtemp(prefix="lantern_result_revision_")) / "source"
    manifest = gate.make_snapshot(ROOT, snapshot)
    OUT.mkdir(parents=True, exist_ok=True)
    for name in CHANGED:
        target = OUT / "after_source" / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(snapshot / name, target)
    POINTER.write_text(json.dumps({"path": str(snapshot), "baseline_commit": BASELINE,
                                  "source_manifest": manifest}, indent=2), encoding="utf-8")
    print(json.dumps({"ok": True, "files": len(manifest), "source": str(snapshot)}))
    raise SystemExit(0)

snapshot = Path(json.loads(POINTER.read_text(encoding="utf-8"))["path"])
runner = snapshot / "ui/run_end/reference_result/verify.py"
if mode == "import":
    raise SystemExit(subprocess.run([sys.executable, "-X", "utf8", str(runner), "import"],
                                   cwd=snapshot, timeout=150).returncode)
if mode not in {"before", "after"}:
    raise ValueError("Expected freeze, import, before or after")
for name in CHANGED:
    if mode == "before":
        content = subprocess.check_output(["git", "show", BASELINE + ":" + name], cwd=ROOT)
        (snapshot / name).write_bytes(content)
    else:
        shutil.copy2(OUT / "after_source" / name, snapshot / name)
result = subprocess.run([sys.executable, "-X", "utf8", str(runner), "capture"],
                        cwd=snapshot, timeout=150)
if result.returncode:
    raise SystemExit(result.returncode)
target = OUT / mode
target.mkdir(exist_ok=True)
for path in (snapshot / "build/result_landscape").iterdir():
    if path.is_file() and (path.suffix == ".png" or path.name.startswith("capture")):
        shutil.copy2(path, target / path.name)
checks = json.loads((target / "capture_source_hashes.json").read_text(encoding="utf-8"))
if not checks["stable"]:
    raise RuntimeError("Frozen capture source unexpectedly changed")
gate.verify_output((target / "capture.log").read_text(encoding="utf-8"), result.returncode, False)
print(json.dumps({"ok": True, "variant": mode, "evidence": str(target)}))
