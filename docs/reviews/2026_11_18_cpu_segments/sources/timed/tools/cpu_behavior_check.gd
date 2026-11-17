extends SceneTree

const CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")
## Real rendered wall-frame measurements. No fixed FPS, time scaling, or headless samples.
## Custom gameplay scripts load after autoload registration, avoiding CLI bootstrap errors.

const MOVE_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down"]

var _segment_usec: Array[PackedInt64Array] = []
var _segment_calls: Array[PackedInt64Array] = []
var _physics_frames: PackedInt64Array = PackedInt64Array()
var _initial_enemy_pool_indices: Array[int] = []
var _app: Node
var _world: Node
var _options: Dictionary = {}
var _frames: PackedFloat64Array = PackedFloat64Array()
var _draw_calls: PackedFloat64Array = PackedFloat64Array()
var _objects: PackedFloat64Array = PackedFloat64Array()
var _render_cpu: PackedFloat64Array = PackedFloat64Array()
var _render_gpu: PackedFloat64Array = PackedFloat64Array()
var _probe_cost: PackedFloat64Array = PackedFloat64Array()
var _population: Array[Dictionary] = []
var _failures: Array[String] = []
var _upgrade_choices: int = 0
var _last_population_usec: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var decoded: Variant = JSON.parse_string(args[0]) if not args.is_empty() else null
	if not decoded is Dictionary:
		push_error("Rendered probe requires a JSON options object from its Python wrapper")
		quit(2)
		return
	_options = decoded as Dictionary
	CPU_PROBE.configure(bool(_options.get("cpu_timed", true)))
	if false:
		push_error("Headless and fixed-FPS execution are invalid for this rendered probe")
		quit(2)
		return
	Engine.max_fps = 0
	Engine.time_scale = 1.0
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(1280, 720)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_app = load("res://game/night/lantern_keeper.tscn").instantiate()
	root.add_child(_app)
	_app.pause_on_focus_loss = false
	_app.start_run(int(_options.get("seed", 1117)))
	_world = _app.world
	var stress: bool = str(_options.get("case", "normal_new_game")) == "stress_180_fixture"
	if stress:
		_setup_stress()
	_initial_enemy_pool_indices = _active_enemy_pool_indices()
	await _behavior_check()
	return


func _setup_stress() -> void:
	var model: RefCounted = _app.session
	model.arts.clear()
	for id: String in ["firefly", "orbit", "prism", "pulse"]:
		model.arts[id] = 5
		model.awakened[id] = true
	for id: String in ["long_wick", "glass", "bell", "ribbon"]:
		model.wicks[id] = 5
	_world._invulnerable_left = 1000000.0
	_world._spawn_left = 1000000.0
	for index: int in range(180):
		var enemy: Node = _world.spawn_enemy(index % 5)
		if enemy == null:
			_failures.append("Could not construct all 180 stress-fixture enemies")
			break
		enemy.position = Vector2.from_angle(index * TAU / 180.0) * (160.0 + index % 4 * 30.0)
		enemy.maximum_hp = 1000000000.0
		enemy.hp = enemy.maximum_hp
		# Moths self-destruct on contact regardless of HP; use rounds in those slots.
		if str(enemy.data.id) == "moth":
			_world._remove_enemy(enemy)
			enemy = _world.spawn_enemy(0)
			enemy.position = Vector2.from_angle(index * TAU / 180.0) * 220.0
			enemy.maximum_hp = 1000000000.0
			enemy.hp = enemy.maximum_hp


func _drive() -> void:
	while _app.page == "upgrade":
		_app._on_command_requested("upgrade", "0")
		_upgrade_choices += 1
		if _upgrade_choices > 200:
			_failures.append("Unexpected upgrade loop")
			return
	if _app.page != "hud":
		_failures.append("Run left gameplay during sampling: " + str(_app.page))
		return
	var angle: float = _world.hero.position.angle() + 0.23
	var direction: Vector2 = _world.hero.position.direction_to(Vector2.from_angle(angle) * 105.0)
	_set_action(&"move_left", maxf(0.0, -direction.x))
	_set_action(&"move_right", maxf(0.0, direction.x))
	_set_action(&"move_up", maxf(0.0, -direction.y))
	_set_action(&"move_down", maxf(0.0, direction.y))
	var cost: float = _app.session.content.active_costs[str(_app.session.character.id)]
	if _world.active_left <= 0.0 and _app.session.fuel >= cost:
		_app._on_command_requested("active", "")
	if _app.session.charge >= _app.session.content.ultimate_charge:
		_app._on_command_requested("ultimate", "")


