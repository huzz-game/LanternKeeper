"""Offline raw-evidence verification and descriptive paired statistics; never launches."""
from pathlib import Path
import hashlib
import json
import math
import statistics

ROOT = Path(__file__).resolve().parent
ORDER = ["baseline", "candidate", "candidate", "baseline", "baseline", "candidate"]


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write(name, value):
    (ROOT / name).write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def stats(values):
    ordered = sorted(values)
    return {"count": len(values), "mean_ms": statistics.fmean(values),
            "p95_ms": ordered[math.ceil(len(values) * .95) - 1],
            "p99_ms": ordered[math.ceil(len(values) * .99) - 1],
            "over_16_67_count": sum(x > 16.67 for x in values),
            "over_16_67_percent": 100 * sum(x > 16.67 for x in values) / len(values)}


def main():
    state = read(ROOT / "state.json")
    assert state["status"] == "complete_pending_review"
    assert [r["variant"] for r in state["runs"]] == ORDER and len(state["runs"]) == 6
    raw_files = [ROOT / "state.json", ROOT / "window_release.json"]
    runs = []
    for entry in state["runs"]:
        label = f"{entry['index']:02d}_{entry['variant']}"
        folder = ROOT / label
        assert entry["status"] == "passed_pending_image_review" and entry["gpu_usable"] is False
        raw_files.extend(p for p in folder.iterdir() if p.is_file())
    # Pin original raw reports/logs/requests/results/images before computing summaries.
    write("raw_evidence_manifest.json", {"files": {
        p.relative_to(ROOT).as_posix(): {"sha256": sha(p), "bytes": p.stat().st_size}
        for p in sorted(raw_files)}, "runs": 6, "order": ORDER, "gpu_usable": False})
    for entry in state["runs"]:
        label = f"{entry['index']:02d}_{entry['variant']}"
        report = read(ROOT / label / "report.json")
        request = read(ROOT / label / "request.json")
        original_output = Path(request["options"]["report_path"]).parent
        for name in ("report.json", "engine.log", "frame.png"):
            assert sha(ROOT / label / name) == sha(original_output / name), label
        values = report["raw"]["frame_ms"]
        assert len(values) == report["sample_frames"]
        assert all(math.isfinite(x) and x > 0 for x in values)
        frame = stats(values)
        original = report["main_thread_frame_interval_ms"]
        for key in ("mean", "p95", "p99"):
            assert math.isclose(frame[key + "_ms"], original[key], abs_tol=1e-9), label
        assert 0 < entry["process"]["seconds"] <= 60
        runs.append({"index": entry["index"], "variant": entry["variant"], "label": label,
                     "frames": frame, "process_seconds": entry["process"]["seconds"],
                     "warmup_actual_seconds": report["warmup_actual_seconds"],
                     "sample_actual_seconds": report["sample_actual_seconds"],
                     "draw_calls": report["draw_calls"],
                     "render_cpu_ms": report["render_cpu_ms"],
                     "probe_and_input_overhead_ms": report["probe_and_input_overhead_ms"],
                     "render_gpu_ms_unusable": report["render_gpu_ms"]})
    pairs = []
    for index in range(3):
        pair = runs[index * 2:index * 2 + 2]
        baseline = next(r for r in pair if r["variant"] == "baseline")
        candidate = next(r for r in pair if r["variant"] == "candidate")
        delta = {key: candidate["frames"][key] - baseline["frames"][key]
                 for key in ("mean_ms", "p95_ms", "p99_ms", "over_16_67_percent")}
        percent = {key: 100 * delta[key] / baseline["frames"][key]
                   for key in ("mean_ms", "p95_ms", "p99_ms")}
        pairs.append({"pair": index + 1, "execution_order": [r["label"] for r in pair],
                      "baseline": baseline["frames"], "candidate": candidate["frames"],
                      "candidate_minus_baseline": delta, "relative_change_percent": percent})
    summary = {"scope": "Six fixed release-template synthetic stress runs; descriptive only",
               "order": ORDER, "runs": runs, "pairs": pairs,
               "method": "Nearest-rank percentiles; strict frame_ms > 16.67; no dropped samples or overhead subtraction",
               "delta_semantics": "Candidate minus baseline; negative is lower; fraction differences in percentage points",
               "paired_delta_median": {key: statistics.median(p["candidate_minus_baseline"][key] for p in pairs)
                    for key in ("mean_ms", "p95_ms", "p99_ms", "over_16_67_percent")},
               "relative_change_percent_median": {key: statistics.median(p["relative_change_percent"][key] for p in pairs)
                    for key in ("mean_ms", "p95_ms", "p99_ms")},
               "equal_weight_run_metric_means": {side: {
                    key: statistics.fmean(r["frames"][key] for r in runs if r["variant"] == side)
                    for key in ("mean_ms", "p95_ms", "p99_ms", "over_16_67_percent")}
                    for side in ("baseline", "candidate")},
               "frame_weighted_over_16_67_percent": {side:
                    100 * sum(r["frames"]["over_16_67_count"] for r in runs if r["variant"] == side) /
                    sum(r["frames"]["count"] for r in runs if r["variant"] == side)
                    for side in ("baseline", "candidate")},
               "gpu_usable": False, "additional_samples": 0, "candidate_adopted": False,
               "caveat": "Only three pairs; mixed pairwise results cannot establish robust improvement or platform-wide performance."}
    write("paired_summary.json", summary)
    lines = ["# Fixed six-run uniform cache comparison", "", summary["scope"], "", summary["method"], "",
             "All six process/evidence validations passed; no retry or additional samples. Window released.", "",
             "| Pair | Execution | Metric | Baseline | Candidate | C - B |",
             "|---|---|---|---:|---:|---:|"]
    for p in pairs:
        for key, unit in [("mean_ms", "mean ms"), ("p95_ms", "P95 ms"), ("p99_ms", "P99 ms"),
                          ("over_16_67_percent", ">16.67 ms % (delta pp)")]:
            lines.append(f"| {p['pair']} | {' / '.join(p['execution_order'])} | {unit} | "
                f"{p['baseline'][key]:.4f} | {p['candidate'][key]:.4f} | {p['candidate_minus_baseline'][key]:+.4f} |")
    lines += ["", "Raw GPU counters are preserved unchanged but unusable; no GPU benefit is inferred.",
              "All observation and input cost remains included. Dummy audio excludes real audio-device cost.",
              "These are artificial 180-active/184-resident runs, not natural play or mobile-budget proof.",
              "Pairwise tail results are mixed. No candidate adoption or robust speedup claim follows from this batch.",
              "", "Full original per-frame arrays are in each run's report.json; raw_evidence_manifest.json pins all evidence.",
              "Screenshot context review is separate from deterministic pixel regression and commercial visual acceptance."]
    (ROOT / "paired_summary.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
