extends SceneTree
## Engine evidence: short seeded stationary run, then injected result UI states.
## The run statistics and progress are real; victory/save/revive flags are fixtures.

const PAGE: PackedScene = preload("res://ui/run_end/reference_result/reference_result.tscn")
const WORLD: String = "res://game/night/night_world.tscn"
const DEFAULT_OUTPUT: String = "user://result_landscape"

var _output_directory: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var requested_output: String = OS.get_environment("LANTERN_RESULT_CAPTURE_DIR")
	if not requested_output.is_empty() and not requested_output.is_absolute_path():
		push_error("LANTERN_RESULT_CAPTURE_DIR must be an absolute path")
		quit(1)
		return
	_output_directory = requested_output if not requested_output.is_empty() \
		else ProjectSettings.globalize_path(DEFAULT_OUTPUT)
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(_output_directory)
	if directory_error != OK:
		push_error("Cannot create capture output: " + error_string(directory_error))
		quit(1)
		return
	var world: Node = load(WORLD).instantiate()
	root.add_child(world)
	for frame: int in range(360):
		await physics_frame
	world.running = false
	world.set_physics_process(false)
	var model: RefCounted = world.session
	var data: Dictionary = {"elapsed": model.elapsed, "bloom_ratio": world.field.ratio(),
		"kills": model.kills, "reward": model.reward(false),
		"progress": world.field.progress.duplicate(), "cave": world.field.cave,
		"arts": [], "wicks": []}
	for id: String in model.arts:
		var entry: Dictionary = world.CONTENT.find_entry(world.CONTENT.arts, id).duplicate(true)
		entry["rank"] = model.arts[id]
		data.arts.append(entry)
	for id: String in model.wicks:
		var entry: Dictionary = world.CONTENT.find_entry(world.CONTENT.wicks, id).duplicate(true)
		entry["rank"] = model.wicks[id]
		data.wicks.append(entry)
	# Explicit comparison fixture, isolated from the real short-run snapshot above.
	var fixture: Dictionary = {"elapsed": 512.0, "kills": 412, "reward": 86,
		"arts": [], "wicks": [], "cave": false}
	var ranked: Array[Dictionary] = []
	for y: int in range(64):
		for x: int in range(64):
			var score: float = sin(float(x) * 0.2) + cos(float(y) * 0.15) \
				+ sin(float(x + y) * 0.1)
			ranked.append({"cell": Vector2i(x, y), "score": score})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score < b.score)
	world.field.reset()
	for index: int in range(3400):
		world.field.illuminate(world.field.center(ranked[index].cell), 1.0, 3.0)
	world.field.tick(1.0)
	fixture["progress"] = world.field.progress.duplicate()
	fixture["bloom_ratio"] = world.field.ratio()
	for id: String in ["firefly", "dandelion", "star", "prism"]:
		var entry: Dictionary = world.CONTENT.find_entry(world.CONTENT.arts, id).duplicate(true)
		entry["rank"] = {"firefly": 3, "dandelion": 2, "star": 1, "prism": 1}[id]
		fixture.arts.append(entry)
	for id: String in ["bottle", "wind", "chart", "glass"]:
		var entry: Dictionary = world.CONTENT.find_entry(world.CONTENT.wicks, id).duplicate(true)
		entry["rank"] = 1
		fixture.wicks.append(entry)
	world.stop()
	world.queue_free()
	await process_frame
	model = null
	var page: Control = PAGE.instantiate() as Control
	root.add_child(page)
	var captures: Array[Dictionary] = await _capture_states(page, data, "")
	captures.append_array(await _capture_states(page, fixture, "controlled_full_"))
	var report: Dictionary = {"source": "Godot root framebuffer", "seed": 42,
		"evidence_kind": "short real stationary run; result flags injected, not a victory proof",
		"controlled_full": "3400 actual BloomField illuminated cells; example statistics and equipment",
		"elapsed": data.elapsed, "kills": data.kills, "bloom_ratio": data.bloom_ratio,
		"reward": data.reward, "user_data_dir": OS.get_user_data_dir(),
		"output_directory": _output_directory, "captures": captures}
	var output: FileAccess = FileAccess.open(
		_output_directory.path_join("capture_manifest.json"), FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t"))
	output.close()
	page.queue_free()
	await process_frame
	var audio_manager: Node = root.get_node("AudioManager")
	if audio_manager.has_method("shutdown"):
		await audio_manager.call("shutdown")
	quit()


func _capture_states(page: Control, data: Dictionary, prefix: String) -> Array[Dictionary]:
	var captures: Array[Dictionary] = []
	var cells: PackedFloat32Array = data.progress
	var progress_hash: String = cells.to_byte_array().hex_encode().sha256_text()
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080),
			Vector2i(1672, 941)]:
		root.size = viewport_size
		for state: String in ["victory", "save_failed", "revive"]:
			data["victory"] = state == "victory"
			data["saved"] = state == "victory"
			data["can_revive"] = state == "revive"
			data["can_discard_unsaved"] = state == "save_failed"
			data["save_error"] = "磁盘写入失败，请检查可用空间" if state == "save_failed" else ""
			page.call("fill", data)
			for frame: int in range(8):
				await process_frame
			await RenderingServer.frame_post_draw
			var filename: String = "%s%s_%d.png" % [prefix, state, viewport_size.x]
			root.get_texture().get_image().save_png(_output_directory.path_join(filename))
			var bounds: Dictionary = {}
			for node_name: String in ["Title", "Photo", "MapEmpty", "TimeValue", "ArtOne",
					"WickFour", "Status", "Retry", "Return", "Revive", "Discard"]:
				var node: Control = page.get_node("%" + node_name) as Control
				if node_name == "Retry" or node_name == "Return":
					node = page.call("get_action_control", node_name.to_lower()) as Control
				if node_name == "Status" and bool(data.get("saved", false)):
					node = page.get_node("%SavedStatus") as Control
				bounds[node_name] = {"rect": str(node.get_global_rect()),
					"visible": node.is_visible_in_tree()}
			captures.append({"file": filename, "state": state,
				"viewport": [root.size.x, root.size.y], "bounds": bounds,
				"progress_sha256": progress_hash, "progress_cells": cells.size()})
	return captures
