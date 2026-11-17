extends SceneTree
## Fixed-state rendered regression; deliberately controls visual data, not a playthrough.

var field: Node2D
var output: String
var captures: Array[Dictionary] = []


func _initialize() -> void:
	output = OS.get_environment("FLOWER_CAPTURE_OUT")
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://game/bloom/bloom_field.tscn")
	field = packed.instantiate() as Node2D
	root.add_child(field)
	packed = null
	field.set_process(false)
	for state: int in range(6):
		if state == 0 or state == 2:
			field.grid_width = 64 if state == 0 else 23
			field.cell_size = 32.0 if state == 0 else 47.0
			field.reset()
			for index: int in range(field.visual_growth.size()):
				field.visual_growth[index] = float(index % 11) / 10.0
		field.cave = state % 2 == 1
		field._visual_clock = 1.25 + state * 0.37
		field.view_center = Vector2(0.0, 0.0) if state < 2 else Vector2(375.0, -235.0)
		field.light_position = field.view_center + Vector2(-100.0, 80.0)
		field.light_radius = 170.0 + state * 37.0
		field.flower_base_size = 48.0 if state < 4 else 57.0
		field.flower_size_variation = 22.0 if state < 4 else 9.0
		field.flower_stride = 1 if state < 4 else 2
		root.canvas_transform = Transform2D(0.0, Vector2(root.size) * 0.5 - field.view_center)
		field._process(0.0)
		field.queue_redraw()
		for wait_frame: int in range(3):
			await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		var filename: String = "state_%d.png" % state
		assert(shot.save_png(output.path_join(filename)) == OK)
		captures.append({"file": filename, "cave": field.cave,
			"grid_width": field.grid_width, "cell_size": field.cell_size,
			"clock": field._visual_clock, "view_center": field.view_center,
			"flower_base_size": field.flower_base_size,
			"flower_size_variation": field.flower_size_variation,
			"flower_stride": field.flower_stride, "size": shot.get_size()})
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
