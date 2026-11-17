extends SceneTree
## Engine evidence: short seeded stationary run, then injected result UI states.
## The run statistics and progress are real; victory/save/revive flags are fixtures.

const PAGE_PATH: String = "res://ui/run_end/reference_result/reference_result.tscn"
const WORLD: String = "res://game/night/night_world.tscn"
const DEFAULT_OUTPUT: String = "user://result_landscape"

var _output_directory: String = ""
var _export_path: String = ""
var _export_record: Dictionary = {}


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
	for frame: int in range(60):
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
	var packed_page: PackedScene = load(PAGE_PATH) as PackedScene
	var page: Control = packed_page.instantiate() as Control
	root.add_child(page)
	page.connect("action_requested", _on_capture_action.bind(page))
	var captures: Array[Dictionary] = await _capture_states(page, fixture, "controlled_full_")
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
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1672, 941)]:
		root.size = viewport_size
		for state: String in ["victory", "defeat_saved", "save_failed", "revive"]:
			data["victory"] = state == "victory"
			data["saved"] = state in ["victory", "defeat_saved"]
			data["can_revive"] = state == "revive"
			data["can_discard_unsaved"] = state == "save_failed"
			data["save_error"] = "磁盘写入失败，请检查可用空间" if state == "save_failed" else ""
			page.call("fill", data)
			if state == "save_failed":
				page.call("set_photo_status", "花海图保存失败，请检查磁盘权限。".repeat(6))
				var status: RichTextLabel = page.get_node("%PhotoStatus") as RichTextLabel
				status.grab_focus()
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
			var evidence: Dictionary = _measure(page)
			evidence.merge({"file": filename, "state": state,
				"viewport": [root.size.x, root.size.y], "bounds": bounds,
				"progress_sha256": progress_hash, "progress_cells": cells.size()})
			if prefix == "controlled_full_":
				_export_path = _output_directory.path_join("export_%s_%d.png" % [state, root.size.x])
				_export_record = {}
				var photo: Button = page.call("get_action_control", "photo") as Button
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
				evidence["photo_export"] = _export_record.duplicate(true)
				if state == "save_failed":
					page.call("set_photo_status", "花海图保存失败，请检查磁盘权限。".repeat(6))
					evidence["photo_feedback_fixture"] = "Injected long photo error after successful real PNG export"
				var feedback: RichTextLabel = page.get_node("%PhotoStatus") as RichTextLabel
				feedback.grab_focus()
				await process_frame
				await RenderingServer.frame_post_draw
				evidence["photo_feedback"] = {"text": feedback.text,
					"tooltip": feedback.tooltip_text, "scroll_active": feedback.scroll_active,
					"focused": root.gui_get_focus_owner() == feedback}
			captures.append(evidence)
	return captures


func _on_capture_action(action: String, page: Control) -> void:
	if action != "photo":
		return
	var snapshot: Image = page.call("snapshot") as Image
	if snapshot == null:
		_export_record = {"error": "snapshot null"}
		return
	var result: Error = snapshot.save_png(_export_path)
	_export_record = {"path": _export_path, "error": result,
		"size": [snapshot.get_width(), snapshot.get_height()],
		"method": "real mouse -> action_requested -> view.snapshot -> Image.save_png; isolated capture handler"}
	page.call("set_photo_status", "花海图已保存（悬停查看位置）", _export_path)