func _sample_population(seconds: float) -> void:
	var visible_enemies: int = 0
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(root.size))
	for enemy: Node in _world.enemies:
		if not enemy.alive or not enemy.is_visible_in_tree():
			continue
		var sprite: Sprite2D = enemy.sprite as Sprite2D
		var transform: Transform2D = sprite.get_global_transform_with_canvas()
		if screen.intersects(transform * sprite.get_rect()):
			visible_enemies += 1
	_population.append({"seconds": seconds, "active_enemies": _world.enemies.size(),
		"visible_enemies": visible_enemies,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphan_nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"active_physics_2d_objects": Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS),
		"physics_2d_collision_pairs": Performance.get_monitor(Performance.PHYSICS_2D_COLLISION_PAIRS),
		"physics_2d_islands": Performance.get_monitor(Performance.PHYSICS_2D_ISLAND_COUNT),
		"shots": _world.shots.size(), "bloom_ratio": _world.field.ratio(),
		"instantiated_enemies": _world.get_node("EnemyPool").get_child_count(),
		"first_enemy_index": _world.get_node("EnemyPool").get_child(0).get_index(),
		"first_active_enemy_pool_index": _world.enemies[0].get_index(),
		"active_enemy_pool_indices": _active_enemy_pool_indices(),
		"process_rolling_max_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"physics_rolling_max_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0})
	if str(_options.get("case")) == "stress_180_fixture" and _world.enemies.size() != 180:
		_failures.append("Stress population drifted away from 180; reject this fixture run")


func _set_action(action: StringName, strength: float) -> void:
	if strength > 0.001:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_input() -> void:
	for action: StringName in MOVE_ACTIONS:
		Input.action_release(action)


func _summary(values: PackedFloat64Array) -> Dictionary:
	if values.is_empty():
		return {"count": 0}
	var sorted: PackedFloat64Array = values.duplicate()
	sorted.sort()
	var total: float = 0.0
	for value: float in values:
		total += value
	return {"count": sorted.size(), "min": sorted[0], "max": sorted[-1],
		"mean": total / sorted.size(), "p50": _percentile(sorted, 0.5),
		"p95": _percentile(sorted, 0.95), "p99": _percentile(sorted, 0.99),
		"percentile_method": "nearest_rank"}


func _percentile(sorted: PackedFloat64Array, quantile: float) -> float:
	return sorted[clampi(ceili(sorted.size() * quantile) - 1, 0, sorted.size() - 1)]


func _render_summary(values: PackedFloat64Array) -> Dictionary:
	var result: Dictionary = _summary(values)
	result["available"] = float(result.get("max", 0.0)) > 0.0
	result["note"] = "Zero-only samples mean unsupported or unavailable; not zero render cost"
	return result


func _active_enemy_pool_indices() -> Array[int]:
	var indices: Array[int] = []
	for enemy: Node in _world.enemies:
		indices.append(enemy.get_index())
	return indices

func _behavior_check() -> void:
	var states: Array[Dictionary] = []
	for frame: int in range(600):
		await physics_frame
		await process_frame
		_drive()
		if frame in [119, 359, 599]:
			var enemies: Array = []
			for enemy: Node in _world.enemies:
				enemies.append([str(enemy.data.id), enemy.position, enemy.hp, enemy.alive])
			var shots: Array = []
			for shot: Node in _world.shots:
				shots.append([shot.position, shot.life])
			states.append({"frame": frame, "enemies": enemies, "shots": shots,
				"active_enemy_pool_indices": _active_enemy_pool_indices(),
				"hero": _world.hero.position, "bloom": _world.field.ratio(),
				"elapsed": _app.session.elapsed, "health": _app.session.health,
				"fuel": _app.session.fuel, "kills": _app.session.kills,
				"level": _app.session.level, "page": _app.page})
	_release_input()
	CPU_PROBE.stop()
	var file: FileAccess = FileAccess.open(str(_options.report_path), FileAccess.WRITE)
	file.store_string(JSON.stringify({"states": states, "failures": _failures,
		"initial_active_enemy_pool_indices": _initial_enemy_pool_indices}))
	file.close()
	await _app.call("_request_quit")
