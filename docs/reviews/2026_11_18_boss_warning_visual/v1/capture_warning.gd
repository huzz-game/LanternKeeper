extends SceneTree
## Actual production drawing in controlled worlds; no drawing method is overridden.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")

var _output: String = ""
var _captures: Array[Dictionary] = []


func _initialize() -> void:
	_output = OS.get_environment("LANTERN_BOSS_VISUAL_OUT")
	assert(not _output.is_empty())
	DirAccess.make_dir_recursive_absolute(_output)
	_run.call_deferred()


func _run() -> void:
	await _capture_case("boundary", "res://game/night/night_world.tscn", Vector2(900, 0))
	await _capture_case("obstacle",
		"res://tools/tests/boss_coverage_candidate/obstacle_world.tscn", Vector2.ZERO)
	var file: FileAccess = FileAccess.open(_output.path_join("capture_manifest.json"),
		FileAccess.WRITE)
	file.store_string(JSON.stringify({"resolution": [root.size.x, root.size.y],
		"captures": _captures, "seed": 8821, "depth": 8,
		"user_data_dir": OS.get_user_data_dir(),
		"scope": "Controlled actual NightWorld drawing, not natural play"}, "\t"))
	file.close()
	var drained: bool = await root.get_node("AudioManager").shutdown()
	print("BOSS_VISUAL_AUDIO_DRAINED " + str(drained))
	assert(drained)
	quit(0)


func _capture_case(label: String, path: String, hero_position: Vector2) -> void:
	var packed: PackedScene = load(path) as PackedScene
	var world: NightWorld = packed.instantiate() as NightWorld
	root.add_child(world)
	world.set_physics_process(false)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 8821)
	model.depth = 8
	world.start(model)
	world.hero.position = hero_position
	world.hero.camera.position_smoothing_enabled = false
	world.hero.camera.reset_smoothing()
	world.field.view_center = hero_position
	world.field.light_position = hero_position
	world.field.light_radius = world.effective_radius()
	world._scenery.light_position = hero_position
	world.hero.step(0.0, 0.0, 990.0, world.effective_radius())
	await physics_frame
	var eye: ShadowEnemy = world.spawn_enemy(6, true)
	assert(eye != null)
	assert(world._place_enemy(eye, hero_position + Vector2(-180, -90)))
	eye.hp = eye.maximum_hp * 0.2
	eye.behavior_left = 0.0
	world._tick_boss_cast(eye, 0.0)
	var points: PackedVector2Array = eye.boss_ring_positions.duplicate()
	var kinds: PackedInt32Array = eye.boss_ring_kinds.duplicate()
	assert(points.size() == 6)
	world._tick_boss_cast(eye, 0.5)
	assert(world.enemies.size() == 1)
	await _capture(world, eye, points, kinds, label + "_warning_050", 0.5)
	world._tick_boss_cast(eye, 0.501)
	assert(world.enemies.size() == 7)
	await _capture(world, eye, points, kinds, label + "_spawn_1001", 1.001)
	world.stop()
	world.queue_free()
	await process_frame
	await process_frame


func _capture(world: NightWorld, eye: ShadowEnemy, points: PackedVector2Array,
		kinds: PackedInt32Array, label: String, cast_seconds: float) -> void:
	world.queue_redraw()
	for frame: int in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var frame_image: Image = root.get_texture().get_image()
	assert(frame_image.get_size() == Vector2i(1280, 720))
	assert(frame_image.save_png(_output.path_join(label + ".png")) == OK)
	var transform: Transform2D = world.get_global_transform_with_canvas()
	var slots: Array[Dictionary] = []
	for index: int in range(points.size()):
		var screen: Vector2 = transform * points[index]
		slots.append({"kind": kinds[index], "world": [points[index].x, points[index].y],
			"screen": [screen.x, screen.y]})
	var spawned: Array[Dictionary] = []
	for enemy: ShadowEnemy in world.enemies:
		if enemy == eye:
			continue
		var foot: Vector2 = enemy.get_global_transform_with_canvas().origin
		spawned.append({"kind": str(enemy.data.id),
			"world": [enemy.position.x, enemy.position.y], "screen": [foot.x, foot.y]})
	var camera: Camera2D = world.hero.camera
	_captures.append({"file": label + ".png", "cast_seconds": cast_seconds,
		"windup_left": eye.boss_windup_left, "enemy_count": world.enemies.size(),
		"planned_slots": slots, "spawned_feet": spawned,
		"camera_global": [camera.global_position.x, camera.global_position.y],
		"camera_zoom": [camera.zoom.x, camera.zoom.y],
		"world_to_canvas": [transform.x.x, transform.x.y, transform.y.x, transform.y.y,
			transform.origin.x, transform.origin.y],
		"warning_colors": {"worm": [0.78, 1.0, 0.48], "round": [1.0, 0.78, 0.34]},
		"warning_radius_world": 24.0, "source_scene": world.scene_file_path,
		"draw_override": false})
	print("BOSS_VISUAL_CAPTURE " + label)
