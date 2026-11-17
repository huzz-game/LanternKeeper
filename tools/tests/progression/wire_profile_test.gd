extends SceneTree
## Regression for typed model containers compared with untyped JSON CLI payloads.

const DRIVER: GDScript = preload("res://tools/tests/progression/progression_driver.gd")


func _initialize() -> void:
	var records: Dictionary[String, float] = {"meadow": 0.26318359375, "crystal": 0.0}
	var unlocked: Array[String] = ["ah_ying"]
	var model: Dictionary = {"version": 3, "records": records, "unlocked": unlocked,
		"shards": 5, "depths": {"meadow": 2, "crystal": 1}}
	var wire: Dictionary = JSON.parse_string(JSON.stringify(model))
	var passed: bool = DRIVER.profiles_match(model, wire)
	var changed: Dictionary = wire.duplicate(true)
	changed.shards = 6
	passed = passed and not DRIVER.profiles_match(model, changed)
	changed = wire.duplicate(true)
	changed.unlocked.append("hua_ling")
	passed = passed and not DRIVER.profiles_match(model, changed)
	changed = wire.duplicate(true)
	changed.depths.meadow = 3
	passed = passed and not DRIVER.profiles_match(model, changed)
	changed = wire.duplicate(true)
	changed.records.meadow = 0.4
	passed = passed and not DRIVER.profiles_match(model, changed)
	changed = wire.duplicate(true)
	changed["unexpected_progress"] = 1
	passed = passed and not DRIVER.profiles_match(model, changed)
	changed = wire.duplicate(true)
	changed.erase("records")
	passed = passed and not DRIVER.profiles_match(model, changed)
	print(JSON.stringify({"ok": passed, "checks": 7,
		"direct_model_wire_equality": model == wire}))
	quit(0 if passed else 1)
