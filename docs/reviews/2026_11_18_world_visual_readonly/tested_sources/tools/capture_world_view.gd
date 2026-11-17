extends SceneTree
## Controlled actual game captures. No compositing or screenshot editing.

var app: Node
var evidence: Array[Dictionary] = []
var output: String = "res://docs/reviews/2026_11_17_world_view"


func _initialize() -> void:
	if not OS.get_environment("LANTERN_WORLD_CAPTURE_OUT").is_empty():
		output = OS.get_environment("LANTERN_WORLD_CAPTURE_OUT")
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")


func _run() -> void:
	await _capture_world()
	# Fixture-local scene/world references leave scope before production shutdown.
	await app.call("_request_quit")
	app = null


func _capture_world() -> void:
	root.get_node("Settings").first_night_guidance = false
	var scene: PackedScene = load(str(ProjectSettings.get_setting("application/run/main_scene")))
	app = scene.instantiate()
	root.add_child(app)
	app.pause_on_focus_loss = false
	app.start_run(1117)
	var world: Node = app.world
	world.set_physics_process(false)
	app.session.level = 8
	app.session.xp = 45
	app.session.dawn = 0.5
	app.session.arts.clear()
	for art: String in ["firefly", "orbit", "pulse", "prism"]:
		app.session.arts[art] = 1
	world.hero.camera.position_smoothing_enabled = false
	world.hero.camera.reset_smoothing()
	await physics_frame
	var flower_border: PackedVector2Array = PackedVector2Array([
		Vector2(-600, 30), Vector2(-400, 55), Vector2(-250, 60), Vector2(-165, -65),
		Vector2(-95, -45), Vector2(-145, 50), Vector2(-215, 100), Vector2(-240, 180),
		Vector2(-330, 250), Vector2(-400, 430), Vector2(-600, 430)])
	world.field.fill_polygon(flower_border)
	# Match 32% through real cells outside the camera, rather than overriding HUD text.
	for y: int in range(64):
		for x: int in range(64):
			if world.field.flower_count >= 1311:
				break
			var point: Vector2 = world.field.center(Vector2i(x, y))
			if absf(point.x) > 650.0 or absf(point.y) > 520.0:
				world.field.illuminate(point, 8.0, 4.0)
	world.field.tick(2.0)
	for lamp: Node in world.lamps:
		lamp.tick(1.05, lamp.position)
	world.field.light_position = Vector2.ZERO
	world.field.light_radius = world.effective_radius()
	world.hero.step(0.0, 0.0, 990.0, world.effective_radius())
	var reference_feet: Array[Vector2] = [Vector2(506, 190), Vector2(433, 235),
		Vector2(514, 295), Vector2(622, 284), Vector2(956, 292), Vector2(1034, 375),
		Vector2(1192, 264), Vector2(1327, 336), Vector2(1218, 425), Vector2(1112, 473),
		Vector2(1029, 552), Vector2(962, 612), Vector2(1144, 641), Vector2(1329, 582),
		Vector2(1101, 728), Vector2(970, 813), Vector2(832, 725), Vector2(281, 519),
		Vector2(190, 482)]
	for index: int in range(reference_feet.size()):
		var enemy: Node = world.spawn_enemy(0)
		var target: Vector2 = (reference_feet[index] - Vector2(836, 506)) / 1.5028
		world._place_enemy(enemy, target)
		enemy.tick(0.3, enemy.position, enemy.position.length() <= world.effective_radius(), false)
	await _capture("world_gameplay",
		"Controlled: seed1117, 1311/4096 flower cells, four lit lamps, fixed 19 enemy feet; guide off")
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
	manifest.store_string(JSON.stringify({"resolution": [root.size.x, root.size.y],
		"captures": evidence, "seed": 1117, "user_data_dir": OS.get_user_data_dir()}, "\t"))
	manifest.close()


func _capture(label: String, description: String) -> void:
	for frame: int in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var screenshot: Image = root.get_texture().get_image()
	assert(screenshot.save_png(output + "/" + label + ".png") == OK)
	evidence.append({"file": label + ".png", "description": description})
	print("WORLD_CAPTURE " + label)
