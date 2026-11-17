extends SceneTree
## Real renderer capture of an isolated settings view; not integrated gameplay evidence.

const PAGE: String = "res://ui/menus/reference_options/reference_options.tscn"

var _page: Control
var _out: String
var _commands: Array[Dictionary] = []
var _focus_chain: Array[String] = []


func _initialize() -> void:
	_out = OS.get_environment("LANTERN_OPTIONS_OUT")
	call_deferred("_run")


func _run() -> void:
	assert(not _out.is_empty())
	var packed: PackedScene = load(PAGE) as PackedScene
	_page = packed.instantiate() as Control
	root.add_child(_page)
	current_scene = _page
	_page.command_requested.connect(_on_command_requested)
	var settings: Node = root.get_node("Settings")
	var model: Dictionary = {
		"master": settings.master_volume, "music": settings.music_volume,
		"effects": settings.sfx_volume, "shake": settings.screen_shake_scale,
		"flash": settings.reduce_flashing, "fullscreen": settings.fullscreen,
		"guidance": settings.first_night_guidance
	}
	_page.fill(model)
	await _capture("model_defaults")
	_page.focus_default()
	await _capture("keyboard_focus")
	for index: int in range(9):
		_focus_chain.append(str(root.gui_get_focus_owner().get_path()))
		_key(KEY_TAB)
		await process_frame
	assert(_focus_chain.size() == 9)
	assert(str(root.gui_get_focus_owner().get_path()) == _focus_chain[0])
	_key(KEY_RIGHT)
	await process_frame
	assert(_commands[-1].action == "master")
	assert(float(_commands[-1].value) > float(model.master))
	for name: String in ["Flash", "Fullscreen", "Guidance"]:
		var toggle: Control = _page.get_node("%" + name).get_node("Toggle") as Control
		toggle.grab_focus()
		_key(KEY_SPACE)
		await process_frame
		assert(_commands[-1].action == name.to_lower())
	for name: String in ["KeyBindings", "Close"]:
		var action: String = "key_bindings" if name == "KeyBindings" else "settings_back"
		var button: Button = _page.get_action_control(action)
		button.grab_focus()
		_key(KEY_ENTER)
		await process_frame
		assert(_commands[-1].action == action)
	var cancel_before: int = _commands.size()
	_key(KEY_ESCAPE)
	await process_frame
	assert(_commands.size() == cancel_before + 1)
	assert(_commands[-1].action == "settings_back")
	_page.focus_default()
	var joy: InputEventJoypadButton = InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_DPAD_DOWN
	joy.pressed = true
	root.push_input(joy, true)
	joy = InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_DPAD_DOWN
	joy.pressed = false
	root.push_input(joy, true)
	await process_frame
	assert(root.gui_get_focus_owner() == _page.get_node("%Music").get_node("Slider"))
	var slider: HSlider = _page.get_node("%Effects").get_node("Slider") as HSlider
	var point: Vector2 = slider.get_global_rect().get_center()
	var before: int = _commands.size()
	for pressed: bool in [true, false]:
		var mouse: InputEventMouseButton = InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = point
		mouse.pressed = pressed
		root.push_input(mouse, true)
	await process_frame
	assert(_commands.size() > before)
	assert(_commands[-1].action == "effects")
	assert(is_equal_approx(settings.master_volume, float(model.master)))
	root.gui_release_focus()
	var proposal_values: Dictionary = {"master": 0.8, "music": 0.65, "effects": 0.75,
		"shake": 0.3, "flash": true, "fullscreen": false, "guidance": true}
	_page.fill(proposal_values)
	await _capture("proposal_values_fixture")
	var controls: Array[Dictionary] = []
	_collect(_page, controls)
	var report: Dictionary = {"scene": PAGE, "window": [root.size.x, root.size.y],
		"user_data_dir": OS.get_user_data_dir(), "seed": null, "model_defaults": model,
		"proposal_values_fixture": proposal_values, "commands": _commands,
		"focus_chain": _focus_chain, "controls": controls,
		"input_checks": ["tab_cycle", "keyboard_slider", "keyboard_toggles",
			"keyboard_buttons", "standalone_cancel_once", "joypad_navigation",
			"mouse_slider", "model_unchanged"],
		"source": "Real Godot Compatibility renderer, standalone view; not gameplay or persistence"}
	var file: FileAccess = FileAccess.open(_out.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	_page.queue_free()
	await process_frame
	_page = null
	packed = null
	await root.get_node("AudioManager").call("shutdown")
	quit()


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.device = InputEvent.DEVICE_ID_KEYBOARD
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _capture(label: String) -> void:
	for frame: int in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	assert(picture.save_png(_out.path_join(label + ".png")) == OK)


func _collect(node: Node, result: Array[Dictionary]) -> void:
	if node is Control and node.is_visible_in_tree():
		var control: Control = node as Control
		var rect: Rect2 = control.get_global_rect()
		var item: Dictionary = {"path": str(_page.get_path_to(control)),
			"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y]}
		if control is Label:
			item["text"] = (control as Label).text
			item["minimum"] = [control.get_minimum_size().x, control.get_minimum_size().y]
		result.append(item)
	for child: Node in node.get_children():
		_collect(child, result)


func _on_command_requested(action: String, value: String) -> void:
	_commands.append({"action": action, "value": value})
