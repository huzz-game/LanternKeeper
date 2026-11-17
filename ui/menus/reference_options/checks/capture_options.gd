extends SceneTree
## Real renderer capture of an isolated settings view; not integrated gameplay evidence.

const PAGE: String = "res://ui/menus/reference_options/reference_options.tscn"

var _page: Control
var _out: String
var _commands: Array[Dictionary] = []
var _focus_chain: Array[String] = []
var _mapping_checks: Array[Dictionary] = []
var _caption_checks: Array[Dictionary] = []
var _frame_checks: Array[Dictionary] = []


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
	await _check_mapping(proposal_values)
	await _check_captions(proposal_values)
	await _capture_frame_only()
	var controls: Array[Dictionary] = []
	_collect(_page, controls)
	var report: Dictionary = {"scene": PAGE, "window": [root.size.x, root.size.y],
		"user_data_dir": OS.get_user_data_dir(), "seed": null, "model_defaults": model,
		"proposal_values_fixture": proposal_values, "commands": _commands,
		"focus_chain": _focus_chain, "controls": controls,
		"mapping_checks": _mapping_checks,
		"caption_checks": _caption_checks,
		"frame_checks": _frame_checks,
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


func _capture_frame_only() -> void:
	var items: Array[CanvasItem] = []
	for path: String in ["Center/Panel/TitleRow", "Center/Panel/Close",
			"Center/Panel/HeaderRule", "Center/Panel/Body"]:
		var item: CanvasItem = _page.get_node(path) as CanvasItem
		items.append(item)
		item.hide()
	await _capture("frame_only_diagnostic")
	var frame: CanvasItem = _page.get_node("Center/Panel/Frame") as CanvasItem
	var original: Color = frame.modulate
	frame.modulate = Color(original.r, original.g, original.b, 0.0)
	await _capture("frame_zero_alpha_diagnostic")
	var picture: Image = root.get_texture().get_image()
	var sample: Color = picture.get_pixel(int(picture.get_width() * 0.5),
		int(picture.get_height() * 0.5))
	var backdrop: Color = (_page.get_node("Backdrop") as ColorRect).color
	var passed: bool = sample.r8 == backdrop.r8 and sample.g8 == backdrop.g8
	passed = passed and sample.b8 == backdrop.b8
	_frame_checks.append({"kind": "zero_alpha_clears_interior", "passed": passed,
		"sample_rgb": [sample.r8, sample.g8, sample.b8]})
	assert(passed)
	frame.modulate = original
	for item: CanvasItem in items:
		item.show()
	await process_frame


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


func _check_mapping(proposal: Dictionary) -> void:
	for value: float in [0.0, 0.5, 1.0]:
		_page.call("fill", {"master": value, "music": value, "effects": value,
			"shake": value, "flash": true, "fullscreen": false, "guidance": true})
		root.gui_release_focus()
		await _capture("endpoint_%03d" % roundi(value * 100.0))
	for name: String in ["Master", "Music", "Effects", "Shake"]:
		var slider: HSlider = _page.get_node("%" + name).get_node("Slider") as HSlider
		var rect: Rect2 = slider.get_global_rect()
		if slider.offset_transform_enabled:
			rect.position += slider.offset_transform_position
		var centered: bool = slider.get_theme_constant("center_grabber") == 1
		var icon: Texture2D = slider.get_theme_icon("grabber")
		var inset: float = 0.0 if centered else icon.get_width() * 0.5
		var start: float = rect.position.x + inset
		var end: float = rect.end.x - inset
		for value: float in [0.0, 0.5, 1.0]:
			slider.set_value_no_signal(0.25)
			await _mouse(Vector2(lerpf(start, end, value), rect.get_center().y), true)
			await _mouse(Vector2(lerpf(start, end, value), rect.get_center().y), false)
			_mapping_checks.append({"row": name, "kind": "mouse_center",
				"target": value, "actual": slider.value,
				"passed": is_equal_approx(slider.value, value)})
		for right: bool in [false, true]:
			var edge: float = end + 10.0 if right else start - 10.0
			var target: float = 1.0 if right else 0.0
			slider.set_value_no_signal(0.5)
			await _mouse(Vector2(edge, rect.get_center().y), true)
			await _mouse(Vector2(edge, rect.get_center().y), false)
			_mapping_checks.append({"row": name, "kind": "mouse_visible_outer_edge",
				"target": target, "actual": slider.value,
				"passed": is_equal_approx(slider.value, target)})
			slider.set_value_no_signal(0.5)
			await _mouse(Vector2(edge, rect.get_center().y), true)
			var destination: Vector2 = Vector2(start - 10.0 if right else end + 10.0,
				rect.get_center().y)
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.position = destination
			motion.relative = destination - Vector2(edge, rect.get_center().y)
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(motion, true)
			await process_frame
			await _mouse(destination, false)
			_mapping_checks.append({"row": name, "kind": "mouse_outer_edge_drag",
				"target": 1.0 - target, "actual": slider.value,
				"passed": is_equal_approx(slider.value, 1.0 - target)})
		slider.grab_focus()
		for right: bool in [false, true]:
			slider.set_value_no_signal(0.99 if right else 0.01)
			for repeat: int in range(2):
				for pressed: bool in [true, false]:
					var joy: InputEventJoypadButton = InputEventJoypadButton.new()
					joy.button_index = JOY_BUTTON_DPAD_RIGHT if right else JOY_BUTTON_DPAD_LEFT
					joy.pressed = pressed
					Input.parse_input_event(joy)
					await process_frame
			_mapping_checks.append({"row": name, "kind": "joypad_endpoint_clamp",
				"target": 1.0 if right else 0.0, "actual": slider.value,
				"passed": is_equal_approx(slider.value, 1.0 if right else 0.0)})
	for check: Dictionary in _mapping_checks:
		assert(bool(check.passed), JSON.stringify(check))
	_page.call("fill", proposal)
	root.gui_release_focus()
	await process_frame


func _mouse(point: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)
	await process_frame


func _check_captions(proposal: Dictionary) -> void:
	for name: String in ["Flash", "Fullscreen", "Guidance"]:
		var row: Control = _page.get_node("%" + name) as Control
		var toggle: CheckButton = row.get_node("Toggle") as CheckButton
		var caption: Label = row.get_node("Title/Caption") as Label
		var bounds: Rect2 = toggle.get_global_rect()
		_caption_checks.append({"row": name, "kind": "caption_clear_of_hit_target",
			"passed": not caption.get_global_rect().intersects(bounds)})
		for ratio: float in [0.15, 0.5, 0.85]:
			var point: Vector2 = Vector2(lerpf(bounds.position.x, bounds.end.x, ratio),
				bounds.get_center().y - 4.0)
			var passed: bool = true
			for initial: bool in [false, true]:
				row.call("fill", {name.to_lower(): initial})
				var before: int = _commands.size()
				await _mouse(point, true)
				await _mouse(point, false)
				passed = passed and toggle.button_pressed != initial
				passed = passed and _commands.size() == before + 1
			_caption_checks.append({"row": name, "kind": "mouse_toggle_both_states",
				"ratio": ratio, "passed": passed})
		for device: int in [0, 3]:
			toggle.grab_focus()
			row.call("fill", {name.to_lower(): false})
			var before: int = _commands.size()
			for pressed: bool in [true, false]:
				var accept: InputEventJoypadButton = InputEventJoypadButton.new()
				accept.device = device
				accept.button_index = JOY_BUTTON_A
				accept.pressed = pressed
				assert(accept.is_action("ui_accept"))
				Input.parse_input_event(accept)
				await process_frame
			_caption_checks.append({"row": name, "kind": "joypad_accept",
				"device": device, "passed": toggle.button_pressed
					and _commands.size() == before + 1 and root.gui_get_focus_owner() == toggle})
		toggle.grab_focus()
		var next_path: NodePath = toggle.focus_neighbor_bottom
		var next_control: Control = toggle.get_node(next_path) as Control
		for pressed: bool in [true, false]:
			var joy: InputEventJoypadButton = InputEventJoypadButton.new()
			joy.button_index = JOY_BUTTON_DPAD_DOWN
			joy.pressed = pressed
			Input.parse_input_event(joy)
			await process_frame
		_caption_checks.append({"row": name, "kind": "joypad_focus_navigation",
			"passed": root.gui_get_focus_owner() == next_control})
	for check: Dictionary in _caption_checks:
		assert(bool(check.passed), JSON.stringify(check))
	_page.call("fill", proposal)
	root.gui_release_focus()
	await process_frame
