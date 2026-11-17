extends SceneTree
## QA-only natural first-night driver. Changes player input, never combat state.
## Run via playtest_nights.py so every seed has a fresh, isolated user directory.

const APP_SCENE_PATH: String = "res://game/night/lantern_keeper.tscn"
const OBSERVATION_SCRIPT: GDScript = preload("res://tools/playtest_observation.gd")
const MOVE_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down"
]

var _app: Node
## CLI check-only does not initialize autoload names. Defer application dependencies
## until _start, when the real project autoloads exist; no resource loads in the driver loop.
var _world: Variant
var _model: Variant
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _seed: int = 1117
var _character_id: String = "ah_ying"
var _map_id: String = "meadow"
var _unlock_fixture: bool = false
var _configuration_probe: bool = false
var _isolated_user_root: String = ""
var _profile_changes: Dictionary = {}
var _initial_state: Dictionary = {}
var _radius: float = 105.0
var _center: Vector2 = Vector2.ZERO
var _clockwise: float = 1.0
var _roam_angle: float = 0.0
var _next_recenter_loop: int = 5
var _started_usec: int = 0
var _previous_usec: int = 0
var _wall_limit: float = 130.0
var _frame_count: int = 0
var _frame_total_ms: float = 0.0
var _frame_max_ms: float = 0.0
var _max_enemies: int = 0
var _active_uses: int = 0
var _ultimate_uses: int = 0
var _next_observation: float = 0.0
var _last_boss_count: int = 0
var _saw_boss: bool = false
var _finished: bool = false
var _decisions: Array[Dictionary] = []
var _observations: Array[Dictionary] = []
var _observation: Variant = OBSERVATION_SCRIPT.new()


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if not arguments.is_empty():
		var parsed: Variant = JSON.parse_string(arguments[0])
		if not parsed is Dictionary:
			print("NIGHT_PLAYTEST_RESULT " + JSON.stringify({"completed": false,
				"reason": "invalid_arguments"}))
			quit(2)
			return
		var options: Dictionary = parsed
		_seed = int(options.get("seed", 1117))
		_radius = clampf(float(options.get("radius", 105.0)), 90.0, 120.0)
		_wall_limit = clampf(float(options.get("wall_limit", 130.0)), 5.0, 140.0)
		_character_id = str(options.get("character", "ah_ying"))
		_map_id = str(options.get("map", "meadow"))
		_unlock_fixture = bool(options.get("unlock_fixture", false))
		_configuration_probe = bool(options.get("configuration_probe", false))
		_isolated_user_root = str(options.get("isolated_user_root", ""))
	if not ["ah_ying", "hua_ling", "xing_chuan", "tong_hu"].has(_character_id) \
			or not ["meadow", "crystal"].has(_map_id):
		_reject_configuration("unknown_character_or_map")
		return
	if (_character_id != "ah_ying" or _map_id != "meadow") and not _unlock_fixture:
		_reject_configuration("explicit_unlock_fixture_required")
		return
	if not _prepare_profile():
		return
	_rng.seed = _seed + 73001
	_clockwise = 1.0 if _rng.randf() >= 0.5 else -1.0
	_roam_angle = _rng.randf_range(0.0, TAU)
	var app_scene: PackedScene = load(APP_SCENE_PATH) as PackedScene
	_app = app_scene.instantiate()
	root.add_child(_app)
	if _character_id != "ah_ying":
		_app.call("_on_command_requested", "hero", _character_id)
	if _map_id != "meadow":
		_app.call("_on_command_requested", "map", _map_id)
	_app.call("start_run", _seed)
	_world = _app.get_node("NightWorld")
	_model = _app.get("session")
	_center = _world.hero.position - Vector2(_radius, 0.0)
	_started_usec = Time.get_ticks_usec()
	_previous_usec = _started_usec
	_observation.reset(_world.hero.position, _started_usec, _model.elapsed)
	if str(_model.character.id) != _character_id or _model.map_id != _map_id \
		or _model.depth != 1 or _model.long_night:
		_finish("unexpected_run_configuration", false)
		return
	for rank: Variant in _model.buildings.values():
		if int(rank) != 0:
			_finish("profile_not_fresh", false)
			return
	_initial_state = {"health": _model.health, "max_health": _model.max_health(),
		"fuel": _model.fuel, "max_fuel": _model.max_fuel(), "level": _model.level,
		"xp": _model.xp, "elapsed": _model.elapsed, "arts": _model.arts.duplicate(),
		"wicks": _model.wicks.duplicate(), "buildings": _model.buildings.duplicate()}
	_event("started", {"seed": _seed, "radius": _radius, "clockwise": _clockwise,
		"hero": str(_model.character.id), "map": _model.map_id, "depth": _model.depth,
		"unlock_fixture": _unlock_fixture, "profile_changes": _profile_changes,
		"fixture_is_earned_progress": false, "initial_state": _initial_state,
		"user_data_dir": OS.get_user_data_dir()})
	if _configuration_probe:
		# Short integration test only; this never reports a completed natural run.
		print("NIGHT_PLAYTEST_CONFIG_RESULT " + JSON.stringify({"ok": true,
			"seed": _seed,
			"hero": str(_model.character.id), "map": _model.map_id, "depth": _model.depth,
			"unlock_fixture": _unlock_fixture, "profile_changes": _profile_changes,
			"initial_state": _initial_state, "user_data_dir": OS.get_user_data_dir()}))
		await _app.call("_request_quit")
		return
	process_frame.connect(_drive)


