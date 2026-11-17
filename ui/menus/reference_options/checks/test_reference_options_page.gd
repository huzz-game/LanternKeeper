extends "res://tests/test_case.gd"

const PAGE: String = "res://ui/menus/reference_options/reference_options.tscn"


func test_fill_preserves_model_and_emits_no_commands() -> void:
	var page: Control = add_scene(PAGE) as Control
	watch_signals(page)
	var previous_volume: float = Settings.master_volume
	page.call("fill", {"master": 0.23, "music": 0.42, "effects": 0.71, "shake": 0.15,
		"flash": true, "fullscreen": false, "guidance": false})
	var master: Control = page.get_node("%Master") as Control
	assert_eq(master.get_node("Heading/Percentage").get("text"), "23%")
	assert_eq(page.get_node("%Music").get_node("Slider").get("value"), 0.42)
	assert_eq(page.get_node("%Guidance").get_node("Toggle").get("button_pressed"), false)
	assert_almost_eq(Settings.master_volume, previous_volume)
	assert_signal_not_emitted(page, "command_requested")


func test_all_rows_and_buttons_forward_host_contract() -> void:
	var page: Control = add_scene(PAGE) as Control
	watch_signals(page)
	for row_name: String in ["Master", "Music", "Effects", "Shake"]:
		var row: Control = page.get_node("%" + row_name) as Control
		var slider: HSlider = row.get_node("Slider") as HSlider
		slider.value = 0.49
		assert_signal_emitted_with(page, "command_requested", [row_name.to_lower(), "0.49"])
	for row_name: String in ["Flash", "Fullscreen", "Guidance"]:
		var toggle: CheckButton = page.get_node("%" + row_name).get_node("Toggle") as CheckButton
		toggle.set_pressed_no_signal(false)
		toggle.button_pressed = true
		assert_signal_emitted_with(page, "command_requested", [row_name.to_lower(), "1"])
	(page.get_node("%KeyBindings") as Button).pressed.emit()
	assert_signal_emitted_with(page, "command_requested", ["key_bindings", ""])
	(page.get_node("%Close") as Button).pressed.emit()
	assert_signal_emitted_with(page, "command_requested", ["settings_back", ""])
	assert_signal_emit_count(page, "command_requested", 9)


func test_focus_chain_is_closed_and_covers_all_nine_inputs() -> void:
	var page: Control = add_scene(PAGE) as Control
	page.call("focus_default")
	var first: Control = get_viewport().gui_get_focus_owner()
	var current: Control = first
	var visited: Array[Control] = []
	for index: int in range(9):
		assert_false(visited.has(current))
		visited.append(current)
		assert_eq(current.focus_mode, Control.FOCUS_ALL)
		var next: Control = current.get_node(current.focus_next) as Control
		assert_eq(next.get_node(next.focus_previous), current)
		current = next
	assert_eq(current, first)
	assert_eq(visited.size(), 9)
