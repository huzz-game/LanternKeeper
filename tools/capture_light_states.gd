extends SceneTree
## Controlled light/foliage regression views across both maps and fuel states.

var world: Node
var model: RefCounted
var evidence: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/reports/light_states")
	world = load("res://game/night/night_world.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	for map_id: String in ["meadow", "crystal"]:
		for fuel: float in [0.0, 0.25, 1.0]:
			await _case(map_id, fuel, false, false)
		await _case(map_id, 1.0, true, false)
	await _case("meadow", 1.0, false, true)
	var file: FileAccess = FileAccess.open("res://build/reports/light_states/manifest.json",
		FileAccess.WRITE)
	file.store_string(JSON.stringify({"seed": 1117, "kind": "controlled_light_regression",
		"user_data_dir": OS.get_user_data_dir(), "cases": evidence}, "\t"))
	file.close()
	print("LIGHT_STATES " + JSON.stringify({"cases": evidence.size()}))
	world.stop()
	world.queue_free()
	model = null
	await process_frame
	world = null
	quit()


func _case(map_id: String, fuel: float, sun: bool, full_field: bool) -> void:
	model = load("res://core/data/night_session.gd").new()
	model.setup(load("res://core/data/night_content.tres"), "ah_ying", {}, 1117)
	model.map_id = map_id
	model.arts.clear()
	model.fuel = model.max_fuel() * fuel
	world.start(model)
	await process_frame
	world._spawn_left = 1000.0
	world._invulnerable_left = 1000.0
	world.hero.camera.position_smoothing_enabled = false
	world.field.illuminate(Vector2(-180, 40), 160.0, 4.0)
	if full_field:
		world.field.illuminate(Vector2.ZERO, 850.0, 4.0)
	if sun:
		model.charge = 300.0
		world.use_ultimate()
	for frame: int in range(90):
		model.fuel = model.max_fuel() * fuel
		world.hero.position = Vector2(-180.0 * (1.0 - minf(1.0, frame / 60.0)), 0.0)
		world._physics_process(1.0 / 60.0)
		await process_frame
	assert(world.running)
	assert(world.field.cave == (map_id == "crystal"))
	assert(absf(world.field.light_radius - world.effective_radius()) < 1.0)
	assert(absf(world.hero._light_radius - world.effective_radius()) < 1.0)
	var label: String = "%s_fuel_%d" % [map_id, roundi(fuel * 100.0)]
	if sun:
		label += "_sun"
	if full_field:
		label += "_full_field"
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/reports/light_states/" + label + ".png")
	evidence.append({"file": label + ".png", "map": map_id,
		"fuel_fraction": model.fuel / model.max_fuel(), "sun": sun,
		"gameplay_radius": world.effective_radius(), "visual_radius": world.hero._light_radius,
		"field_radius": world.field.light_radius, "flowers": world.field.flower_count})
