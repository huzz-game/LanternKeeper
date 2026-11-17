"""Prepare an isolated behavior-only candidate; never write production files."""
from pathlib import Path
import difflib
import hashlib
import json

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
MODULE = Path("ui/run_end/reference_result")

source = (ROOT / MODULE / "reference_result.gd").read_text(encoding="utf-8")
old_clear = '\t_photo_status.text = ""\n\t_photo_status.tooltip_text = ""\n'
assert source.count(old_clear) == 1
candidate = source.replace(old_clear, "")
marker = "\t# Fix focus after state transitions hide a previously focused action.\n"
assert candidate.count(marker) == 1
candidate = candidate.replace(marker, '\tset_photo_status("")\n' + marker)
old_set = '''func set_photo_status(message: String, detail: String = "") -> void:
	_photo_status.text = message
	_photo_status.tooltip_text = detail if not detail.is_empty() else message
'''
new_set = '''func set_photo_status(message: String, detail: String = "") -> void:
	var had_focus: bool = _photo_status.has_focus()
	var has_message: bool = not message.is_empty()
	_photo_status.text = message
	_photo_status.tooltip_text = (detail if not detail.is_empty() else message) \\
		if has_message else ""
	_photo_status.focus_mode = Control.FOCUS_ALL if has_message else Control.FOCUS_NONE
	if had_focus and not has_message:
		focus_default()
'''
assert candidate.count(old_set) == 1
candidate = candidate.replace(old_set, new_set)
test_source = (ROOT / MODULE / "test_result_view.gd").read_text(encoding="utf-8")
extra_tests = (OUT / "additional_tests.gd.txt").read_text(encoding="utf-8")
outputs = {"reference_result.gd": (source, candidate),
           "test_result_view.gd": (test_source, test_source.rstrip() + "\n\n\n" + extra_tests)}
records = []
for name, (before, after) in outputs.items():
    path = OUT / "candidate" / MODULE / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(after, encoding="utf-8", newline="\n")
    (OUT / (name + ".diff")).write_text("".join(difflib.unified_diff(
        before.splitlines(True), after.splitlines(True),
        fromfile="a/" + str(MODULE / name).replace("\\", "/"),
        tofile="b/" + str(MODULE / name).replace("\\", "/"))), encoding="utf-8")
    records.append({"path": str(MODULE / name).replace("\\", "/"),
        "production_sha256": hashlib.sha256((ROOT / MODULE / name).read_bytes()).hexdigest(),
        "candidate_sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
(OUT / "manifest.json").write_text(json.dumps({"status": "offline_prepared_not_executed",
    "files": records, "scene_layout_changed": False, "engine_started": False}, indent=2),
    encoding="utf-8")
print(json.dumps(records, indent=2))
