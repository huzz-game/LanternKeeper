extends SceneTree
## Actual production-baseline/corrected-candidate lifecycle and raster checks; not performance.

var app: Node
var output: String
var rows: Array[Dictionary] = []
var mover_config: Dictionary = {}


func _initialize() -> void:
	output = OS.get_environment("LANTERN_SHADOW_PROBE_OUT")
	call_deferred("_run")


func _run() -> void:
	await _exercise()
	await app.call("_request_quit")
	app = null


func _exercise() -> void:
	root.get_node("Settings").first_night_guidance = false
	var scene: PackedScene = load(str(ProjectSettings.get_setting("application/run/main_scene")))
	app = scene.instantiate()
	root.add_child(app)
	app.pause_on_focus_loss = false
	await process_frame
	var world: Node = app.world
	var batch: Node = world.get_node_or_null("ShadowBatches")
	if batch != null:
		batch.audit_contract()
		assert(batch.contract_reason.is_empty(), batch.contract_reason)
	var initial_ids: Array[int] = _ids(world._enemy_pool)
	assert(initial_ids.size() == 184)
	var first_enemy: Node = world._enemy_pool.get_child(0)
	var mover: Node = first_enemy.mover
	var shadow: Polygon2D = first_enemy.shadow
	mover_config = {"collision_layer": mover.collision_layer,
		"collision_mask": mover.collision_mask, "motion_mode": mover.motion_mode,
		"disable_mode": mover.disable_mode, "shape_class": mover.footprint.shape.get_class(),
		"shape_radius": mover.footprint.shape.radius, "shadow_points": shadow.polygon,
		"shadow_color": shadow.color, "shadow_z": shadow.z_index,
		"shadow_relative": shadow.z_as_relative}

	for cycle: int in range(10):
		app.start_run(1118 + cycle)
		world.set_physics_process(false)
		world.hero.camera.position_smoothing_enabled = false
		world.hero.camera.reset_smoothing()
		for index: int in range(180):
			var enemy: Node = world.spawn_enemy([0, 1, 3, 4][index % 4])
			assert(enemy != null)
			enemy.position = Vector2((index % 18 - 8.5) * 35.0,
				(floori(float(index) / 18.0) - 4.5) * 30.0)
		for frame: int in range(3):
			await process_frame
		if batch != null:
			batch.sync()
		assert(_ids(world._enemy_pool) == initial_ids)
		assert(world._enemy_pool.in_use_count() == 180)
		if batch != null:
			assert(batch.counts[0] + batch.counts[1] + batch.counts[2] == 180)
		rows.append({"cycle": cycle, "phase": "active", "world_id": world.get_instance_id(),
			"pool_ids": _ids(world._enemy_pool),
			"instantiated": world._enemy_pool.get_child_count(),
			"active": world._enemy_pool.in_use_count(),
			"counts": batch.counts if batch != null else [],
			"contract": batch.contract_reason if batch != null else ""})
		if cycle == 0 or cycle == 9:
			app.process_mode = Node.PROCESS_MODE_DISABLED
			for mode: String in ["reference", "candidate"]:
				if batch != null:
					batch.enabled = mode == "candidate"
				if batch != null:
					batch.sync()
				for frame: int in range(3):
					await process_frame
				await RenderingServer.frame_post_draw
				var screenshot: Image = root.get_texture().get_image()
				assert(screenshot.save_png(output + "/world_cycle_%d_%s.png" % [cycle, mode]) == OK)
			app.process_mode = Node.PROCESS_MODE_ALWAYS
		app._show_menu()
		for frame: int in range(3):
			await process_frame
		if batch != null:
			batch.sync()
		assert(_ids(world._enemy_pool) == initial_ids)
		assert(world._enemy_pool.in_use_count() == 0)
		if batch != null:
			assert(batch.counts == PackedInt32Array([0, 0, 0]))
		rows.append({"cycle": cycle, "phase": "menu", "world_id": world.get_instance_id(),
			"pool_ids": _ids(world._enemy_pool),
			"instantiated": world._enemy_pool.get_child_count(),
			"active": world._enemy_pool.in_use_count(),
			"counts": batch.counts if batch != null else []})
	var file: FileAccess = FileAccess.open(output + "/lifecycle.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"rows": rows,
		"scope": "Ten actual start_run / _show_menu cycles, same 184 resident pooled nodes",
		"mover_config": mover_config,
		"engine": Engine.get_version_info(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name()}, "\t"))
	file.close()


func _ids(pool: ObjectPool) -> Array[int]:
	var ids: Array[int] = []
	for child: Node in pool.get_children():
		ids.append(child.get_instance_id())
	return ids
