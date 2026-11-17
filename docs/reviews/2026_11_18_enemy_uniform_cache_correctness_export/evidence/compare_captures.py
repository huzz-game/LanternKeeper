"""Strict full-frame RGBA + state equality; does not launch Godot or alter captures."""
from pathlib import Path, PurePosixPath, PureWindowsPath
import argparse
import hashlib
import json

from PIL import Image, ImageChops


def absolute_state_paths(value, location="state") -> list[str]:
    if isinstance(value, dict):
        return [found for key, item in value.items()
                for found in absolute_state_paths(item, f"{location}.{key}")]
    if isinstance(value, list):
        return [found for index, item in enumerate(value)
                for found in absolute_state_paths(item, f"{location}[{index}]")]
    if isinstance(value, str) and not value.startswith("res://"):
        if PureWindowsPath(value).is_absolute() or PurePosixPath(value).is_absolute():
            return [location]
    return []


def compare(left: Path, right: Path, output: Path, same_source: bool,
            self_repeat_report: Path | None = None) -> dict:
    a = json.loads((left / "index.json").read_text(encoding="utf-8"))
    b = json.loads((right / "index.json").read_text(encoding="utf-8"))
    failures = []
    manifest = json.loads((Path(__file__).parent / "manifest.json").read_text(encoding="utf-8"))
    if a["source_sha256"] != manifest["baseline_sha256"]:
        failures.append("left capture is not pinned cca4dee baseline")
    expected_right = manifest["baseline_sha256"] if same_source else manifest["candidate_sha256"]
    if b["source_sha256"] != expected_right:
        failures.append("right capture is not the expected pinned source")
    if not same_source:
        if self_repeat_report is None:
            raise ValueError("A/B comparison requires a successful baseline self-repeat report")
        gate = json.loads(self_repeat_report.read_text(encoding="utf-8"))
        if not (gate["passed"] and gate["baseline_self_repeat"]
                and gate["left"] == str(left.resolve())
                and gate["source_sha256"] == [manifest["baseline_sha256"]] * 2):
            raise ValueError("Baseline self-repeat gate is not satisfied for this B1 capture")
    for key in ("evidence_kind", "seed", "resolution", "engine", "renderer",
                "probe_sha256", "driver_sha256", "step_count"):
        if a[key] != b[key]:
            failures.append(f"metadata differs: {key}")
    if same_source and a["source_sha256"] != b["source_sha256"]:
        failures.append("baseline self-repeat uses different sources")
    if a["errors"] or b["errors"]:
        failures.append("probe contains assertion/capture errors")
    for side, record in [("left", a), ("right", b)]:
        contaminated = absolute_state_paths(record["trace"], "trace")
        for index, frame in enumerate(record["frames"]):
            contaminated.extend(absolute_state_paths(frame["state"], f"frames[{index}].state"))
        if contaminated:
            failures.append(f"{side} behavior contains absolute paths: {contaminated}")
    if a["trace"] != b["trace"]:
        failures.append("exact per-step behavior/uniform trace differs")
    if len(a["frames"]) != a["step_count"] or len(b["frames"]) != b["step_count"]:
        failures.append("missing capture steps")
    if len(a["frames"]) != len(b["frames"]):
        failures.append("different frame counts")
    output.mkdir(parents=True, exist_ok=False)
    results = []
    for fa, fb in zip(a["frames"], b["frames"]):
        if fa != fb:
            failures.append(f"frame state/identity differs: {fa['label']}")
        pa, pb = left / fa["file"], right / fb["file"]
        with Image.open(pa) as ia, Image.open(pb) as ib:
            ia, ib = ia.convert("RGBA"), ib.convert("RGBA")
            if ia.size != ib.size:
                failures.append(f"frame dimensions differ: {fa['label']}")
                continue
            ba, bb = ia.tobytes(), ib.tobytes()
            changed = sum(ba[i:i+4] != bb[i:i+4] for i in range(0, len(ba), 4))
            error = max((abs(x-y) for x, y in zip(ba, bb)), default=0)
            if changed:
                failures.append(f"pixels differ: {fa['label']}")
            diff = ImageChops.difference(ia, ib)
            diff.save(output / (fa["label"] + "_rgba_diff.png"))
            # Display artifact only: RGB difference avoids invisible zero-alpha diff.
            ImageChops.difference(ia.convert("RGB"), ib.convert("RGB")).save(
                output / (fa["label"] + "_rgb_diff.png"))
            Image.blend(ia, ib, 0.5).save(output / (fa["label"] + "_overlay.png"))
            results.append({"label": fa["label"], "changed_pixels": changed,
                            "max_channel_error": error,
                            "left_rgba_sha256": hashlib.sha256(ba).hexdigest(),
                            "right_rgba_sha256": hashlib.sha256(bb).hexdigest()})
    report = {"passed": not failures, "failures": failures, "frames": results,
              "baseline_self_repeat": same_source,
              "left": str(left.resolve()), "right": str(right.resolve()),
              "source_sha256": [a["source_sha256"], b["source_sha256"]],
              "policy": "exact full RGBA and state; no masks, alignment or thresholds"}
    (output / "comparison.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("left", type=Path)
    parser.add_argument("right", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--baseline-self-repeat", action="store_true")
    parser.add_argument("--self-repeat-report", type=Path)
    args = parser.parse_args()
    if not args.baseline_self_repeat and args.self_repeat_report is None:
        parser.error("A/B requires --self-repeat-report pointing to the passed B1/B2 report")
    result = compare(args.left, args.right, args.output, args.baseline_self_repeat,
                     args.self_repeat_report)
    print(json.dumps({"passed": result["passed"], "failures": result["failures"]}))
    raise SystemExit(0 if result["passed"] else 1)
