extends "res://tools/playtest_nights.gd"
## Natural progression QA. Inherits the original movement, skills and upgrade policy.
## Only fixture mode may pre-unlock one depth; it never awards wins or resources.

var _progression_mode: String = "earned"
var _requested_depth: int = 1
var _readback_only: bool = false
var _expected_profile: Dictionary = {}
var _loaded_profile: Dictionary = {}
var _run_profile: Dictionary = {}
var _unlock_after: String = "hua_ling"


func _start() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var parsed: Variant = JSON.parse_string(arguments[0]) if arguments.size() == 1 else null
	if not parsed is Dictionary:
		_reject_configuration("invalid_arguments")
		return
	var options: Dictionary = parsed
	_seed = int(options.get("seed", 1117))
	_radius = 105.0
	_wall_limit = 140.0
	_character_id = "ah_ying"
	_map_id = "meadow"
	_progression_mode = str(options.get("mode", ""))
	_requested_depth = int(options.get("depth", 0))
	_readback_only = bool(options.get("readback_only", false))
	_configuration_probe = bool(options.get("configuration_probe", false))
	_unlock_after = str(options.get("unlock_after", "hua_ling"))
	_isolated_user_root = str(options.get("isolated_user_root", ""))
	var expected: Variant = options.get("expected_profile", {})
	if not expected is Dictionary or not ["earned", "fixture"].has(_progression_mode) \
			or _requested_depth < 1 or _requested_depth > 10 \
			or not ["", "hua_ling"].has(_unlock_after):
		_reject_configuration("invalid_progression_configuration")
		return
	_expected_profile = expected
	_unlock_fixture = _progression_mode == "fixture"
	if not _prepare_profile():
		return
	var app_scene: PackedScene = load(APP_SCENE_PATH) as PackedScene
	_app = app_scene.instantiate()
	root.add_child(_app)
	if _readback_only:
		print("PROGRESSION_READBACK " + JSON.stringify({"ok": true,
			"mode": _progression_mode, "profile": _loaded_profile,
			"menu_checks": _readback_menu_checks(),
			"user_data_dir": OS.get_user_data_dir()}))
		await _app.call("_request_quit")
		return
	_rng.seed = _seed + 73001
	_clockwise = 1.0 if _rng.randf() >= 0.5 else -1.0
	_roam_angle = _rng.randf_range(0.0, TAU)
	_app.call("_on_command_requested", "prepare", "")
	for _index: int in range(_requested_depth - 1):
		_app.call("_on_command_requested", "depth", "")
	_app.call("start_run", _seed)
	_world = _app.get_node("NightWorld")
	_model = _app.get("session")
	_center = _world.hero.position - Vector2(_radius, 0.0)
	_started_usec = Time.get_ticks_usec()
	_previous_usec = _started_usec
	_observation.reset(_world.hero.position, _started_usec, _model.elapsed)
	if str(_model.character.id) != _character_id or _model.map_id != _map_id \
			or _model.depth != _requested_depth or _model.long_night:
		_finish("unexpected_run_configuration", false)
		return
	_initial_state = {"health": _model.health, "max_health": _model.max_health(),
		"fuel": _model.fuel, "max_fuel": _model.max_fuel(), "level": _model.level,
		"xp": _model.xp, "elapsed": _model.elapsed, "arts": _model.arts.duplicate(),
		"wicks": _model.wicks.duplicate(), "buildings": _model.buildings.duplicate()}
	_event("started", {"seed": _seed, "mode": _progression_mode,
		"depth": _requested_depth, "profile_changes": _profile_changes,
		"loaded_profile": _loaded_profile, "profile_at_start": _run_profile,
		"fixture_is_earned_progress": false, "initial_state": _initial_state,
		"user_data_dir": OS.get_user_data_dir()})
	if _configuration_probe:
		print("PROGRESSION_CONFIGURATION " + JSON.stringify({"ok": true,
			"natural_run_completed": false, "mode": _progression_mode,
			"depth": _model.depth, "loaded_profile": _loaded_profile,
			"profile_at_start": _run_profile, "profile_changes": _profile_changes,
			"initial_state": _initial_state, "user_data_dir": OS.get_user_data_dir()}))
		await _app.call("_request_quit")
		return
	process_frame.connect(_drive)


func _prepare_profile() -> bool:
	var expected_root: String = _isolated_user_root.replace("\\", "/").simplify_path()
	var actual: String = OS.get_user_data_dir().replace("\\", "/").simplify_path()
	if expected_root.is_empty() or not expected_root.is_absolute_path() \
			or not actual.to_lower().begins_with(expected_root.to_lower().trim_suffix("/") + "/"):
		_reject_configuration("isolated_user_root_required")
		return false
	var profile: Node = root.get_node("NightProfile")
	_loaded_profile = profile.call("payload").duplicate(true)
	if bool(profile.get("read_only")):
		_reject_configuration("profile_read_only")
		return false
	if not _expected_profile.is_empty():
		# Compare both sides in the same JSON representation. Typed Dictionaries/Arrays
		# and integer Variants from the model are not the untyped JSON wire values.
		if not profiles_match(_loaded_profile, _expected_profile):
			print("PROGRESSION_CONTINUITY_MISMATCH " + JSON.stringify({
				"actual": _loaded_profile, "expected": _expected_profile}))
			_reject_configuration("profile_continuity_failed")
			return false
	else:
		if _readback_only or not _is_fresh_profile(_loaded_profile):
			_reject_configuration("fresh_profile_required")
			return false
	if _readback_only:
		return true
	if _unlock_fixture:
		if not _expected_profile.is_empty() or not _is_fresh_profile(_loaded_profile):
			_reject_configuration("fixture_requires_separate_fresh_profile")
			return false
		var depths: Dictionary = _loaded_profile.depths.duplicate(true)
		depths["meadow"] = _requested_depth
		profile.set("depths", depths)
		_profile_changes = {"depths": {"before": _loaded_profile.depths.duplicate(),
			"after": depths.duplicate()}}
		if not bool(profile.call("save_profile")):
			_reject_configuration("fixture_save_failed")
			return false
	_run_profile = profile.call("payload").duplicate(true)
	if int(_run_profile.depths.get("meadow", 1)) < _requested_depth:
		_reject_configuration("requested_depth_not_earned")
		return false
	return true


