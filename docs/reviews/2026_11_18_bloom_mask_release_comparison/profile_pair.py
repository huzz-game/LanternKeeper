"""One bounded release-template stress comparison at a time, never retry a failed series."""
from pathlib import Path
import json
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/tests/release_profile"))
import prepare_probe as probe
import release_gate as gate


def main():
    if sys.argv[1:] != ["--execute-next"]:
        raise SystemExit("Offline by default; assigned exclusive window required")
    export = json.loads((OUT / "release_export/report.json").read_text())
    assert export["ok"]
    directory = OUT / "release_comparison"
    directory.mkdir(exist_ok=True)
    state_path = directory / "state.json"
    previous = json.loads((ROOT / "docs/reviews/2026_11_18_release_formal_performance/state.json").read_text())
    if state_path.exists():
        state = json.loads(state_path.read_text())
    else:
        candidate_contract = dict(previous["contract"], source_commit=export["source_commit"],
            delivery_zip=export["package_zip"], zip_sha256=export["package_zip_fingerprint"]["sha256"],
            exe_sha256=export["exe_fingerprint"]["sha256"])
        state = {"status": "ready", "runs": [],
            "order": ["baseline", "candidate", "candidate", "baseline", "baseline", "candidate"],
            "workspace": tempfile.mkdtemp(prefix="lantern_mask_release_ab_"),
            "packages": {"baseline": previous["original_package"], "candidate": export["original_package"]},
            "contracts": {"baseline": previous["contract"], "candidate": candidate_contract},
            "tools": {name: probe.sha(ROOT / name) for name in [
                "tools/tests/release_profile/release_profile.gd", "tools/tests/release_profile/release_profile.tscn",
                "tools/tests/release_profile/prepare_probe.py", "tools/release_gate.py"]},
            "gpu_policy": "Raw values retained; all GPU series unusable on this adapter. Do not infer GPU gains.",
            "scope": "Release-template synthetic 180-active/184-resident stress only; no observer-cost subtraction"}
    assert state["status"] == "ready" and len(state["runs"]) < 6
    for name, digest in state["tools"].items():
        assert probe.sha(ROOT / name) == digest, "Frozen harness changed"
    index = len(state["runs"])
    variant = state["order"][index]
    label = f"{index+1:02d}_{variant}"
    reports = directory / label
    reports.mkdir()
    entry = {"index": index+1, "variant": variant, "status": "preparing"}
    state["status"] = "running"
    state["in_flight"] = label
    probe.write_json(state_path, state)
    request = None
    try:
        request = probe.prepare(Path(state["packages"][variant]), "LanternKeeper.exe",
            Path(state["workspace"]) / label, state["contracts"][variant], "stress_180_fixture", formal=True)
        probe.write_json(reports / "request.json", request)
        probe.verify_prepared_files(request)
        process = gate.run_check(label, request["argv"],
            gate.isolated_environment(Path(request["user_root"]), Path(request["argv"][0])),
            Path(request["cwd"]), reports, timeout=60, structured=False)
        output = Path(request["options"]["report_path"]).parent
        report = json.loads((output / "report.json").read_text(encoding="utf-8"))
        log = (output / "engine.log").read_text(encoding="utf-8")
        gate.verify_output(log, 0, False)
        entry["validation"] = probe.validate_evidence(request, report, log,
            exit_code=0, elapsed_seconds=process["seconds"])
        entry["process"] = process
        entry["metrics"] = {key: report[key] for key in [
            "sample_frames", "sample_actual_seconds", "main_thread_frame_interval_ms",
            "probe_and_input_overhead_ms", "render_cpu_ms", "render_gpu_ms"]}
        # CPU frame intervals remain valid when the ANGLE GPU counter is zero or corrupt.
        entry["gpu_usable"] = False
        entry["status"] = "passed_pending_image_review"
    except BaseException as error:
        entry.update(status="failed", error=str(error))
        raise
    finally:
        if request:
            output = Path(request["options"]["report_path"]).parent
            for file in output.iterdir():
                if file.is_file():
                    shutil.copyfile(file, reports / file.name)
        probe.write_json(reports / "result.json", entry)
        state["runs"].append(entry)
        state.pop("in_flight", None)
        state["status"] = ("complete_pending_review" if len(state["runs"]) == 6 else "ready") \
            if entry["status"] == "passed_pending_image_review" else "stopped_failure"
        probe.write_json(state_path, state)
        print(json.dumps({key: value for key, value in entry.items() if key not in ["process", "validation"]}))


if __name__ == "__main__":
    main()
