extends SceneTree
## Deterministic standalone upgrade view fixture; not a natural run or balance test.

const PAGE: String = "res://ui/level_up/reference_upgrade/reference_upgrade.tscn"
const FIXTURE: Array[Dictionary] = [
	{"id": "firefly", "name": "萤弹", "kind": "art", "level": 2,
		"effect": {"primary": {"label": "威力", "before": 13.0, "after": 17.55}}},
	{"id": "orbit", "name": "日轮", "kind": "awaken", "level": 5,
		"effect": {"primary": {"label": "威力", "before": 31.2, "after": 56.16}}},
	{"id": "long_wick", "name": "长明芯", "kind": "wick", "level": 3,
		"effect": {"primary": {"label": "光域", "before": 100.0, "after": 108.0}}}
]

var _page: Control
var _out: String
var _commands: Array[Dictionary] = []
var _checks: Array[Dictionary] = []
var _captures: Array[Dictionary] = []
var _candidate: bool


func _initialize() -> void:
	_out = OS.get_environment("UPGRADE_CAPTURE_OUT")
	_candidate = OS.get_environment("UPGRADE_CANDIDATE") == "1"
	call_deferred("_run")


func _run() -> void:
	assert(not _out.is_empty())
	_page = (load(PAGE) as PackedScene).instantiate() as Control
	_page.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.add_child(_page)
	current_scene = _page
	_page.command_requested.connect(_command)
	_move_mouse(Vector2.ZERO)
	_page.fill(FIXTURE, 1)
	root.gui_release_focus()
	await _capture("neutral")
	_page.focus_default()
	await _capture("focus_first")
	_key(KEY_RIGHT)
	await process_frame
	_check_focus("Second")
	await _capture("focus_second")
	_key(KEY_RIGHT)
	await process_frame
	_check_focus("Third")
	await _capture("focus_third")
	for count: int in [0, 1, 9, 10, 99]:
		_page.fill(FIXTURE, count)
		root.gui_release_focus()
		await _capture("count_%02d" % count)
		if _candidate:
			(_page.get_node("Footer/Reroll/Count") as CanvasItem).hide()
			await _capture("count_%02d_without_text" % count)
			(_page.get_node("Footer/Reroll/Count") as CanvasItem).show()
		var reroll: Button = _page.get_node("Footer/Reroll") as Button
		var before: int = _commands.size()
		if count == 0:
			_click(reroll.get_global_rect().get_center())
			await process_frame
			assert(_commands.size() == before and reroll.disabled)
		else:
			reroll.grab_focus(true)
			await _capture("reroll_focus_%02d" % count)
			_key(KEY_ENTER)
			await process_frame
			_expect_command(before, "reroll", "")
			_key(KEY_ENTER)
			assert(_commands.size() == before + 1)
		_checks.append({"kind": "real_count_and_reroll", "count": count, "passed": true})
		_move_mouse(Vector2.ZERO)
	for code: Key in [KEY_ENTER, KEY_SPACE]:
		for index: int in range(3):
			_page.fill(FIXTURE, 1)
			for step: int in range(index):
				_key(KEY_RIGHT)
				await process_frame
			_check_focus(["First", "Second", "Third"][index])
			var before: int = _commands.size()
			_key(code)
			await process_frame
			_expect_command(before, "upgrade", str(index))
			_key(code)
			assert(_commands.size() == before + 1)
			_checks.append({"kind": "keyboard_select", "key": code,
				"index": index, "passed": true})
	for device: int in [0, 3]:
		for index: int in range(3):
			_page.fill(FIXTURE, 1)
			for step: int in range(index):
				_joy(JOY_BUTTON_DPAD_RIGHT, device)
				await process_frame
			_check_focus(["First", "Second", "Third"][index])
			var before: int = _commands.size()
			_joy(JOY_BUTTON_A, device)
			await process_frame
			_expect_command(before, "upgrade", str(index))
			_checks.append({"kind": "joypad_select", "device": device,
				"index": index, "passed": true})
	_page.fill(FIXTURE, 1)
	_key(KEY_DOWN)
	await process_frame
	assert(root.gui_get_focus_owner() == _page.get_node("Footer/Reroll"))
	_key(KEY_RIGHT)
	await process_frame
	assert(root.gui_get_focus_owner() == _page.get_node("Footer/Skip"))
	var before_skip: int = _commands.size()
	_key(KEY_ENTER)
	await process_frame
	_expect_command(before_skip, "skip", "")
	_page.fill(FIXTURE, 1)
	(_page.get_node("Footer/Skip") as Control).grab_focus(true)
	_key(KEY_UP)
	await process_frame
	_check_focus("Third")
	_checks.append({"kind": "footer_navigation_and_skip", "passed": true})
	for index: int in range(3):
		_page.fill(FIXTURE, 1)
		root.gui_release_focus()
		var card: Button = _page.get_node("Cards").get_child(index) as Button
		_move_mouse(card.get_global_rect().get_center())
		await process_frame
		await _capture("hover_%d" % index)
		var before: int = _commands.size()
		_click(card.get_global_rect().get_center())
		await process_frame
		_expect_command(before, "upgrade", str(index))
		_move_mouse(Vector2.ZERO)
		await process_frame
		_checks.append({"kind": "mouse_hover_select", "index": index, "passed": true})
	var unavailable: Array[Dictionary] = FIXTURE.duplicate(true)
	unavailable[0]["available"] = false
	_page.fill(unavailable, 0)
	_check_focus("Second")
	root.gui_release_focus()
	var before_disabled: int = _commands.size()
	_click((_page.get_node("Cards/First") as Control).get_global_rect().get_center())
	await process_frame
	assert(_commands.size() == before_disabled)
	if _candidate:
		assert(float((_page.get_node("Cards/First/Frame") as CanvasItem).material
			.get_shader_parameter("focus_amount")) == 0.0)
	_move_mouse(Vector2.ZERO)
	await _capture("disabled_first")
	_page.fill(FIXTURE, -1)
	assert((_page.get_node("Footer/Reroll/Count") as Label).text == "0")
	assert((_page.get_node("Footer/Reroll") as Button).disabled)
	_page.hide()
	var before_hidden: int = _commands.size()
	_key(KEY_ENTER)
	await process_frame
	assert(_commands.size() == before_hidden)
	_checks.append({"kind": "unavailable_negative_hidden", "passed": true})
	var report: Dictionary = {"scene": PAGE, "source": "Real standalone Godot renderer",
		"fixture": FIXTURE, "seed": null, "window": [root.size.x, root.size.y],
		"filter": _page.texture_filter, "user_dir": OS.get_user_data_dir(),
		"checks": _checks, "captures": _captures, "candidate": _candidate,
		"limitations": "Controlled UI fixture, not natural gameplay or performance evidence"}
	var file: FileAccess = FileAccess.open(_out.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	_page.queue_free()
	await process_frame
	_page = null
	await root.get_node("AudioManager").call("shutdown")
	quit()


func _capture(label: String) -> void:
	for frame: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(_out.path_join(label + ".png")) == OK)
	var controls: Array[Dictionary] = []
	_collect(_page, controls)
	var count: Label = _page.get_node("Footer/Reroll/Count") as Label
	var font: Font = count.get_theme_font("font")
	var glyph: Vector2 = font.get_string_size(count.text, HORIZONTAL_ALIGNMENT_LEFT,
		-1.0, count.get_theme_font_size("font"))
	_captures.append({"label": label, "controls": controls, "count": count.text,
		"glyph_size": [glyph.x, glyph.y], "count_size": [count.size.x, count.size.y],
		"focus": str(root.gui_get_focus_owner().get_path())
			if root.gui_get_focus_owner() != null else ""})


