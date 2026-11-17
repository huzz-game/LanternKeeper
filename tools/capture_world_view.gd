extends SceneTree
## Controlled actual game captures. No compositing or screenshot editing.

var app: Node
var evidence: Array[Dictionary] = []
var output: String = "res://docs/reviews/2026_11_17_world_view"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene: PackedScene = load(str(ProjectSettings.get_setting("application/run/main_scene")))
	app = scene.instantiate()
	root.add_child(app)
	app.pause_on_focus_loss = false
	app.start_run(1117)
	var world: Node = app.world
	world.set_physics_process(false)
	app.session.level = 8
	app.session.xp = 35
	app.session.arts.clear()
	for art: String in ["firefly", "orbit", "pulse", "prism"]:
		app.session.arts[art] = 1
	world.hero.camera.position_smoothing_enabled = false
	world.hero.camera.reset_smoothing()
	await physics_frame
	for center: Vector2 in [Vector2(-310, 130), Vector2(-390, 260), Vector2(-260, 350)]:
		world.field.illuminate(center, 170.0, 4.0)
	world.field.tick(2.0)
	world.field.light_position = Vector2.ZERO
	world.field.light_radius = world.effective_radius()
	world.hero.step(0.0, 0.0, 990.0, world.effective_radius())
	for index: int in range(20):
		var enemy: Node = world.spawn_enemy(0)
		var target: Vector2 = Vector2.from_angle(index * TAU / 20.0) \
			* (230.0 if index % 3 == 0 else 340.0)
		world._place_enemy(enemy, target)
		enemy.tick(0.3, enemy.position, enemy.position.length() < 230.0, false)
	await _capture("world_gameplay", "Seed 1117; controlled flower patch and 20 enemies")
	world._enemy_pool.release_all()
	world.enemies.clear()
	# Lock camera at the object so front/back screenshots are directly comparable.
	for kind: String in ["tree", "rock"]:
		var anchor: Vector2 = Vector2(445, -60) if kind == "tree" else Vector2(-360, -40)
		for side: String in ["behind", "front"]:
			world.hero.position = anchor + Vector2(0, -75 if side == "behind" else 20)
			world.hero.camera.position = anchor - world.hero.position + Vector2(0, -85)
			world.hero.camera.reset_smoothing()
			world.field.view_center = anchor
			world.field.light_position = anchor
			world._scenery.light_position = anchor
			await _capture(kind + "_" + side, "Actual Y sort at foot anchors; no depth overrides")
	var manifest: FileAccess = FileAccess.open(output + "/capture_manifest.json", FileAccess.WRITE)
	manifest.store_string(JSON.stringify({"resolution": root.size, "captures": evidence,
		"seed": 1117, "user_data_dir": OS.get_user_data_dir()}, "\t"))
	manifest.close()
	world.stop()
	await root.get_node("AudioManager").shutdown(2.0)
	app.queue_free()
	await process_frame
	quit()


func _capture(label: String, description: String) -> void:
	for frame: int in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var screenshot: Image = root.get_texture().get_image()
	assert(screenshot.save_png(output + "/" + label + ".png") == OK)
	evidence.append({"file": label + ".png", "description": description})
	print("WORLD_CAPTURE " + label)
