extends "res://tests/test_case.gd"


func test_menu_buttons_emit_only_view_intents() -> void:
	var menu: Control = add_scene(
		"res://ui/menus/reference_main_menu/reference_main_menu.tscn") as Control
	watch_signals(menu)
	for entry: Array in [["Play", "prepare"], ["Shop", "shop"],
			["Book", "codex"], ["Settings", "settings"]]:
		var button: Button = menu.get_node("Actions/" + str(entry[0])) as Button
		assert_true(button.is_visible_in_tree())
		assert_false(button.disabled)
		button.pressed.emit()
		assert_signal_emitted_with(menu, "command_requested", [entry[1], ""])
	assert_signal_emit_count(menu, "command_requested", 4)


func test_menu_focus_profile_and_escape_intent() -> void:
	var menu: Control = add_scene(
		"res://ui/menus/reference_main_menu/reference_main_menu.tscn") as Control
	menu.focus_default()
	var play: Button = menu.get_node("Actions/Play") as Button
	assert_true(play.has_focus())
	menu.present_profile(45, 3)
	var amount: Label = menu.get_node("Currency/Amount") as Label
	assert_eq(amount.text, "45")
	assert_true(amount.tooltip_text.contains("3"))
	watch_signals(menu)
	var event: InputEventAction = InputEventAction.new()
	event.action = &"pause"
	event.pressed = true
	menu._unhandled_input(event)
	assert_signal_emitted_with(menu, "command_requested", ["quit", ""])
	menu.hide()
	menu._unhandled_input(event)
	assert_signal_emit_count(menu, "command_requested", 1)