static func profiles_match(actual: Dictionary, expected: Dictionary) -> bool:
	var wire_profile: Variant = JSON.parse_string(JSON.stringify(actual))
	return wire_profile == expected


func _readback_menu_checks() -> Dictionary:
	_app.call("_on_command_requested", "map", "crystal")
	var crystal_available: bool = str(_app.get("selected_map")) == "crystal"
	_app.call("_on_command_requested", "map", "meadow")
	var available_depth: int = int(_loaded_profile.depths.get("meadow", 1))
	for _index: int in range(available_depth - 1):
		_app.call("_on_command_requested", "depth", "")
	var selected_depth: int = int(_app.get("selected_depth"))
	var hua_ling_selectable: bool = false
	if _loaded_profile.unlocked.has("hua_ling"):
		# Select an already owned hero; do not attempt a new purchase on restart.
		_app.call("_on_command_requested", "hero", "hua_ling")
		hua_ling_selectable = str(_app.get("selected_hero")) == "hua_ling"
	return {"meadow_depth": selected_depth, "crystal_available": crystal_available,
		"hua_ling_selectable": hua_ling_selectable}


func _is_fresh_profile(value: Dictionary) -> bool:
	for key: String in ["runs", "wins", "stardust", "shards", "total_loops", "best_bloom"]:
		if float(value.get(key, -1)) != 0.0:
			return false
	if value.unlocked != ["ah_ying"] or not value.discoveries.is_empty():
		return false
	for rank: Variant in value.buildings.values():
		if int(rank) != 0:
			return false
	for depth: Variant in value.depths.values():
		if int(depth) != 1:
			return false
	return true


func _finish(reason: String, completed: bool) -> void:
	if _finished:
		return
	_finished = true
	_release_movement()
	if process_frame.is_connected(_drive):
		process_frame.disconnect(_drive)
	var profile: Node = root.get_node("NightProfile")
	var victory: bool = reason == "victory"
	var report: Dictionary = {"completed": completed, "reason": reason, "seed": _seed,
		"hero": str(_model.character.id), "map": _model.map_id, "depth": _model.depth,
		"mode": _progression_mode, "earned_progress_chain": not _unlock_fixture,
		"unlock_fixture": _unlock_fixture, "fixture_is_earned_progress": false,
		"profile_changes": _profile_changes, "loaded_profile": _loaded_profile,
		"profile_at_start": _run_profile, "initial_state": _initial_state,
		"victory": victory, "time": snappedf(_model.elapsed, 0.01),
		"health": _model.health, "fuel": _model.fuel, "dawn": _model.dawn,
		"kills": _model.kills, "level": _model.level, "revives": _model.revives,
		"bosses_defeated": _model.bosses_defeated, "boss_seen": _saw_boss,
		"loops": _model.loops, "max_bloom": _model.max_bloom,
		"expected_reward": _model.reward(victory),
		"wall_seconds": float(Time.get_ticks_usec() - _started_usec) / 1000000.0,
		"strategy": "small_circle_with_near_enemy_avoidance", "circle_radius": _radius,
		"decisions": _decisions, "observations": _observations,
		"user_data_dir": OS.get_user_data_dir()}
	if completed:
		# The application owns settlement. Defeat stays defeat; never call damage or award APIs.
		_app.call("_on_command_requested", "return", "")
		report["settled"] = _model.settled
		report["earned"] = _model.earned
		report["returned_to_menu"] = str(_app.get("page")) == "menu"
	report["profile_after_settlement"] = profile.call("payload").duplicate(true)
	var purchase: Dictionary = {"requested": _unlock_after, "attempted": false}
	if completed and _model.settled and not _unlock_fixture and not _unlock_after.is_empty():
		var entry: Dictionary = _model.content.find_entry(_model.content.characters, _unlock_after)
		var unlocked: Array = profile.get("unlocked")
		purchase["cost"] = int(entry.cost)
		purchase["already_owned"] = unlocked.has(_unlock_after)
		if not unlocked.has(_unlock_after) and int(profile.get("shards")) >= int(entry.cost):
			purchase["attempted"] = true
			_app.call("_on_command_requested", "hero", _unlock_after)
			purchase["succeeded"] = (profile.get("unlocked") as Array).has(_unlock_after)
			_app.call("_on_command_requested", "menu", "")
	report["character_purchase"] = purchase
	report["profile_after"] = profile.call("payload").duplicate(true)
	print("PROGRESSION_RESULT " + JSON.stringify(report))
	_model = null
	_world = null
	await _app.call("_request_quit")
	_app = null
