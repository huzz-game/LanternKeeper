extends "res://tests/test_case.gd"

const SLIDER: String = "res://ui/menus/reference_options/settings_slider_row.tscn"
const TOGGLE: String = "res://ui/menus/reference_options/settings_toggle_row.tscn"


func test_slider_fill_is_silent_and_percentage_tracks_real_value() -> void:
	var row: Control = add_scene(SLIDER) as Control
	watch_signals(row)
	var slider: HSlider = row.get_node("Slider") as HSlider
	var label: Label = row.get_node("Heading/Percentage") as Label
	row.call("fill", {"master": 0.37})
	assert_almost_eq(slider.value, 0.37)
	assert_eq(label.text, "37%")
	row.call("fill", {"master": 2.0})
	assert_eq(label.text, "100%")
	assert_signal_not_emitted(row, "command_requested")
	slider.value = 0.65
	assert_eq(label.text, "65%")
	assert_signal_emitted_with(row, "command_requested", ["master", "0.65"])


func test_all_slider_actions_keep_normalized_contract() -> void:
	var row: Control = add_scene(SLIDER) as Control
	var slider: HSlider = row.get_node("Slider") as HSlider
	watch_signals(row)
	for action: String in ["master", "music", "effects", "shake"]:
		row.set("action", action)
		row.call("fill", {action: 0.2})
		slider.value = 0.5
		assert_signal_emitted_with(row, "command_requested", [action, "0.5"])
	assert_signal_emit_count(row, "command_requested", 4)
	row.call("focus_default")
	assert_true(slider.has_focus())


func test_toggle_fill_is_silent_and_all_actions_emit_boolean_strings() -> void:
	var row: Control = add_scene(TOGGLE) as Control
	var toggle: CheckButton = row.get_node("Toggle") as CheckButton
	watch_signals(row)
	for action: String in ["flash", "fullscreen", "guidance"]:
		row.set("action", action)
		row.call("fill", {action: true})
		assert_true(toggle.button_pressed)
		assert_eq(toggle.accessibility_name, "开启")
		assert_true((toggle.get_node("OnText") as Label).visible)
		toggle.button_pressed = false
		assert_eq(toggle.accessibility_name, "关闭")
		assert_true((toggle.get_node("OffText") as Label).visible)
		assert_signal_emitted_with(row, "command_requested", [action, "0"])
		toggle.button_pressed = true
		assert_signal_emitted_with(row, "command_requested", [action, "1"])
	assert_signal_emit_count(row, "command_requested", 6)
	row.call("focus_default")
	assert_true(toggle.has_focus())


func test_keyboard_can_adjust_focused_slider() -> void:
	var row: Control = add_scene(SLIDER) as Control
	var slider: HSlider = row.get_node("Slider") as HSlider
	row.call("fill", {"master": 0.4})
	row.call("focus_default")
	watch_signals(row)
	var event: InputEventKey = InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.keycode = KEY_RIGHT
	event.pressed = true
	get_viewport().push_input(event, true)
	assert_gt(slider.value, 0.4)
	assert_signal_emitted(row, "command_requested")
	event = InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.keycode = KEY_RIGHT
	event.pressed = false
	get_viewport().push_input(event, true)
