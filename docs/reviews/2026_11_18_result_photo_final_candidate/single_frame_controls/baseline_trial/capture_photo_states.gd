extends SceneTree
## Engine evidence: short seeded stationary run, then injected result UI states.
## The run statistics and progress are real; victory/save/revive flags are fixtures.

const PAGE_PATH: String = "res://ui/run_end/reference_result/reference_result.tscn"
const WORLD: String = "res://game/night/night_world.tscn"
const DEFAULT_OUTPUT: String = "user://result_landscape"

var _output_directory: String = ""
var _export_path: String = ""
var _export_record: Dictionary = {}
var _intent_count: int = 0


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


func _capture_states(page: Control, data: Dictionary, _prefix: String) -> Array[Dictionary]:
	var captures: Array[Dictionary] = []
	var photo: Button = page.call("get_action_control", "photo") as Button
	data["victory"] = true
	data["saved"] = true
	data["can_revive"] = false
	data["can_discard_unsaved"] = false
	data["save_error"] = ""
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1672, 941)]:
		var requested_width: String = OS.get_environment("LANTERN_PHOTO_WIDTH")
		if not requested_width.is_empty() and viewport_size.x != requested_width.to_int():
			continue
		root.size = viewport_size
		_export_path = _output_directory.path_join("export_photo_%d.png" % viewport_size.x)
		var states: Array[String] = ["normal", "focus", "pressed", "disabled"]
		if OS.get_environment("LANTERN_PHOTO_NORMAL_ONLY") == "1":
			states = ["normal"]
		for state: String in states:
			page.call("fill", data)
			root.gui_release_focus()
			_mouse_motion(Vector2.ZERO)
			await _settle()
			print("PHOTO_GEOMETRY ", photo.get_global_rect(), " minimum=", photo.get_combined_minimum_size())
			assert(photo.get_global_rect().size == Vector2(236.0, 47.0))
			var center: Vector2 = photo.get_global_rect().get_center() \
				* Vector2(root.size) / root.get_visible_rect().size
			if state == "focus":
				var previous: Control = photo.find_prev_valid_focus()
				assert(previous != null and previous != photo)
				previous.grab_focus()
				await _key_pair(KEY_TAB)
				assert(root.gui_get_focus_owner() == photo)
			elif state == "pressed":
				_mouse_motion(center)
				await _settle()
				_mouse_button(center, true)
				await _settle()
				assert(photo.is_pressed())
			elif state == "disabled":
				photo.disabled = true
				await _settle()
				assert(photo.get_draw_mode() == BaseButton.DRAW_DISABLED)
			else:
				assert(photo.get_draw_mode() == BaseButton.DRAW_NORMAL)
			await RenderingServer.frame_post_draw
			var filename: String = "photo_%s_%d.png" % [state, viewport_size.x]
			root.get_texture().get_image().save_png(_output_directory.path_join(filename))
			var evidence: Dictionary = _measure(page)
			evidence.merge({"file": filename, "state": state,
				"viewport": [root.size.x, root.size.y],
				"button_text": photo.text, "button_disabled": photo.disabled,
				"button_focused": root.gui_get_focus_owner() == photo,
				"draw_mode": photo.get_draw_mode(),
				"icon_path": photo.icon.resource_path if photo.icon != null else "",
				"icon_size": [photo.icon.get_width(), photo.icon.get_height()] \
					if photo.icon != null else [0, 0],
				"icon_max_width": photo.get_theme_constant("icon_max_width"),
				"expand_icon": photo.expand_icon,
				"font_size": photo.get_theme_font_size("font_size"),
				"text_alignment": photo.alignment,
				"icon_alignment": photo.icon_alignment,
				"h_separation": photo.get_theme_constant("h_separation")})
			var before: int = _intent_count
			if state == "pressed":
				_mouse_button(center, false)
				await _settle()
				assert(_intent_count == before + 1)
				evidence["mouse_activation_passed"] = true
			elif state == "disabled":
				_mouse_motion(center)
				_mouse_button(center, true)
				await _settle()
				_mouse_button(center, false)
				await _settle()
				assert(_intent_count == before)
				evidence["disabled_did_not_activate"] = true
			elif state == "focus":
				await _key_pair(KEY_ENTER)
				assert(_intent_count == before + 1)
				await _joy_pair()
				assert(_intent_count == before + 2)
				evidence["keyboard_gamepad_activation_passed"] = true
				evidence["tab_focus_reached_button"] = true
			captures.append(evidence)
		photo.disabled = false
	return captures


func _settle() -> void:
	for frame: int in range(3):
		await process_frame


func _mouse_motion(position: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _mouse_button(position: Vector2, pressed: bool) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.position = position
	click.global_position = position
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	Input.parse_input_event(click)
	Input.flush_buffered_events()


func _key_pair(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = keycode
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await _settle()


func _joy_pair() -> void:
	for pressed: bool in [true, false]:
		var joy: InputEventJoypadButton = InputEventJoypadButton.new()
		joy.button_index = JOY_BUTTON_A
		joy.pressed = pressed
		Input.parse_input_event(joy)
		Input.flush_buffered_events()
		await _settle()


func _on_capture_action(action: String, page: Control) -> void:
	if action != "photo":
		return
	_intent_count += 1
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
