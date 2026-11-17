extends SceneTree
## Real rendered wall-frame measurements. No fixed FPS, time scaling, or headless samples.
## Custom gameplay scripts load after autoload registration, avoiding CLI bootstrap errors.

const MOVE_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down"]

var _app: Node
var _shadow_batch: Node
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
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_args().has("--fixed-fps"):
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
	_shadow_batch = _world.get_node_or_null("ShadowBatches")
	var stress: bool = str(_options.get("case", "normal_new_game")) == "stress_180_fixture"
	if stress:
		_setup_stress()
	var warmup: float = float(_options.get("warmup_seconds", 10.0))
	var duration: float = float(_options.get("sample_seconds", 20.0))
	var warmup_started: int = Time.get_ticks_usec()
	while (Time.get_ticks_usec() - warmup_started) / 1000000.0 < warmup:
		await process_frame
		_drive()
		if not _failures.is_empty():
			break
	var sample_started: int = Time.get_ticks_usec()
	var previous: int = sample_started
	while _failures.is_empty() and (Time.get_ticks_usec() - sample_started) / 1000000.0 < duration:
		await process_frame
		var now: int = Time.get_ticks_usec()
		_frames.append((now - previous) / 1000.0)
		previous = now
		_draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_objects.append(Performance.get_monitor(Performance.OBJECT_COUNT))
		_render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(
			root.get_viewport_rid()))
		_render_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(
			root.get_viewport_rid()))
		if now - _last_population_usec >= 250000:
			_sample_population((now - sample_started) / 1000000.0)
			_last_population_usec = now
		_drive()
		_probe_cost.append((Time.get_ticks_usec() - now) / 1000.0)
		if _frames.size() >= 200000:
			_failures.append("Sample cap exceeded; shorten the requested time window")
	var ended: int = Time.get_ticks_usec()
	_release_input()
	await RenderingServer.frame_post_draw
	var screenshot: String = str(_options.get("screenshot_path", "user://rendered_probe.png"))
	var image_error: Error = root.get_texture().get_image().save_png(screenshot)
	if image_error != OK:
		_failures.append("Rendered evidence screenshot could not be saved")
	var method: String = RenderingServer.get_current_rendering_method()
	if method != "gl_compatibility":
		_failures.append("The active renderer is not gl_compatibility")
	if root.size != Vector2i(1280, 720):
		_failures.append("The actual window is not 1280x720")
	if _frames.size() < 120:
		_failures.append("Fewer than 120 frames; percentiles have inadequate coverage")
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		_failures.append("VSync did not remain disabled")
	var report: Dictionary = {
		"ok": _failures.is_empty(), "failures": _failures, "case": _options.get("case"),
		"seed": _options.get("seed"), "artificial_fixture": stress,
		"warmup_requested_seconds": warmup,
		"warmup_actual_seconds": (sample_started - warmup_started) / 1000000.0,
		"sample_requested_seconds": duration,
		"sample_actual_seconds": (ended - sample_started) / 1000000.0,
		"sample_frames": _frames.size(), "resolution": [root.size.x, root.size.y],
		"engine": Engine.get_version_info(), "debug_build": OS.is_debug_build(),
		"feature_flags": _feature_flags(),
		"viewport": {"transparent_bg": root.transparent_bg, "use_hdr_2d": root.use_hdr_2d,
			"msaa_2d": root.msaa_2d},
		"build_context": "Standalone run using Godot editor executable; not an exported release",
		"gpu": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"renderer": method, "driver": RenderingServer.get_current_rendering_driver_name(),
		"audio_driver": AudioServer.get_driver_name(),
		"display_server": DisplayServer.get_name(), "os": OS.get_name(),
		"processor": OS.get_processor_name(), "processor_count": OS.get_processor_count(),
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps,
		"user_data_dir": OS.get_user_data_dir(), "screenshot": screenshot,
		"main_thread_frame_interval_ms": _summary(_frames),
		"draw_calls": _summary(_draw_calls), "object_count": _summary(_objects),
		"render_cpu_ms": _render_summary(_render_cpu),
		"render_gpu_ms": _render_summary(_render_gpu),
		"probe_and_input_overhead_ms": _summary(_probe_cost),
		"population_samples_4hz": _population, "upgrade_choices": _upgrade_choices,
		"end_run_state": {"elapsed": _app.session.elapsed, "level": _app.session.level,
			"health": _app.session.health, "kills": _app.session.kills, "page": _app.page},
		"method": "Monotonic time between main-thread process_frame callbacks; includes engine, "
			+ "scripts, physics and render/driver waiting. Not isolated CPU busy time.",
		"monitor_caveat": "TIME_PROCESS and TIME_PHYSICS_PROCESS are rolling one-second "
			+ "maxima, recorded only as context and never used for frame percentiles.",
		"visibility_caveat": "Enemy sprite world position and texture extent intersect viewport; "
			+ "this is a CPU visibility estimate, not an occlusion query.",
		"fixture_changes": ["180 ordinary enemies with 1e9 health", "four rank-5 awakened arts",
			"four rank-5 wicks", "player invulnerability", "ordinary spawn timer suppressed"]
			if stress else [],
		"raw": {"frame_ms": _frames, "draw_calls": _draw_calls, "objects": _objects,
			"render_cpu_ms": _render_cpu, "render_gpu_ms": _render_gpu, "probe_ms": _probe_cost}}
	var file: FileAccess = FileAccess.open(str(_options.report_path), FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(report)):
		push_error("Could not write rendered probe report")
		quit(2)
		return
	file.close()
	print("RENDERED_NIGHT_RESULT ", JSON.stringify({"ok": report.ok,
		"case": report.case, "frames": _frames.size(), "path": _options.report_path}))
	_world = null
	# Sampling has ended. Use the production shutdown so the audio thread drains
	# before exit; a raw quit can leave active BGM playback referenced at shutdown.
	await _app.call("_request_quit")
	_app = null
	if not report.ok:
		quit(1)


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
	var original_shadows: int = 0
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(root.size))
	for enemy: Node in _world.enemies:
		if not enemy.alive or not enemy.is_visible_in_tree():
			continue
		if enemy.shadow.visible and enemy.shadow.visibility_layer != 0:
			original_shadows += 1
		var sprite: Sprite2D = enemy.sprite as Sprite2D
		var transform: Transform2D = sprite.get_global_transform_with_canvas()
		if screen.intersects(transform * sprite.get_rect()):
			visible_enemies += 1
	_population.append({"seconds": seconds, "active_enemies": _world.enemies.size(),
		"visible_enemies": visible_enemies,
		"original_visible_shadows": original_shadows,
		"instantiated_enemies": _world._enemy_pool.get_child_count(),
		"first_enemy_index": _world._enemy_pool.get_child(0).get_index(),
		"shadow_batch_present": _shadow_batch != null,
		"shadow_batch_enabled": _shadow_batch.enabled if _shadow_batch != null else false,
		"shadow_contract": _shadow_batch.contract_reason if _shadow_batch != null else "",
		"shadow_runtime_reason": _shadow_batch.runtime_reason if _shadow_batch != null else "",
		"shadow_processed_frames": _shadow_batch.processed_frames if _shadow_batch != null else 0,
		"shadow_batched_frames": _shadow_batch.batched_frames if _shadow_batch != null else 0,
		"shadow_fallback_frames": _shadow_batch.fallback_frames if _shadow_batch != null else 0,
		"shadow_fallback_counts": _shadow_batch.fallback_counts.duplicate()
			if _shadow_batch != null else {},
		"shadow_instances": int(_shadow_batch.counts[0] + _shadow_batch.counts[1]
			+ _shadow_batch.counts[2]) if _shadow_batch != null else -1,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphan_nodes": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"process_rolling_max_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"physics_rolling_max_ms": Performance.get_monitor(
			Performance.TIME_PHYSICS_PROCESS) * 1000.0})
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


func _feature_flags() -> Dictionary:
	var result: Dictionary = {}
	for feature: String in ["editor", "template", "debug", "release", "windows",
		"linux", "web", "gl_compatibility", "forward_plus", "mobile"]:
		result[feature] = OS.has_feature(feature)
	return result
