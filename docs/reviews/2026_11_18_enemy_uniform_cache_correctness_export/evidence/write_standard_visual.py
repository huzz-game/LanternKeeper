"""Repository visual_compare reports after exact full-state/RGBA gates pass."""
from pathlib import Path
import importlib.util
import json

ROOT = Path(__file__).resolve().parent
TOOL = ROOT / "baseline_project/tools/visual_compare.py"
spec = importlib.util.spec_from_file_location("frozen_visual_compare", TOOL)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
records = []
for width, height in [(1280, 720), (1920, 1080)]:
    gate = json.loads((ROOT / f"comparisons/ab_{width}/comparison.json").read_text(encoding="utf-8"))
    assert gate["passed"]
    left = ROOT / f"runs/b1_{width}_final/captures"
    right = ROOT / f"runs/c_{width}_final/captures"
    index = json.loads((left / "index.json").read_text(encoding="utf-8"))
    a, b = width // 3, 2 * width // 3
    config = {"regions": [{"name": "left", "rect": [0, 0, a, height]},
        {"name": "center", "rect": [a, 0, b-a, height]},
        {"name": "right", "rect": [b, 0, width-b, height]}]}
    for frame in index["frames"]:
        output = ROOT / f"standard_visual/{width}x{height}" / frame["label"]
        report, ref, actual, valid = module.compare(left/frame["file"], right/frame["file"],
                                                   config, False, False)
        report["evidence_kind"] = "controlled_same_state_regression"
        report["exact_state_gate"] = str(ROOT / f"comparisons/ab_{width}/comparison.json")
        module.write_evidence(output, report, ref, actual, valid)
        assert report["passed"] and report["classification"] == "pixel_identical"
        assert report["excluded_fraction"] == 0.0
        records.append({"resolution": [width, height], "label": frame["label"],
                        "classification": report["classification"], "report": str(output/'report.json')})
        if len(records) % 6 == 0:
            print(f"Standard visual reports: {len(records)}/46 pixel-identical", flush=True)
(ROOT / "standard_visual/summary.json").write_text(json.dumps(records, indent=2), encoding="utf-8")
print(json.dumps({"passed": True, "reports": len(records)}), flush=True)
