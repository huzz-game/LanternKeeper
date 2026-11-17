extends SceneTree
## Deterministic mask/render regression fixture, not a natural playthrough or profiler.

var field: BloomField
var output: String
var captures: Array[Dictionary] = []
var opened: Array[int] = []


func _initialize() -> void:
	output = OS.get_environment("BLOOM_MASK_CAPTURE_OUT")
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://game/bloom/bloom_field.tscn")
	field = packed.instantiate() as BloomField
	root.add_child(field)
	packed = null
	field.set_process(false)
	field.flowers_opened.connect(_on_flowers_opened)
	await _capture("00_empty")
	field.bloom_due.fill(100.0)
	field.visual_growth[2015] = 0.37
	field.visual_growth[2080] = 1.0
	field.tick(0.0)
	await _capture("01_direct_future_due")
	field.light_position = Vector2(170.0, -80.0)
	field.light_radius = 340.0
	field._visual_clock = 2.31
	field.tick(0.0)
	await _capture("02_unchanged_mask_moving_light")
	var replacement: PackedFloat32Array = PackedFloat32Array()
	replacement.resize(field.visual_growth.size())
	for index: int in range(replacement.size()):
		replacement[index] = float(index % 11) / 10.0
	field.visual_growth = replacement
	field.tick(0.0)
	await _capture("03_replaced_growth_array")
	field.visual_growth.fill(0.0)
	field.tick(0.0)
	await _capture("04_return_to_zero")
	field.reset()
	field.fill_polygon(PackedVector2Array([
		Vector2(-270.0, -180.0), Vector2(250.0, -120.0),
		Vector2(290.0, 190.0), Vector2(-230.0, 210.0)]))
	field.tick(0.0)
	await _capture("05_polygon_waiting")
	field.tick(0.1)
	await _capture("06_polygon_wave_start")
	field.tick(0.4)
	await _capture("07_polygon_wave_growing")
	field.expand_flowers(2)
	field.tick(0.3)
	await _capture("08_expanding")
	field.erode(Vector2.ZERO, 80.0)
	field.erode_edges()
	field.tick(0.1)
	await _capture("09_eroded")
	field.illuminate(Vector2(400.0, 100.0), 180.0, 0.7)
	for step: int in range(40):
		field.tick(0.1)
	await _capture("10_decaying_partial")
	var saved_texture: ImageTexture = field._mask_texture
	field._mask_texture = null
	field.visual_growth.fill(0.37)
	field.bloom_due.fill(100.0)
	field.tick(0.0)
	await _capture("11_null_texture_pending")
	field._mask_texture = saved_texture
	saved_texture = null
	field.tick(0.0)
	await _capture("12_texture_restored")
	field.grid_width = 23
	field.cell_size = 47.0
	field.reset()
	field.illuminate(Vector2.ZERO, 260.0, 2.5)
	field.tick(0.3)
	await _capture("13_resized_meadow")
	field.cave = true
	field.reset()
	field.visual_growth.fill(0.72)
	field.bloom_due.fill(100.0)
	field.tick(0.0)
	await _capture("14_cave_reuse")
	field.view_center = Vector2(180.0, -100.0)
	field.light_position = Vector2(240.0, -170.0)
	field.light_radius = 230.0
	field._visual_clock = 4.91
	field.tick(0.0)
	await _capture("15_cave_light_and_sway")
	field.cave = false
	field.grid_width = 64
	field.cell_size = 32.0
	field.reset()
	await _capture("16_reset_reused")
	var file: FileAccess = FileAccess.open(output.path_join("captures.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(captures, "\t"))
	file.close()
	field.queue_free()
	field = null
	await process_frame
	await process_frame
	var audio: Node = root.get_node("AudioManager")
	assert(await audio.shutdown())
	quit()


func _capture(label: String) -> void:
	assert(field._mask.get_data() == field.visual_growth.to_byte_array())
	root.canvas_transform = Transform2D(0.0, Vector2(root.size) * 0.5 - field.view_center)
	field._process(0.0)
	for wait_frame: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var shot: Image = root.get_texture().get_image()
	assert(shot.save_png(output.path_join(label + ".png")) == OK)
	var mask_file: FileAccess = FileAccess.open(output.path_join(label + ".rf"), FileAccess.WRITE)
	mask_file.store_buffer(field._mask.get_data())
	mask_file.close()
	captures.append({"label": label, "size": [shot.get_width(), shot.get_height()],
		"grid_width": field.grid_width, "cell_size": field.cell_size, "cave": field.cave,
		"clock": field._clock, "visual_clock": field._visual_clock,
		"flower_count": field.flower_count, "opened": opened.duplicate(),
		"view_center": [field.view_center.x, field.view_center.y],
		"light_position": [field.light_position.x, field.light_position.y],
		"light_radius": field.light_radius,
		"progress_hex_sha256": field.progress.to_byte_array().hex_encode().sha256_text(),
		"freshness_hex_sha256": field.freshness.to_byte_array().hex_encode().sha256_text(),
		"due_hex_sha256": field.bloom_due.to_byte_array().hex_encode().sha256_text(),
		"growth_hex_sha256": field.visual_growth.to_byte_array().hex_encode().sha256_text(),
		"mask_hex_sha256": field._mask.get_data().hex_encode().sha256_text(),
		"texture_present": field._mask_texture != null})


func _on_flowers_opened(count: int) -> void:
	opened.append(count)
