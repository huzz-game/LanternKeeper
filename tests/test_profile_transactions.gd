extends "res://tests/test_case.gd"
## Permanent progress changes only commit after their file has been persisted.

const PROFILE_SCRIPT: GDScript = preload("res://autoloads/night_profile.gd")
const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const TEST_PATH: String = "user://profile_transaction_test.json"


func after_each() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(TEST_PATH + suffix):
			DirAccess.remove_absolute(TEST_PATH + suffix)


func test_failed_settlement_preserves_progress_and_can_retry_once() -> void:
	var profile: Node = _profile()
	var model: NightSession = _session()
	model.awakened["firefly"] = true
	model.loops = 4
	model.max_bloom = 0.5
	var before: Dictionary = profile.payload().duplicate(true)
	watch_signals(profile)
	assert_eq(profile.settle(model, true, _blocked_path(profile)), 0)
	assert_eq(profile.payload(), before)
	assert_false(model.settled)
	assert_eq(model.earned, 0)
	assert_false(profile.last_error.is_empty())
	assert_signal_not_emitted(profile, "profile_changed")
	var earned: int = profile.settle(model, true, TEST_PATH)
	assert_eq(earned, model.reward(true))
	assert_true(model.settled)
	assert_eq(profile.stardust, int(before.stardust) + earned)
	assert_eq(profile.wins, int(before.wins) + 1)
	assert_eq(profile.shards, int(before.shards) + 5)
	assert_eq(profile.total_loops, 4)
	assert_true(profile.discoveries.has("firefly_awaken"))
	assert_eq(profile.settle(model, true, TEST_PATH), earned)
	assert_eq(profile.stardust, int(before.stardust) + earned)
	assert_eq(profile.runs, int(before.runs) + 1)
	assert_signal_emit_count(profile, "profile_changed", 1)
	var reopened: Node = _profile()
	assert_true(reopened.load_profile(TEST_PATH))
	assert_eq(reopened.payload(), profile.payload())


func test_failed_purchase_and_unlock_do_not_charge_or_grant() -> void:
	var profile: Node = _profile()
	var before: Dictionary = profile.payload().duplicate(true)
	var blocked: String = _blocked_path(profile)
	watch_signals(profile)
	assert_false(profile.buy_building("lamp", blocked))
	assert_eq(profile.payload(), before)
	assert_false(profile.unlock_character("hua_ling", blocked))
	assert_eq(profile.payload(), before)
	assert_signal_not_emitted(profile, "profile_changed")
	assert_true(profile.buy_building("lamp", TEST_PATH))
	assert_eq(profile.stardust, int(before.stardust) - 20)
	assert_eq(int(profile.buildings.lamp), 1)
	assert_true(profile.unlock_character("hua_ling", TEST_PATH))
	assert_eq(profile.shards, int(before.shards) - 8)
	assert_true(profile.unlocked.has("hua_ling"))
	assert_true(profile.unlock_character("hua_ling", TEST_PATH))
	assert_eq(profile.shards, int(before.shards) - 8)
	assert_signal_emit_count(profile, "profile_changed", 2)
	var reopened: Node = _profile()
	assert_true(reopened.load_profile(TEST_PATH))
	assert_eq(reopened.payload(), profile.payload())


func test_future_version_guard_rejects_all_progress_transactions() -> void:
	var profile: Node = _profile()
	var file: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("{\"version\":999,\"stardust\":567}")
	file.close()
	var disk_before: String = FileAccess.get_file_as_string(TEST_PATH)
	var before: Dictionary = profile.payload().duplicate(true)
	assert_false(profile.load_profile(TEST_PATH))
	assert_true(profile.read_only)
	watch_signals(profile)
	var model: NightSession = _session()
	assert_eq(profile.settle(model, true, TEST_PATH), 0)
	assert_false(profile.buy_building("lamp", TEST_PATH))
	assert_false(profile.unlock_character("hua_ling", TEST_PATH))
	assert_eq(profile.payload(), before)
	assert_false(model.settled)
	assert_eq(FileAccess.get_file_as_string(TEST_PATH), disk_before)
	assert_signal_not_emitted(profile, "profile_changed")


func _profile() -> Node:
	var profile: Node = PROFILE_SCRIPT.new()
	autofree(profile)
	profile.apply_payload({"version": 2, "stardust": 500, "shards": 100})
	return profile


func _session() -> NightSession:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 7021)
	return model


func _blocked_path(profile: Node) -> String:
	# A file cannot be a directory: reliably exercise FileAccess failure on every OS.
	assert_true(profile.save_profile(TEST_PATH))
	return TEST_PATH + "/missing/profile.json"