func _prepare_profile() -> bool:
	if _unlock_fixture:
		var expected: String = _isolated_user_root.replace("\\", "/").simplify_path()
		var actual: String = OS.get_user_data_dir().replace("\\", "/").simplify_path()
		if expected.is_empty() or not expected.is_absolute_path() \
				or not actual.to_lower().begins_with(expected.to_lower().trim_suffix("/") + "/"):
			_reject_configuration("isolated_user_root_required_for_fixture")
			return false
	var profile: Node = root.get_node("NightProfile")
	var before: Dictionary = profile.call("payload").duplicate(true)
	if int(before.runs) != 0 or int(before.wins) != 0 or int(before.stardust) != 0 \
			or int(before.shards) != 0 or bool(profile.get("read_only")) \
			or int(before.total_loops) != 0 or float(before.best_bloom) != 0.0 \
			or not before.discoveries.is_empty() or before.unlocked != ["ah_ying"]:
		_reject_configuration("profile_not_fresh")
		return false
	for unlocked_depth: Variant in before.depths.values():
		if int(unlocked_depth) != 1:
			_reject_configuration("profile_not_fresh")
			return false
	for rank: Variant in before.buildings.values():
		if int(rank) != 0:
			_reject_configuration("profile_not_fresh")
			return false
	if not _unlock_fixture:
		return true
	var unlocked: Array[String] = []
	unlocked.assign(before.unlocked)
	if not unlocked.has(_character_id):
		unlocked.append(_character_id)
		profile.set("unlocked", unlocked)
	if _map_id == "crystal":
		# These counters unlock the map only; the report identifies synthetic history.
		profile.set("wins", 1)
		profile.set("runs", 1)
	var after: Dictionary = profile.call("payload")
	for key: Variant in after:
		if before[key] != after[key]:
			_profile_changes[str(key)] = {"before": before[key], "after": after[key]}
			if not ["unlocked", "wins", "runs"].has(str(key)):
				_reject_configuration("fixture_changed_disallowed_profile_field")
				return false
	if not bool(profile.call("save_profile")):
		_reject_configuration("fixture_save_failed")
		return false
	return true


func _reject_configuration(reason: String) -> void:
	print("NIGHT_PLAYTEST_RESULT " + JSON.stringify({"completed": false, "reason": reason}))
	quit(2)


func _drive() -> void:
	if _finished:
		return
	var now: int = Time.get_ticks_usec()
	var observed_boss: Variant = _world.boss
	var observed_boss_id: int = observed_boss.get_instance_id() \
		if is_instance_valid(observed_boss) else 0
	var observed_boss_position: Vector2 = observed_boss.position \
		if observed_boss_id != 0 else Vector2.ZERO
	_observation.record_frame(_world.hero.position, observed_boss_id,
		observed_boss_position, _world.hero.mover.blocked)
	var frame_ms: float = float(now - _previous_usec) / 1000.0
	_previous_usec = now
	_frame_count += 1
	_frame_total_ms += frame_ms
	_frame_max_ms = maxf(_frame_max_ms, frame_ms)
	_max_enemies = maxi(_max_enemies, _world.enemies.size())
	var page: String = str(_app.get("page"))
	if page == "result":
		_finish("victory" if bool(_app.get("_last_victory")) else "defeat", true)
		return
	if float(now - _started_usec) / 1000000.0 >= _wall_limit:
		_finish("wall_time_limit", false)
		return
	if _model.elapsed >= 1200.0 or _frame_count >= 100000:
		_finish("simulation_limit", false)
		return
	if page == "upgrade":
		_release_movement()
		_choose_upgrade()
		return
	if page == "pause":
		# Window focus may pause a rendered run. Resume through the real UI command.
		_app.call("_on_command_requested", "resume", "")
		return
	if page != "hud":
		_release_movement()
		return
	_observe()
	_move()
	_use_skills()


