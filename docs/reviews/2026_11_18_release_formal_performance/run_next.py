"""Run exactly one authorized formal sample; never retry failed/interrupted state."""
from pathlib import Path
import hashlib
import json
import shutil
import struct
import sys
import zlib

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/tests/release_profile"))
import prepare_probe as probe
import release_gate as gate


def png_check(path):
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    offset = 8
    compressed = bytearray()
    header = None
    while offset < len(data):
        size = int.from_bytes(data[offset:offset+4], "big")
        kind = data[offset+4:offset+8]
        body = data[offset+8:offset+8+size]
        assert zlib.crc32(kind+body) & 0xffffffff == int.from_bytes(data[offset+8+size:offset+12+size], "big")
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        if kind == b"IDAT":
            compressed.extend(body)
        offset += size + 12
    width, height, bits, color, comp, filt, interlace = header
    assert (width, height) == (1280, 720) and bits == 8 and color in (2, 6) and interlace == 0
    stride = 1 + width * (3 if color == 2 else 4)
    raw = zlib.decompress(compressed)
    assert len(raw) == stride * height and all(raw[i*stride] <= 4 for i in range(height))
    return {"crc_and_scanlines_valid": True, "resolution": [width, height]}


state_path = Path(json.loads((ROOT / "build/release_profile_formal/current.json").read_text())["state"])
state = json.loads(state_path.read_text())
assert state["status"] == "ready", "No recovery/retry of failed or interrupted formal series"
index = len(state["runs"])
assert index < 6
for name, digest in state["tool_sha256"].items():
    assert probe.sha(ROOT / name) == digest, "Frozen tool changed: " + name
case = state["order"][index]
label = f"{index + 1:02d}_{case}"
reports = Path(state["reports"]) / label
reports.mkdir()
entry = {"index": index + 1, "case": case, "status": "preparing", "reports": str(reports)}
state["status"] = "running"
state["in_flight"] = label
probe.write_json(state_path, state)
request = None
try:
    request = probe.prepare(Path(state["original_package"]), "LanternKeeper.exe",
                            Path(state["workspace"]) / label, state["contract"], case, formal=True)
    assert request["options"]["seed"] == state["seed"]
    assert request["options"]["warmup_seconds"] == 10 and request["options"]["sample_seconds"] == 20
    assert request["timeout_seconds"] == 60
    probe.write_json(reports / "request.json", request)
    probe.verify_prepared_files(request)
    entry["process"] = gate.run_check(label, request["argv"],
        gate.isolated_environment(Path(request["user_root"]), Path(request["argv"][0])),
        Path(request["cwd"]), reports, timeout=60, structured=False)
    output = Path(request["options"]["report_path"]).parent
    log = (output / "engine.log").read_text(encoding="utf-8")
    gate.verify_output(log, 0, False)
    report = json.loads(Path(request["options"]["report_path"]).read_text(encoding="utf-8"))
    entry["validation"] = probe.validate_evidence(request, report, log,
        exit_code=0, elapsed_seconds=entry["process"]["seconds"])
    entry["png_check"] = png_check(Path(request["options"]["screenshot_path"]))
    entry["metrics"] = {key: report[key] for key in (
        "sample_frames", "sample_actual_seconds", "warmup_actual_seconds",
        "main_thread_frame_interval_ms", "probe_and_input_overhead_ms", "render_cpu_ms", "render_gpu_ms")}
    entry["nonce"] = request["options"]["nonce"]
    entry["population_rows"] = len(report["population_samples_4hz"])
    entry["status"] = "passed"
except Exception as error:
    entry.update(status="failed", error=f"{type(error).__name__}: {error}")
finally:
    if request:
        output = Path(request["options"]["report_path"]).parent
        for file in output.iterdir():
            if file.is_file():
                shutil.copyfile(file, reports / file.name)
    probe.write_json(reports / "result.json", entry)
    state["runs"].append(entry)
    state.pop("in_flight", None)
    state["status"] = ("complete_pending_image_review" if len(state["runs"]) == 6 else "ready") if entry["status"] == "passed" else "stopped_failure"
    probe.write_json(state_path, state)
print(json.dumps({"index": index+1, "case": case, "status": entry["status"],
                  "metrics": entry.get("metrics"), "error": entry.get("error")}, ensure_ascii=False), flush=True)
raise SystemExit(0 if entry["status"] == "passed" else 1)
