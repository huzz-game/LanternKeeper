extends SceneTree
## Production-code integration probe with an isolated user profile.
## Result endings and the long feedback message are explicit fixtures, not a natural chain.

const GAME_PATH: String = "res://game/night/lantern_keeper.tscn"

var _output: String = ""
var _records: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_output = OS.get_environment("LANTERN_RESULT_PRODUCTION_PROBE_DIR")
	if not _output.is_absolute_path():
		push_error("Absolute production probe output path required")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	var game: PackedScene = load(GAME_PATH) as PackedScene
	var controller: Node = game.instantiate() as Node
	controller.set("pause_on_focus_loss", false)
	root.add_child(controller)
	await process_frame
	var profile: Node = root.get_node("NightProfile")
	var cases: Array[Dictionary] = [
		{"state": "victory", "size": Vector2i(1280, 720), "seed": 424201},
		{"state": "save_failed", "size": Vector2i(1672, 941), "seed": 424202}]
	for sample: Dictionary in cases:
		root.size = sample.size
		profile.set("read_only", false)
		controller.call("start_run", int(sample.seed))
		for frame: int in range(60):
			await physics_frame
		profile.set("read_only", sample.state == "save_failed")
		controller.call("_show_result", sample.state == "victory", false)
		for frame: int in range(8):
			await process_frame
		var ui: Control = controller.get("ui") as Control
		var view: Control = ui.get("result_view") as Control
		var map_view: NightFlowerMap = view.get_node("%FlowerMap") as NightFlowerMap
		var result: Dictionary = ui.call("get_result_data")
		var cells: PackedFloat32Array = result.progress
		var actual: PackedFloat32Array = map_view.field.progress
		var half_extent: Vector2 = Vector2.ONE * map_view.field.grid_width \
			* map_view.field.cell_size * 0.5
		var world_min: Vector2 = map_view.field.position - half_extent * map_view.field.scale
		var world_max: Vector2 = map_view.field.position + half_extent * map_view.field.scale
		var record: Dictionary = {"state": sample.state, "seed": sample.seed,
			"viewport": [root.size.x, root.size.y], "page": controller.get("page"),
			"saved": result.saved, "input_cells": cells.size(), "actual_cells": actual.size(),
			"input_hash": cells.to_byte_array().hex_encode().sha256_text(),
			"actual_hash": actual.to_byte_array().hex_encode().sha256_text(),
			"arts": result.arts, "wicks": result.wicks,
			"map_viewport": [map_view.viewport.size.x, map_view.viewport.size.y],
			"world_rect_in_viewport": [world_min.x, world_min.y, world_max.x, world_max.y],
			"world_fully_inside": world_min.x >= 0.0 and world_min.y >= 0.0
				and world_max.x <= map_view.viewport.size.x and world_max.y <= map_view.viewport.size.y,
			"geometry": _geometry(view),
			"evidence_kind": "Production controller, 60-frame seeded run, forced result ending"}
		await RenderingServer.frame_post_draw
		var main_file: String = "production_%s_%d.png" % [sample.state, root.size.x]
		root.get_texture().get_image().save_png(_output.path_join(main_file))
		record["file"] = main_file
		var photo: Button = ui.call("result_action_control", "photo") as Button
		photo.grab_focus()
		var center: Vector2 = photo.get_global_rect().get_center() \
			* Vector2(root.size) / root.get_visible_rect().size
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = center
		motion.global_position = center
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await process_frame
		for pressed: bool in [true, false]:
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.position = center
			click.global_position = center
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			Input.parse_input_event(click)
			Input.flush_buffered_events()
			await process_frame
		var export_path: String = "user://flower_map_%d.png" % int(sample.seed)
		var feedback: RichTextLabel = view.get_node("%PhotoStatus") as RichTextLabel
		record["export_path"] = ProjectSettings.globalize_path(export_path)
		record["export_exists"] = FileAccess.file_exists(export_path)
		record["controller_feedback"] = feedback.text
		record["controller_tooltip"] = feedback.tooltip_text
		record["export_flow"] = "Mouse -> static result signal -> NightShell -> controller._save_flower_map"
		feedback.grab_focus()
		await process_frame
		await RenderingServer.frame_post_draw
		var feedback_file: String = "production_%s_photo_feedback_%d.png" \
			% [sample.state, root.size.x]
		root.get_texture().get_image().save_png(_output.path_join(feedback_file))
		record["feedback_file"] = feedback_file
		record["feedback_focused"] = root.gui_get_focus_owner() == feedback
		if sample.state == "save_failed":
			view.call("set_photo_status", "花海图保存失败，请检查磁盘权限。".repeat(6))
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(
				_output.path_join("production_injected_long_feedback_1672.png"))
			record["long_feedback_fixture"] = "Injected after successful production-controller PNG save"
		_records.append(record)
	profile.set("read_only", false)
	controller.queue_free()
	await process_frame
	var audio: Node = root.get_node("AudioManager")
	await audio.call("shutdown")
	var report: Dictionary = {"source": "current production code, isolated user profile",
		"not_natural_chain": true, "user_data_dir": OS.get_user_data_dir(), "cases": _records}
	var output: FileAccess = FileAccess.open(_output.path_join("probe_report.json"), FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t"))
	output.close()
	quit()


func _geometry(view: Control) -> Dictionary:
	var paths: Dictionary[String, String] = {
		"MapFrame": "Margin/Frame/Column/Body/Left/MapFrame",
		"Statistics": "Margin/Frame/Column/Body/Right/StatisticsMargin",
		"NoticeLayout": "Margin/Frame/Column/Footer/Layer/NoticeLayout",
		"SavedLayout": "Margin/Frame/Column/Footer/Layer/SavedLayout",
		"Photo": "%Photo", "PhotoStatus": "%PhotoStatus", "Detail": "%Detail"}
	var geometry: Dictionary = {}
	for label: String in paths:
		var control: Control = view.get_node(paths[label]) as Control
		var rect: Rect2 = control.get_global_rect()
		geometry[label] = {"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"visible": control.is_visible_in_tree(), "focus_mode": control.focus_mode}
	return geometry
