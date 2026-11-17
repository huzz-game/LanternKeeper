extends "res://tests/test_case.gd"

const SCENE: String = "res://ui/menus/reference_prepare/reference_prepare.tscn"


func test_fill_preserves_input_and_displays_locked_long_night() -> void:
	var view: Control = add_scene(SCENE) as Control
	var data: Dictionary = {
		"heroes": [
			{"id": "ah_ying", "name": "阿萤", "owned": true, "selected": false},
			{"id": "hua_ling", "name": "花铃", "owned": true, "selected": false},
			{"id": "xing_chuan", "name": "星川", "owned": false, "selected": true,
				"subtitle": "星灯术士", "passive": "测试天赋", "cost": 250},
			{"id": "tong_hu", "name": "铜壶", "owned": false, "selected": false}],
		"map_id": "crystal", "map_name": "晶石洞", "crystal_unlocked": false,
		"depth": 7, "mode": "长夜", "can_start": false,
		"active": "星落", "ultimate": "星河", "character_detail": "完整技能详情"}
	var original: Dictionary = data.duplicate(true)
	watch_signals(view)
	view.call("fill", data)
	assert_eq(data, original)
	assert_signal_emit_count(view, "command_requested", 0)
	assert_eq((view.get_node("Canvas/HeroTitle") as Label).text, "星川 · 星灯术士")
	assert_eq((view.get_node("Canvas/Details/Active/Text") as Label).text, "星落")
	assert_true((view.get_node("Canvas/HeroTwo/Lock") as Label).visible)
	assert_true((view.get_node("Canvas/Maps/Crystal/Lock") as Label).visible)
	assert_true((view.get_node("Canvas/Maps/Crystal") as Button).button_pressed)
	assert_true((view.get_node("Canvas/Depart") as Button).disabled)
	assert_string_contains((view.get_node("Canvas/RunOptions/Depth") as Button).text, "7")
	assert_string_contains((view.get_node("Canvas/RunOptions/Mode") as Button).text, "长夜")


func test_static_connections_emit_controller_intents() -> void:
	var view: Control = add_scene(SCENE) as Control
	watch_signals(view)
	(view.get_node("Canvas/HeroTwo") as Button).pressed.emit()
	assert_signal_emitted_with(view, "command_requested", ["hero", "xing_chuan"])
	(view.get_node("Canvas/Maps/Meadow") as Button).pressed.emit()
	assert_signal_emit_count(view, "command_requested", 1)
	(view.get_node("Canvas/Maps/Crystal") as Button).pressed.emit()
	assert_signal_emitted_with(view, "command_requested", ["map", "crystal"])
	assert_true((view.get_node("Canvas/Maps/Meadow") as Button).button_pressed)
	for action: String in ["depth", "mode", "start", "menu"]:
		var paths: Dictionary = {"depth": "RunOptions/Depth", "mode": "RunOptions/Mode",
			"start": "Depart", "menu": "Back"}
		(view.get_node("Canvas/" + str(paths[action])) as Button).pressed.emit()
		assert_signal_emitted_with(view, "command_requested", [action, ""])
	assert_signal_emit_count(view, "command_requested", 6)


func test_departure_focus_uses_button_shape_and_preserves_controller_intent() -> void:
	var view: Control = add_scene(SCENE) as Control
	var depart: Button = view.get_node("Canvas/Depart") as Button
	var focus_shape: TextureRect = depart.get_node("FocusShape") as TextureRect
	assert_true(depart.has_focus())
	assert_true(focus_shape.visible)
	assert_true(focus_shape.show_behind_parent)
	assert_eq(focus_shape.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	depart.release_focus()
	assert_false(focus_shape.visible)
	depart.grab_focus()
	assert_true(focus_shape.visible)
	watch_signals(view)
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		get_viewport().push_input(event, true)
		Input.flush_buffered_events()
	await get_tree().process_frame
	assert_signal_emit_count(view, "command_requested", 1)
	assert_signal_emitted_with(view, "command_requested", ["start", ""])
