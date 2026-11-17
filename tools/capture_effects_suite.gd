extends SceneTree
## Isolated real-render VFX fixtures. Run with --fixed-fps 60 --resolution 1280x720.
## Controlled combat states, not naturally earned upgrades or a full-run completion.

var world: Node
var model: RefCounted
var evidence: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/reports/effects")
	world = load("res://game/night/night_world.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	var ids: Array[String] = ["firefly", "orbit", "pulse", "star", "prism",
		"thorn", "lantern", "dandelion"]
	var frames: Array[int] = [55, 45, 8, 18, 5, 6, 10, 40]
	for index: int in range(ids.size()):
		var id: String = ids[index]
		await _setup("ah_ying")
		model.arts[id] = 5
		model.awakened[id] = true
		if id == "lantern":
			for enemy: Node in world.enemies:
				enemy.position *= 1.6
			for lamp: int in range(3):
				world.hero.position = Vector2((lamp - 1) * 125.0, 30.0)
				world.cooldowns[id] = 0.0
				world._tick_weapons(0.0, world.effective_radius())
			world.hero.position = Vector2.ZERO
		await _advance(frames[index])
		await _capture("awakening_" + id)
	for hero: String in ["ah_ying", "hua_ling", "tong_hu", "xing_chuan"]:
		await _setup(hero)
		model.charge = 300.0
		world.use_ultimate()
		await _advance(30 if hero != "xing_chuan" else 75)
		await _capture("ultimate_" + hero)
	var file: FileAccess = FileAccess.open("res://build/reports/effects/manifest.json",
		FileAccess.WRITE)
	file.store_string(JSON.stringify({"kind": "controlled_real_engine_vfx_fixtures",
		"seed": 1117, "fixed_fps": 60, "captures": evidence,
		"user_data_dir": OS.get_user_data_dir()}, "\t"))
	file.close()
	print("EFFECTS_CAPTURE " + JSON.stringify({"captures": evidence.size()}))
	world.stop()
	world.queue_free()
	model = null
	await process_frame
	world = null
	quit()


func _setup(hero: String) -> void:
	model = load("res://core/data/night_session.gd").new()
	model.setup(load("res://core/data/night_content.tres"), hero, {}, 1117)
	model.arts.clear()
	world.start(model)
	await process_frame
	world._spawn_left = 1000.0
	world._invulnerable_left = 1000.0
	world.hero.camera.position_smoothing_enabled = false
	world.field.illuminate(Vector2.ZERO, 220.0, 4.0)
	world.field.tick(1.0)
	for index: int in range(18):
		var enemy: Node = world.spawn_enemy(0)
		enemy.position = Vector2.from_angle(index * TAU / 18.0) \
			* (135.0 if index % 2 == 0 else 260.0)
		enemy.hp = 100000.0
		enemy.maximum_hp = enemy.hp
		enemy.tick(0.3, enemy.position, enemy.position.length() < 200.0, false)
	world.hero.step(0.0, 0.0, 1000.0, world.effective_radius())
	world.hero.camera.reset_smoothing()


func _advance(frames: int) -> void:
	for index: int in range(frames):
		world._physics_process(1.0 / 60.0)
		await process_frame


func _capture(label: String) -> void:
	assert(world.running and world.visible, "Effects capture requires a running visible world")
	assert(model.pending_levels == 0, "Effects capture must not be an upgrade screen")
	assert(world.field.z_index < world.z_index, "Flowers must render beneath world effects")
	var visible_shots: int = 0
	for shot: Node in world.shots:
		assert(shot.is_visible_in_tree() and shot.art.is_visible_in_tree())
		assert(shot.art.scale.length() > 0.001)
		var screen_position: Vector2 = shot.get_global_transform_with_canvas().origin
		if Rect2(Vector2.ZERO, Vector2(root.size)).has_point(screen_position):
			visible_shots += 1
	if not world.shots.is_empty():
		assert(float(visible_shots) / world.shots.size() >= 0.5,
			"Most active projectiles must be inside the effects viewport")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/reports/effects/" + label + ".png")
	evidence.append({"file": label + ".png", "elapsed": model.elapsed,
		"hero": model.character.id, "arts": model.arts.duplicate(),
		"awakened": model.awakened.duplicate(), "active_enemies": world.enemies.size(),
		"shots": world.shots.size(), "visible_shots": visible_shots,
		"summons": world.summons.size(), "world_running": world.running,
		"flowers": world.field.flower_count})
