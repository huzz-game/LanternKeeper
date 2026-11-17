extends SceneTree
## Visual integration fixtures. These captures are not a natural completed run.

var _app: Node
var _output: String
var _captures: Array[Dictionary] = []
var _activation_checks: Array[String] = []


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
	await _activate(_app.ui.get_node("Menu/Actions/Shop") as Control)
	assert(_app.page == "shop", "Menu shop activation did not open shop")
	await _capture("shop", "Actual shop with fresh profile; no artificial currency")
	await _activate(_app.ui.get_node("Shop/VBox/Header/ShopBack") as Control)
	assert(_app.page == "menu", "Shop Back did not return to menu")
	_activation_checks.append("shop_open_and_back_ui_accept")
	await _activate(_app.ui.get_node("Menu/Actions/Book") as Control)
	assert(_app.page == "codex", "Menu book activation did not open codex")
	await _capture("book", "Actual codex with fresh profile discoveries")
	await _activate(_app.ui.get_node("Book/VBox/Header/BookBack") as Control)
	assert(_app.page == "menu", "Codex Back did not return to menu")
	_activation_checks.append("book_open_and_back_ui_accept")
	_app.call("_on_command_requested", "prepare", "")
	await _capture("prepare", "Actual controller preparation page, fresh locked roster")
	_app.call("start_run", 1117)
	for frame: int in range(12):
		await physics_frame
	_app.call("_pause")
	await _capture("pause", "Actual seeded run paused after 12 physics frames")
	_app.call("_on_command_requested", "settings", "")
	await _capture("settings", "Actual settings opened from pause; world retained")
	await _activate(_app.ui.settings_action_control("key_bindings"))
	assert(_app.input_settings.visible, "Key bindings button did not open overlay")
	await _capture("input_settings", "Actual keyboard bindings overlay, default bindings")
	await _activate(_app.input_settings.get_node("Center/Panel/Margin/Content/Header/Back")
		as Control)
	assert(not _app.input_settings.visible, "Input Settings Back did not close overlay")
	assert(_app.page == "settings" and paused, "Input Settings lost paused settings origin")
	_activation_checks.append("input_settings_open_and_back_ui_accept")
	await _activate(_app.ui.settings_action_control("settings_back"))
	assert(_app.page == "pause", "Settings Back did not activate through ui_accept")
	_activation_checks.append("settings_back_ui_accept")
	_app.session.pending_levels = 1
	_app.call("_on_choices_requested")
	await _capture("upgrade", "Controlled pending_levels=1; actual session RNG choices")
	await _activate(_app.ui.get_node("Upgrade/Cards/First") as Control)
	assert(_app.page == "hud", "Real upgrade choice did not resume the run")
	_activation_checks.append("upgrade_first_ui_accept")
	_app.call("_show_result", false, false)
	for frame: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	await _activate(_app.ui.result_action_control("photo") as Control)
	var photo_path: String = "user://flower_map_%d.png" % _app.session.seed_value
	assert(FileAccess.file_exists(photo_path), "Photo action did not create an image")
	var photo: Image = Image.load_from_file(photo_path)
	assert(photo != null and not photo.is_empty(), "Exported flower map is unreadable")
	assert(_app.page == "result", "Photo export unexpectedly left result")
	_activation_checks.append("result_photo_export_readback_ui_accept")
	await _capture("result", "Controlled defeat settlement fixture; NOT natural loss or victory")
	await _activate(_app.ui.result_action_control("return") as Control)
	assert(_app.page == "menu", "Settled result Return did not return to menu")
	_activation_checks.append("settled_result_return_ui_accept")
	_app.call("start_run", 1117)
	_app.call("_show_result", true, false)
	await _capture("result_victory",
		"Controlled victory settlement with actual current run data; NOT natural victory")
	await _activate(_app.ui.result_action_control("return") as Control)
	assert(_app.page == "menu", "Victory Return did not return to menu")
	_activation_checks.append("victory_result_return_ui_accept")
	_app.call("start_run", 1117)
	_app.call("_show_result", false, true)
	assert(_app.ui.result_action_control("revive").visible,
		"Revive fixture did not expose revive button")
	await _capture("result_revive", "Controlled revivable defeat; NOT natural player death")
	await _activate(_app.ui.result_action_control("revive") as Control)
	assert(_app.page == "hud" and _app.session.revives == 1, "Revive did not resume once")
	_activation_checks.append("result_revive_ui_accept")
	var profile: Node = root.get_node("NightProfile")
	profile.set("read_only", true)
	profile.set("last_error", "")
	_app.call("_show_result", false, false)
	await _activate(_app.ui.result_action_control("return") as Control)
	assert(_app.page == "result" and not _app.session.settled,
		"Protected save failure must retain result and unsettled run")
	assert(_app.ui.result_action_control("discard_unsaved").visible,
		"Save failure must expose explicit discard")
	await _capture("result_save_failed",
		"Controlled read_only profile; real failed save and Return attempt; NOT disk-full test")
	_activation_checks.append("failed_save_return_stays_on_result_ui_accept")
	await _activate(_app.ui.result_action_control("discard_unsaved") as Control)
	assert(_app.page == "menu", "Explicit discard did not return to menu")
	_activation_checks.append("failed_save_explicit_discard_ui_accept")
	profile.set("read_only", false)
	profile.set("last_error", "")
	var report: Dictionary = {"user_data_dir": OS.get_user_data_dir(),
		"scene": str(ProjectSettings.get_setting("application/run/main_scene")),
		"window_size": [root.size.x, root.size.y], "seed": 1117, "captures": _captures,
		"activation_checks": _activation_checks,
		"limitations": ["Fixture transitions call real controller methods, not input coverage",
			"Upgrade and result are forced fixture states, not natural gameplay completion",
			"Shader TIME and OS render timing are not fixed; no same-frame pixel claim"]}
	var file: FileAccess = FileAccess.open(_output.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	_app.world.stop()
	paused = false
	await _app.call("_request_quit")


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
	_collect_controls(_app.get_node("UI"), controls)
	var entry: Dictionary = {"page": page, "fixture": fixture, "file": page + ".png",
		"focus": _focus_path(), "focus_stable": initial_focus == _focus_path(),
		"paused": paused, "controls": controls,
		"logical_size": [_app.ui.size.x, _app.ui.size.y]}
	if page == "upgrade":
		entry["session_choices"] = _app.get("_choices").duplicate(true)
		entry["pending_levels"] = _app.session.pending_levels
	if page.begins_with("result"):
		entry["settled"] = _app.session.settled
		entry["revives"] = _app.session.revives
		entry["profile_read_only"] = root.get_node("NightProfile").get("read_only")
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
		elif control is RichTextLabel:
			var rich: RichTextLabel = control as RichTextLabel
			item["text"] = rich.text
			item["line_count"] = rich.get_line_count()
			item["visible_line_count"] = rich.get_visible_line_count()
			item["content_height"] = rich.get_content_height()
			item["scroll_active"] = rich.scroll_active
		output.append(item)
	for child: Node in node.get_children():
		_collect_controls(child, output)