func _move() -> void:
	if _model.loops >= _next_recenter_loop and not is_instance_valid(_world.boss):
		_roam_angle += _rng.randf_range(-0.7, 0.7)
		_center += Vector2.from_angle(_roam_angle) * 70.0
		var limit: float = _model.content.arena_size * 0.32
		_center = _center.clamp(-Vector2.ONE * limit, Vector2.ONE * limit)
		_next_recenter_loop = _model.loops + 5
	var radial: Vector2 = _world.hero.position - _center
	var angle: float = radial.angle() + _clockwise * 0.23
	var target: Vector2 = _center + Vector2.from_angle(angle) * _radius
	var direction: Vector2 = _world.hero.position.direction_to(target)
	var avoidance: Vector2 = Vector2.ZERO
	for enemy: Variant in _world.enemies:
		if not enemy.alive:
			continue
		var offset: Vector2 = _world.hero.position - enemy.position
		var safe_distance: float = 72.0 if enemy.is_boss() else 42.0
		var distance: float = offset.length()
		if distance > 0.001 and distance < safe_distance:
			avoidance += offset / distance * (1.0 - distance / safe_distance) * 1.4
	direction = (direction + avoidance.limit_length(1.3)).normalized()
	_set_action(&"move_left", maxf(0.0, -direction.x))
	_set_action(&"move_right", maxf(0.0, direction.x))
	_set_action(&"move_up", maxf(0.0, -direction.y))
	_set_action(&"move_down", maxf(0.0, direction.y))


func _set_action(action: StringName, strength: float) -> void:
	if strength > 0.001:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_movement() -> void:
	for action: StringName in MOVE_ACTIONS:
		Input.action_release(action)


func _use_skills() -> void:
	var cost: float = _model.content.active_costs[str(_model.character.id)]
	if _world.active_left <= 0.0 and _model.fuel >= cost:
		_app.call("_on_command_requested", "active", "")
		if _world.active_left > 0.0:
			_active_uses += 1
	if _model.charge >= _model.content.ultimate_charge:
		var before: float = _model.charge
		_app.call("_on_command_requested", "ultimate", "")
		if _model.charge < before:
			_ultimate_uses += 1


func _choose_upgrade() -> void:
	var choices: Array = _app.get("_choices")
	if choices.is_empty():
		_finish("empty_upgrade_choices", false)
		return
	var index: int = 0
	var best_score: float = -INF
	for candidate: int in range(choices.size()):
		var choice: Dictionary = choices[candidate]
		var score: float = _choice_score(choice)
		if score > best_score:
			index = candidate
			best_score = score
	var selected: Dictionary = choices[index]
	var options: Array[String] = []
	for choice: Dictionary in choices:
		options.append(str(choice.kind) + ":" + str(choice.id))
	var decision: Dictionary = {"time": snappedf(_model.elapsed, 0.01),
		"level": _model.level, "offered": options, "index": index,
		"kind": str(selected.kind), "id": str(selected.id), "health": _model.health}
	_decisions.append(decision)
	_event("upgrade", decision)
	_app.call("_on_command_requested", "upgrade", str(index))


func _choice_score(choice: Dictionary) -> float:
	var kind: String = str(choice.kind)
	var id: String = str(choice.id)
	if kind == "awaken":
		return 1000.0
	if kind == "restore":
		return 950.0 if _model.health < _model.max_health() * 0.6 else 50.0
	if kind == "wick" and id == "hearth" and _model.rank("hearth") == 0:
		return 880.0 if _model.health < _model.max_health() * 0.65 else 480.0
	if kind == "art":
		if _model.arts.has(id):
			return 650.0 + _model.arts[id] * 30.0 + (60.0 if id == "firefly" else 0.0)
		var preference: Array[String] = ["pulse", "prism", "orbit", "thorn", "dandelion"]
		var rank: int = preference.find(id)
		return 450.0 - rank * 8.0 if rank >= 0 else 390.0
	if kind == "wick":
		for art: Dictionary in _model.content.arts:
			if str(art.wick) == id and _model.arts.has(str(art.id)) \
				and _model.rank(id) == 0:
				return 700.0 + _model.arts[str(art.id)] * 15.0
		return 340.0 if id in ["glass", "ribbon", "bell", "bottle", "hearth"] else 240.0
	if kind == "lens":
		return 360.0 if id == "wide" else 250.0
	return 0.0


