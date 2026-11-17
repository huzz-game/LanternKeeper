extends SceneTree
## Isolated ground-only render check, not reference-fidelity evidence.
## A known 80 world-unit camera pan is 92 pixels at the fixture's 1.15 zoom.

var output: String = "res://docs/reviews/2026_11_17_ground_cover"


func _initialize() -> void:
	if not OS.get_environment("LANTERN_WORLD_CAPTURE_OUT").is_empty():
		output = OS.get_environment("LANTERN_WORLD_CAPTURE_OUT")
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")


func _run() -> void:
	var scene: PackedScene = load("res://game/night/night_world.tscn")
	var world: Node = scene.instantiate()
	scene = null
	root.add_child(world)
	var session: RefCounted = load("res://core/data/night_session.gd").new()
	session.setup(load("res://core/data/night_content.tres"), "ah_ying", {}, 1117)
	world.start(session)
	world.set_physics_process(false)
	world.hero.hide()
	world.get_node("MeadowScenery").hide()
	world.get_node("Lamps").hide()
	world.hero.camera.position_smoothing_enabled = false
	world.hero.camera.reset_smoothing()
	world.field.illuminate(Vector2(-100, 40), 180.0, 4.0)
	world.field.tick(2.0)
	# Freeze swaying mature flowers: this check isolates spatial stability, not animation.
	world.field._process(0.0)
	world.field.set_process(false)
	var initial: Image = await _capture("scroll_initial")
	world.hero.camera.position.x += 80.0
	world.hero.camera.reset_smoothing()
	var panned: Image = await _capture("scroll_panned")
	world.hero.camera.position.x -= 80.0
	world.hero.camera.reset_smoothing()
	var returned: Image = await _capture("scroll_returned")
	var maximum_pan_error: float = 0.0
	var maximum_return_error: float = 0.0
	for y: int in range(80, 640):
		for x: int in range(160, 1120):
			var before: Color = initial.get_pixel(x, y)
			var after_pan: Color = panned.get_pixel(x - 92, y)
			var after_return: Color = returned.get_pixel(x, y)
			maximum_pan_error = maxf(maximum_pan_error, _difference(before, after_pan))
			maximum_return_error = maxf(maximum_return_error, _difference(before, after_return))
	var report: Dictionary = {"kind": "isolated_ground_scroll_stability",
		"world_pan": 80.0, "expected_pixel_shift": 92, "checked_rect": [160, 80, 960, 560],
		"maximum_pan_channel_error_255": maximum_pan_error * 255.0,
		"maximum_return_channel_error_255": maximum_return_error * 255.0,
		"ok": maximum_pan_error <= 2.0 / 255.0 and maximum_return_error <= 1.0 / 255.0,
		"note": "Known camera transform tested explicitly; no target reference is registered or masked."}
	var file: FileAccess = FileAccess.open(output + "/scroll_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	world.stop()
	world.queue_free()
	session = null
	await process_frame
	world = null
	quit(0 if bool(report.ok) else 1)


func _capture(label: String) -> Image:
	for frame: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	frame.save_png(output + "/" + label + ".png")
	return frame


func _difference(first: Color, second: Color) -> float:
	return maxf(absf(first.r - second.r), maxf(absf(first.g - second.g), absf(first.b - second.b)))
