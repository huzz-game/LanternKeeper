"""Offline by default; one authorized release stress run per explicit invocation."""
from pathlib import Path
import json
import shutil
import sys
import tempfile

OUT = Path(__file__).resolve().parent
ROOT = OUT.parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/tests/release_profile"))
import prepare_probe as probe
import release_gate as gate

SPEC_PATH = OUT / "profile_spec.json"
ORDER = ["baseline", "candidate", "candidate", "baseline", "baseline", "candidate"]


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def checked_spec():
    spec = read(SPEC_PATH)
    probe.require(spec["order"] == ORDER, "Order changed")
    probe.require(spec["warmup_seconds"] == 10.0 and spec["sample_seconds"] == 20.0
                  and spec["timeout_seconds"] == 60, "Measurement protocol changed")
    for name, digest in spec["tools"].items():
        probe.require(probe.sha(ROOT / name) == digest, "Frozen harness changed: " + name)
    for name, digest in spec["bundle_files"].items():
        probe.require(probe.sha(OUT / name) == digest, "Frozen bundle changed: " + name)
    pool = spec["stress_pool"]
    probe.require(pool["resident_enemies"] == 184 and pool["active_indices"] == list(range(183, 3, -1))
                  and pool["first_pool_index"] == 0 and pool["first_active_index"] == 183,
                  "Population contract changed")
    return spec


def checked_exports(spec):
    source = read(OUT / "release_manifest.json")
    records = {}
    for side in ("baseline", "candidate"):
        folder = OUT / "artifacts" / side
        path = folder / "artifact_manifest.json"
        record = read(path)
        package = folder / "original_package"
        archive = folder / "LanternKeeper.zip"
        probe.require(record["ok"] and record["side"] == side, "Invalid export status")
        probe.require(Path(record["original_package"]).resolve() == package.resolve()
                      and Path(record["package_zip"]).resolve() == archive.resolve(),
                      "Only this bundle's new exports are permitted")
        probe.require(record["source_commit"] == source["base_commit"]
                      and record["runtime_sha256"] == source[side + "_runtime_sha256"]
                      and record["source"]["runtime_sha256"] == record["runtime_sha256"]
                      and record["source"]["matched_pinned_source"]
                      and record["source"]["side"] == side, "Source provenance changed")
        for key in ("engine", "template", "preset_sha256", "base_tree_manifest_sha256"):
            probe.require(record[key] == source[key], "Export configuration differs: " + key)
        contract = {"protocol": probe.PROTOCOL, "source_commit": source["base_commit"],
                    "delivery_zip": str(archive), "zip_prefix": record["zip_prefix"],
                    "zip_sha256": record["package_zip_fingerprint"]["sha256"],
                    "exe_sha256": record["exe_fingerprint"]["sha256"],
                    "stress_pool": spec["stress_pool"]}
        actual = probe.manifest(package)
        probe.require_embedded_package(actual)
        probe.validate_contract(contract, probe.sha(package / "LanternKeeper.exe"))
        probe.require(actual == {name: item["sha256"] for name, item in record["package_files"].items()}
                      == probe.delivery_manifest(contract), "Package/ZIP inventory differs")
        records[side] = {"manifest_sha256": probe.sha(path), "package": str(package),
                         "contract": contract, "runtime_sha256": record["runtime_sha256"],
                         "source_provenance": record["source_provenance"]}
    probe.require(records["baseline"]["contract"]["exe_sha256"] !=
                  records["candidate"]["contract"]["exe_sha256"], "Identical exports")
    return records


