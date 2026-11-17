"""Complete the approved remaining gates after confirmed audio-runner teardown fix."""
from pathlib import Path
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
schedule = [("candidate", "test-direct", "candidate_boss_shutdown_verified", "test_boss_casts")]
schedule += [(side, "focus", side + "_focus_placement", "") for side in ["baseline", "candidate"]]
for selection in ["test_world_obstacles", "test_night_polish",
                  "test_full_capacity_combat_stays_bounded_on_both_maps"]:
    for side in ["baseline", "candidate"]:
        schedule.append((side, "test", side + "_remaining_" + selection, selection))
schedule += [(side, "validate", side + "_validate_final", "") for side in ["baseline", "candidate"]]
records = []
for side, stage, label, selection in schedule:
    command = [sys.executable, "-X", "utf8", str(ROOT/"run_correctness.py"), side, stage, label]
    if selection:
        command += ["--select", selection]
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8")
    (ROOT/(label + "_wrapper.log")).write_text(result.stdout+result.stderr, encoding="utf-8")
    summary_path = ROOT/"runs"/label/"summary.json"
    summary = json.loads(summary_path.read_text(encoding="utf-8")) if summary_path.exists() else {}
    record = {"label": label, "exit_code": result.returncode, "summary": summary}
    records.append(record)
    (ROOT/"remaining_regression_summary.json").write_text(json.dumps(records, indent=2), encoding="utf-8")
    print(json.dumps({"label": label, "exit_code": result.returncode,
                      "counts": summary.get("parsed_counts"), "errors": summary.get("errors")}), flush=True)
    if result.returncode:
        raise SystemExit(result.returncode)
print("Remaining correctness gates passed. No performance executed.", flush=True)