func _collect(node: Node, output: Array[Dictionary]) -> void:
	if node is Control:
		var control: Control = node as Control
		var rect: Rect2 = control.get_global_rect()
		output.append({"path": str(_page.get_path_to(control)), "type": control.get_class(),
			"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"visible": control.is_visible_in_tree()})
	for child: Node in node.get_children():
		_collect(child, output)


func _check_focus(name: String) -> void:
	assert(root.gui_get_focus_owner() == _page.get_node("Cards/" + name))
	if _candidate:
		var materials: Array[ShaderMaterial] = []
		for card: Node in _page.get_node("Cards").get_children():
			var material: ShaderMaterial = (card.get_node("Frame") as CanvasItem).material
			assert(not materials.has(material))
			materials.append(material)
			assert((float(material.get_shader_parameter("focus_amount")) > 0.0)
				== (str(card.name) == name))


func _expect_command(before: int, action: String, value: String) -> void:
	assert(_commands.size() == before + 1)
	assert(_commands[-1] == {"action": action, "value": value})


func _command(action: String, value: String) -> void:
	_commands.append({"action": action, "value": value})


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.device = InputEvent.DEVICE_ID_KEYBOARD
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _joy(button: JoyButton, device: int) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = device
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)


func _move_mouse(point: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	root.push_input(event, true)


func _click(point: Vector2) -> void:
	_move_mouse(point)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