func _observe() -> void:
	if _model.boss_spawned and not _saw_boss:
		_saw_boss = true
		_event("boss_spawned", {"time": _model.elapsed, "health": _model.health,
			"level": _model.level, "loops": _model.loops})
	if _model.bosses_defeated > _last_boss_count:
		_last_boss_count = _model.bosses_defeated
		_event("boss_defeated", {"time": _model.elapsed, "count": _last_boss_count})
	if _model.elapsed < _next_observation:
		return
	_next_observation = _model.elapsed + 15.0
	var observation: Dictionary = {"time": snappedf(_model.elapsed, 0.01),
		"health": snappedf(_model.health, 0.1), "fuel": snappedf(_model.fuel, 0.1),
		"dawn": snappedf(_model.dawn, 0.001), "level": _model.level,
		"kills": _model.kills, "loops": _model.loops, "enemies": _world.enemies.size(),
		"bloom": snappedf(_world.field.ratio(), 0.001), "boss_hp": _world.boss_hp}
	var now: int = Time.get_ticks_usec()
	var telemetry: Dictionary = _observation.snapshot(now, _model.elapsed)
	var boss_id: int = int(telemetry.boss_instance_id)
	var boss_position: Vector2 = _world.boss.position if boss_id != 0 else Vector2.ZERO
	var positions: Array[Vector2] = []
	for enemy: Variant in _world.enemies:
		if enemy.alive:
			positions.append(enemy.position)
	telemetry.merge(_observation.describe_targets(_world.hero.position, positions,
		_world.effective_radius(), boss_id, boss_position))
	var input_vector: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_up", &"move_down")
	telemetry["movement_input"] = [input_vector.x, input_vector.y]
	telemetry["circle_center"] = [_center.x, _center.y]
	telemetry["hero_collision_blocked_now"] = _world.hero.mover.blocked
	var wall_normal: Vector2 = _world.hero.mover.wall_normal
	telemetry["hero_wall_normal"] = [wall_normal.x, wall_normal.y]
	telemetry["driver_wall_seconds"] = float(now - _started_usec) / 1000000.0
	telemetry["arts"] = _model.arts.duplicate()
	telemetry["wicks"] = _model.wicks.duplicate()
	if boss_id != 0:
		telemetry["boss_base_speed"] = _world.boss.data.get("speed", 60.0)
		telemetry["boss_slow_factor"] = _world.boss.slow_factor
		telemetry["boss_root_left"] = _world.boss.root_left
		telemetry["boss_collision_blocked_now"] = _world.boss.mover.blocked
	observation["telemetry"] = telemetry
	_observations.append(observation)
	_event("progress", observation)


func _event(kind: String, values: Dictionary) -> void:
	var record: Dictionary = values.duplicate()
	record["event"] = kind
	print("NIGHT_PLAYTEST_EVENT " + JSON.stringify(record))


func _finish(reason: String, completed: bool) -> void:
	if _finished:
		return
	_finished = true
	_release_movement()
	if process_frame.is_connected(_drive):
		process_frame.disconnect(_drive)
	var report: Dictionary = {"completed": completed, "reason": reason, "seed": _seed,
		"hero": str(_model.character.id), "map": _model.map_id, "depth": _model.depth,
		"unlock_fixture": _unlock_fixture, "profile_changes": _profile_changes,
		"fixture_is_earned_progress": false, "initial_state": _initial_state,
		"victory": reason == "victory", "time": snappedf(_model.elapsed, 0.01),
		"health": _model.health, "fuel": _model.fuel, "dawn": _model.dawn,
		"kills": _model.kills, "loops": _model.loops, "level": _model.level,
		"arts": _model.arts.duplicate(), "wicks": _model.wicks.duplicate(),
		"awakened": _model.awakened.keys(), "bosses_defeated": _model.bosses_defeated,
		"boss_seen": _saw_boss, "boss_hp": _world.boss_hp,
		"max_bloom": _model.max_bloom, "revives": _model.revives,
		"active_uses": _active_uses, "ultimate_uses": _ultimate_uses,
		"max_enemies": _max_enemies, "sample_frames": _frame_count,
		"mean_frame_ms": _frame_total_ms / maxi(1, _frame_count),
		"max_frame_ms": _frame_max_ms, "performance_mode": "headless_fixed_fps_60",
		"wall_seconds": float(Time.get_ticks_usec() - _started_usec) / 1000000.0,
		"strategy": "small_circle_with_near_enemy_avoidance", "circle_radius": _radius,
		"decisions": _decisions, "observations": _observations}
	if completed:
		# Decline the offered revive and finish through the actual settlement path.
		_app.call("_on_command_requested", "return", "")
		report["settled"] = _model.settled
		report["returned_to_menu"] = str(_app.get("page")) == "menu"
	print("NIGHT_PLAYTEST_RESULT " + JSON.stringify(report))
	_model = null
	_world = null
	# Exercise the production exit path, including its bounded audio-thread drain.
	await _app.call("_request_quit")
	_app = null
	if not completed:
		quit(2)
