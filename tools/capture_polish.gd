extends SceneTree
## Deterministic in-engine fixtures for art acceptance, not concept renders.

var app: Node
var world: Node
var model: RefCounted


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	app = load("res://game/night/lantern_keeper.tscn").instantiate()
	root.add_child(app)
	app.pause_on_focus_loss = false
	app.start_run(1117)
	world = app.world
	world.set_physics_process(false)
	model = app.session
	model.arts.assign({"firefly": 3, "orbit": 3, "prism": 3, "star": 3})
	model.health = 1000.0
	world._invulnerable_left = 1000.0
	for i: int in range(18):
		var enemy: Node = world.spawn_enemy(i % 3)
		enemy.position = Vector2.from_angle(i * TAU / 18.0) * (160.0 if i % 2 else 350.0)
		enemy.hp = 10000.0
	for i: int in range(180):
		world.hero.position = Vector2(-230.0 + i * 1.6, sin(i * 0.02) * 75.0)
		world._physics_process(1.0 / 60.0)
		await process_frame
	await _capture("combat_polished")
	world.trail.reset()
	for i: int in range(220):
		world.hero.position = Vector2.from_angle(i * TAU / 210.0) * 105.0
		world._physics_process(1.0 / 60.0)
		await process_frame
	await _capture("loop_polished")
	model.awakened.assign({"firefly": true, "orbit": true, "prism": true, "star": true})
	for key: String in model.arts:
		model.arts[key] = 5
	model.charge = 300.0
	world.use_ultimate()
	for i: int in range(45):
		world._physics_process(1.0 / 60.0)
		await process_frame
	await _capture("awakening_polished")
	model.pending_levels = 1
	app._on_choices_requested()
	for i: int in range(35):
		await process_frame
	await _capture("upgrade_polished")
	app._show_result(true, false)
	for i: int in range(15):
		await process_frame
	await _capture("result_polished")
	var map_image: Image = app.ui.flower_map.snapshot()
	map_image.save_png("res://build/reports/flower_map_polished.png")
	print("POLISH_CAPTURE " + JSON.stringify({"loops": model.loops,
		"flowers": world.field.flower_count, "screenshots": 5}))
	world.stop()
	paused = false
	app.queue_free()
	model = null
	await process_frame
	app = null
	world = null
	quit()


func _capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	frame.save_png("res://build/reports/" + label + ".png")