func _measure(page: Control) -> Dictionary:
	var geometry: Dictionary = {}
	var paths: Dictionary[String, String] = {
		"MapFrame": "Margin/Frame/Column/Body/Left/MapFrame",
		"Statistics": "Margin/Frame/Column/Body/Right/StatisticsMargin",
		"NoticeLayout": "Margin/Frame/Column/Footer/Layer/NoticeLayout",
		"SavedLayout": "Margin/Frame/Column/Footer/Layer/SavedLayout",
		"SavedDivider": "Margin/Frame/Column/Footer/Layer/SavedDivider",
		"Photo": "%Photo", "PhotoStatus": "%PhotoStatus", "Detail": "%Detail",
		"FlowerMap": "%FlowerMap", "TimeValue": "%TimeValue"}
	for label: String in paths:
		var control: Control = page.get_node(paths[label]) as Control
		var rect: Rect2 = control.get_global_rect()
		geometry[label] = {"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"visible": control.is_visible_in_tree(), "focus_mode": control.focus_mode,
			"mouse_filter": control.mouse_filter}
	var slots: Array[Dictionary] = []
	for label: String in ["ArtOne", "ArtTwo", "ArtThree", "ArtFour",
			"WickOne", "WickTwo", "WickThree", "WickFour"]:
		var slot: Button = page.get_node("%" + label) as Button
		var item: Dictionary = slot.call("get_item_data")
		var rect: Rect2 = slot.get_global_rect()
		var border: Control = slot.get_node("Border") as Control
		var border_rect: Rect2 = border.get_global_rect()
		var icon: TextureRect = slot.get_node("Visual/Icon") as TextureRect
		var points: Label = slot.get_node("Points") as Label
		var rank: Label = slot.get_node("Visual/WickRank") as Label
		slots.append({"node": label, "id": item.get("id", ""), "rank": item.get("rank", 0),
			"icon": icon.texture.resource_path if icon.texture != null else "",
			"points": points.text, "points_visible": points.visible,
			"badge": rank.text, "badge_visible": rank.visible,
			"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"border_rect": [border_rect.position.x, border_rect.position.y,
				border_rect.size.x, border_rect.size.y]})
	var map_view: NightFlowerMap = page.get_node("%FlowerMap") as NightFlowerMap
	var cells: PackedFloat32Array = map_view.field.progress
	var half_extent: Vector2 = Vector2.ONE * map_view.field.grid_width * map_view.field.cell_size * 0.5
	var minimum: Vector2 = map_view.field.position - half_extent * map_view.field.scale
	var maximum: Vector2 = map_view.field.position + half_extent * map_view.field.scale
	return {"geometry": geometry, "slots": slots,
		"overlay_nodes": _measure_overlay(page),
		"map_frame_style": _measure_map_frame_style(page),
		"actual_progress_sha256": cells.to_byte_array().hex_encode().sha256_text(),
		"actual_progress_cells": cells.size(),
		"map_viewport": [map_view.viewport.size.x, map_view.viewport.size.y],
		"world_rect_in_viewport": [minimum.x, minimum.y, maximum.x, maximum.y],
		"world_fully_inside": minimum.x >= 0.0 and minimum.y >= 0.0
			and maximum.x <= map_view.viewport.size.x and maximum.y <= map_view.viewport.size.y}


func _measure_overlay(page: Control) -> Dictionary:
	var base_path: String = "Margin/Frame/Column/Body/Left/MapFrame/FlowerMap/FrameDecoration"
	var decoration: Control = page.get_node_or_null(base_path) as Control
	if decoration == null:
		return {"present": false, "nodes": []}
	var nodes: Array[Dictionary] = []
	var names: Array[String] = [".", "TopLeft", "TopRight", "BottomLeft",
		"BottomRight", "Top", "Bottom", "Left", "Right"]
	for node_name: String in names:
		var control: Control = decoration if node_name == "." \
			else decoration.get_node(node_name) as Control
		var rect: Rect2 = control.get_global_rect()
		nodes.append({"node": node_name,
			"global_rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"position": [control.position.x, control.position.y],
			"size": [control.size.x, control.size.y],
			"anchors": [control.anchor_left, control.anchor_top,
				control.anchor_right, control.anchor_bottom],
			"offsets": [control.offset_left, control.offset_top,
				control.offset_right, control.offset_bottom],
			"layout_mode": int(control.get("layout_mode")),
			"visible": control.visible, "visible_in_tree": control.is_visible_in_tree()})
	return {"present": true, "nodes": nodes}


func _measure_map_frame_style(page: Control) -> Dictionary:
	var frame: PanelContainer = page.get_node(
		"Margin/Frame/Column/Body/Left/MapFrame") as PanelContainer
	var style: StyleBox = frame.get_theme_stylebox("panel")
	var properties: Dictionary[String, String] = {}
	for item: Dictionary in style.get_property_list():
		var usage: int = int(item["usage"])
		if (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var property_name: String = str(item["name"])
		properties[property_name] = var_to_str(style.get(property_name))
	return {"class": style.get_class(), "stored_properties": properties}
