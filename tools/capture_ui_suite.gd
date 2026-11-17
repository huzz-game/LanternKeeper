extends SceneTree
## Visual integration fixtures. These captures are not a natural completed run.

var _app: Node
var _output: String
var _captures: Array[Dictionary] = []


func _initialize() -> void:
	_output = OS.get_environment("LANTERN_UI_CAPTURE_OUT")
	call_deferred("_run")


func _run() -> void:
	if _output.is_empty():
		push_error("LANTERN_UI_CAPTURE_OUT is required")
		quit(2)
		return
	var scene: PackedScene = load(str(ProjectSettings.get_setting("application/run/main_scene")))
	_app = scene.instantiate()
	root.add_child(_app)
	_app.pause_on_focus_loss = false
	await _capture("menu", "Fresh isolated profile, actual main scene")
	_app.call("_on_command_requested", "prepare", "")
	await _capture("prepare", "Actual controller preparation page, fresh locked roster")
	_app.call("start_run", 1117)
	for frame: int in range(12):
		await physics_frame
	_app.call("_pause")
	await _capture("pause", "Actual seeded run paused after 12 physics frames")
	_app.call("_on_command_requested", "settings", "")
	await _capture("settings", "Actual settings opened from pause; world retained")
	await _activate(_app.ui.get_node("Options/VBox/Back") as Control)
	assert(_app.page == "pause", "Settings Back did not activate through ui_accept")
	_app.session.pending_levels = 1
	_app.call("_on_choices_requested")
	await _capture("upgrade", "Controlled pending_levels=1; actual session RNG choices")
	await _activate(_app.ui.get_node("Upgrade/Cards/First") as Control)
	assert(_app.page == "hud", "Real upgrade choice did not resume the run")
	_app.call("_show_result", false, false)
	await _capture("result", "Controlled defeat settlement fixture; NOT natural loss or victory")
	var report: Dictionary = {"user_data_dir": OS.get_user_data_dir(),
		"scene": str(ProjectSettings.get_setting("application/run/main_scene")),
		"window_size": [root.size.x, root.size.y], "seed": 1117, "captures": _captures,
		"activation_checks": ["settings_back_ui_accept", "upgrade_first_ui_accept"],
		"limitations": ["Fixture transitions call real controller methods, not input coverage",
			"Upgrade and result are forced fixture states, not natural gameplay completion",
			"Shader TIME and OS render timing are not fixed; no same-frame pixel claim"]}
	var file: FileAccess = FileAccess.open(_output.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	_app.world.stop()
	paused = false
	_app.queue_free()
	await process_frame
	_app = null
	quit()


func _capture(page: String, fixture: String) -> void:
	for frame: int in range(24):
		await process_frame
	var initial_focus: String = _focus_path()
	for frame: int in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	var frame_image: Image = root.get_texture().get_image()
	var error: Error = frame_image.save_png(_output.path_join(page + ".png"))
	assert(error == OK)
	var controls: Array[Dictionary] = []
	_collect_controls(_app.ui, controls)
	var entry: Dictionary = {"page": page, "fixture": fixture, "file": page + ".png",
		"focus": _focus_path(), "focus_stable": initial_focus == _focus_path(),
		"paused": paused, "controls": controls,
		"logical_size": [_app.ui.size.x, _app.ui.size.y]}
	if page == "upgrade":
		entry["session_choices"] = _app.get("_choices").duplicate(true)
		entry["pending_levels"] = _app.session.pending_levels
	_captures.append(entry)


func _focus_path() -> String:
	var focus: Control = root.gui_get_focus_owner()
	return str(focus.get_path()) if focus != null else ""


func _activate(control: Control) -> void:
	control.grab_focus()
	var action: InputEventAction = InputEventAction.new()
	action.action = &"ui_accept"
	action.pressed = true
	Input.parse_input_event(action)
	await process_frame
	action = InputEventAction.new()
	action.action = &"ui_accept"
	action.pressed = false
	Input.parse_input_event(action)
	await process_frame


func _collect_controls(node: Node, output: Array[Dictionary]) -> void:
	if node is Control:
		var control: Control = node as Control
		if not control.is_visible_in_tree():
			return
		var rect: Rect2 = control.get_global_rect()
		var item: Dictionary = {"path": str(control.get_path()),
			"type": control.get_class(), "rect": [rect.position.x, rect.position.y,
				rect.size.x, rect.size.y], "tooltip": control.tooltip_text}
		if control is Label:
			var label: Label = control as Label
			item["text"] = label.text
			item["line_count"] = label.get_line_count()
			item["visible_line_count"] = label.get_visible_line_count()
		elif control is Button:
			item["text"] = (control as Button).text
		output.append(item)
	for child: Node in node.get_children():
		_collect_controls(child, output)
