"""Sequential correctness gates; stops at the first failure. No timing runs."""
from pathlib import Path
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
schedule = [(side, "focus", f"{side}_focus_expanded", "") for side in ["baseline", "candidate"]]
schedule += [(side, "validate", f"{side}_validate", "") for side in ["baseline", "candidate"]]
selections = ["test_enemy_identity", "test_pool_reuse", "test_sprite_frame_animator",
              "test_pixellab_runtime", "test_boss_casts", "test_world_obstacles",
              "test_night_polish", "test_full_capacity_combat_stays_bounded_on_both_maps"]
for selection in selections:
    for side in ["baseline", "candidate"]:
        schedule.append((side, "test", side + "_" + selection, selection))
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
    (ROOT/"regression_summary.json").write_text(json.dumps(records, indent=2), encoding="utf-8")
    print(json.dumps({"label": label, "exit_code": result.returncode,
                      "counts": summary.get("parsed_counts"), "errors": summary.get("errors")}), flush=True)
    if result.returncode:
        raise SystemExit(result.returncode)
print("All scheduled correctness gates passed; no performance executed.", flush=True)
