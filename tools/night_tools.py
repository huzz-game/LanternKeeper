"""Bounded Godot invocations for the Lantern Keeper production workflow."""
from pathlib import Path
import json
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT_BIN", "D:/software/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe")


def engine(*args, timeout=90):
    result = subprocess.run([GODOT, "--headless", "--path", str(ROOT), *args],
                            capture_output=True, text=True, encoding="utf-8",
                            errors="replace", timeout=timeout)
    print(result.stdout[-10000:])
    print(result.stderr[-12000:])
    return result.returncode


def dispatch(op, payload):
    return engine("--script", str(ROOT / ".agents/skills/godot/scripts/core/dispatcher.gd"),
                  op, json.dumps(payload, ensure_ascii=False))


if __name__ == "__main__":
    command = sys.argv[1]
    if command == "import":
        sys.exit(engine("--import", timeout=120))
    if command == "inputs":
        actions = [{"type": "add_input_action", "action_name": "ultimate"}]
        bindings = [("ultimate", "InputEventKey", {"physical_keycode": 81})]
        for action, axis, value, button in [
            ("move_left", 0, -1.0, 13), ("move_right", 0, 1.0, 14),
            ("move_up", 1, -1.0, 11), ("move_down", 1, 1.0, 12),
        ]:
            bindings.append((action, "InputEventJoypadMotion", {"axis": axis, "axis_value": value}))
            bindings.append((action, "InputEventJoypadButton", {"button_index": button}))
        for action, button in [("pause", 6), ("flare", 2), ("ultimate", 3)]:
            bindings.append((action, "InputEventJoypadButton", {"button_index": button}))
        for action, kind, properties in bindings:
            actions.append({"type": "add_input_event", "action_name": action,
                            "event": {"__resource_type": kind, "properties": properties}})
        sys.exit(dispatch("project_batch", {"actions": actions}))
    if command == "inspect":
        for scene in sys.argv[2:]:
            dispatch("inspect_scene", {"scene_path": scene})
    if command == "dispatch":
        sys.exit(dispatch(sys.argv[2], json.loads(Path(sys.argv[3]).read_text(encoding="utf-8-sig"))))