def execute_next():
    directory = OUT / "release_comparison"
    directory.mkdir(exist_ok=True)
    state_path = directory / "state.json"
    # An interrupted owner leaves this marker; neither concurrent execution nor retry is allowed.
    lock = directory / "execution.lock"
    with lock.open("x", encoding="utf-8") as stream:
        stream.write("Exclusive single-run controller; retained on interruption.\n")
    state = read(state_path) if state_path.exists() else {
        "status": "ready", "runs": [], "order": ORDER,
        "workspace": tempfile.mkdtemp(prefix="lantern_uniform_release_ab_"),
        "spec_sha256": probe.sha(SPEC_PATH),
        "gpu_policy": "GPU unusable on this adapter; retain every raw value, infer no GPU gain.",
        "scope": "Synthetic 180-active/184-resident release stress; all observation cost retained."}
    probe.require(state["status"] == "ready" and len(state["runs"]) < 6,
                  "Series failed, interrupted, or complete; no retries or extra runs")
    index = len(state["runs"])
    side = ORDER[index]
    label = f"{index + 1:02d}_{side}"
    entry = {"index": index + 1, "variant": side, "status": "preparing"}
    state.update(status="running", in_flight=label)
    probe.write_json(state_path, state)
    reports = directory / label
    request = None
    try:
        reports.mkdir()
        spec = checked_spec()
        probe.require(probe.sha(SPEC_PATH) == state["spec_sha256"] and state["order"] == ORDER,
                      "Frozen series changed")
        exports = checked_exports(spec)
        if "exports" in state:
            probe.require(exports == state["exports"], "Export evidence changed during series")
        else:
            state["exports"] = exports
            probe.write_json(state_path, state)
        selected = exports[side]
        entry["source"] = selected
        request = probe.prepare(Path(selected["package"]), "LanternKeeper.exe",
            Path(state["workspace"]) / label, selected["contract"], "stress_180_fixture", formal=True)
        probe.require(request["timeout_seconds"] == 60 and request["options"]["seed"] == 1117
                      and request["options"]["warmup_seconds"] == 10.0
                      and request["options"]["sample_seconds"] == 20.0, "Unexpected prepared protocol")
        probe.write_json(reports / "request.json", request)
        probe.verify_prepared_files(request)
        process = gate.run_check(label, request["argv"],
            gate.isolated_environment(Path(request["user_root"]), Path(request["argv"][0])),
            Path(request["cwd"]), reports, timeout=60, structured=False)
        entry["process"] = process
        output = Path(request["options"]["report_path"]).parent
        report = read(output / "report.json")
        log = (output / "engine.log").read_text(encoding="utf-8")
        gate.verify_output(log, 0, False)
        entry["validation"] = probe.validate_evidence(request, report, log,
            exit_code=0, elapsed_seconds=process["seconds"])
        entry["metrics"] = {key: report[key] for key in (
            "sample_frames", "sample_actual_seconds", "main_thread_frame_interval_ms",
            "probe_and_input_overhead_ms", "render_cpu_ms", "render_gpu_ms")}
        entry.update(gpu_usable=False, status="passed_pending_image_review")
    except BaseException as error:
        entry.update(status="failed", error=f"{type(error).__name__}: {error}")
        raise
    finally:
        try:
            # Also preserve partial evidence when preparation failed before returning a request.
            output = Path(state["workspace"]) / label / "output"
            if output.is_dir():
                for file in output.iterdir():
                    if file.is_file():
                        shutil.copyfile(file, reports / file.name)
        except BaseException as error:
            entry.update(status="failed", archive_error=str(error))
        state["runs"].append(entry)
        state.pop("in_flight", None)
        state["status"] = ("complete_pending_review" if len(state["runs"]) == 6 else "ready") \
            if entry["status"] == "passed_pending_image_review" else "stopped_failure"
        probe.write_json(state_path, state)
        if reports.is_dir():
            probe.write_json(reports / "result.json", entry)
        # Failure markers intentionally remain. Success unlocks only the next fixed run.
        if entry["status"] == "passed_pending_image_review":
            lock.unlink()
        print(json.dumps(entry, ensure_ascii=False))


if __name__ == "__main__":
    if sys.argv[1:] == ["--execute-next"]:
        execute_next()
    elif sys.argv[1:] == ["--check-exports"]:
        print(json.dumps(checked_exports(checked_spec()), indent=2))
    elif sys.argv[1:] in ([], ["--plan"]):
        print(json.dumps(checked_spec(), indent=2))
    else:
        raise SystemExit("Use --plan, --check-exports (offline), or authorized --execute-next")
