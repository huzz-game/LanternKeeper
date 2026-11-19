extends "res://tests/test_case.gd"
## Regression gates for persistence feedback and the settings integration.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")

var _profile_before: Dictionary = {}
var _readonly_before: bool = false
var _error_before: String = ""
var _guidance_before: bool = true


func before_each() -> void:
	_profile_before = NightProfile.payload().duplicate(true)
	_readonly_before = NightProfile.read_only
	_error_before = NightProfile.last_error
	_guidance_before = Settings.first_night_guidance


func after_each() -> void:
	NightProfile.apply_payload(_profile_before)
	NightProfile.read_only = _readonly_before
	NightProfile.last_error = _error_before
	Settings.first_night_guidance = _guidance_before
	get_tree().paused = false


func test_failed_save_stays_on_results_and_retry_settles_once() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(1234)
	NightProfile.read_only = true
	NightProfile.last_error = "未来版本保护测试"
	app._show_result(true, false)
	assert_false(app.session.settled)
	assert_false(str(app.ui.get_result_data().save_status).contains("已存档"))
	assert_true(str(app.ui.get_result_data().save_status).contains("尚未保存"))
	var model: NightSession = app.session
	app._on_command_requested("retry", "")
	assert_eq(app.page, "result")
	assert_eq(app.session, model)
	assert_eq(NightProfile.runs, int(_profile_before.runs))
	NightProfile.read_only = false
	app._on_command_requested("return", "")
	assert_true(model.settled)
	assert_eq(app.page, "menu")
	assert_eq(NightProfile.runs, int(_profile_before.runs) + 1)
	app._on_command_requested("return", "")
	assert_eq(NightProfile.runs, int(_profile_before.runs) + 1)


func test_key_settings_preserve_paused_run_and_close_to_options() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(4321)
	app._pause()
	app._on_command_requested("settings", "")
	app._on_command_requested("key_bindings", "")
	assert_true(app.input_settings.visible)
	assert_true(get_tree().paused)
	assert_false(app.world.running)
	app.input_settings.call("_on_back_pressed")
	assert_false(app.input_settings.visible)
	assert_eq(app.page, "settings")
	assert_true(get_tree().paused)
	app._on_command_requested("settings_back", "")
	assert_eq(app.page, "pause")
	app._resume()
	assert_eq(app.page, "hud")
	assert_false(get_tree().paused)


func test_gamepad_accept_toggles_focused_setting_through_real_input() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app._on_command_requested("settings", "")
	await get_tree().process_frame
	var row: Node = app.ui.options_view.get_node("%Guidance")
	var toggle: CheckButton = row.get_node("Toggle") as CheckButton
	toggle.grab_focus()
	var before: bool = Settings.first_night_guidance
	for device: int in [0, 3]:
		for pressed: bool in [true, false]:
			var event: InputEventJoypadButton = InputEventJoypadButton.new()
			event.device = device
			event.button_index = JOY_BUTTON_A
			event.pressed = pressed
			assert_true(event.is_action("ui_accept"))
			get_viewport().push_input(event, true)
			Input.flush_buffered_events()
		await get_tree().process_frame
		before = not before
		assert_eq(Settings.first_night_guidance, before)
		assert_eq(toggle.button_pressed, before)
		assert_eq(app.page, "settings")


func test_recipes_are_available_before_first_discovery() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	NightProfile.discoveries.clear()
	app._show_codex()
	assert_true(app.ui.codex.text.contains("萤河"))
	assert_true(app.ui.codex.text.contains("五级"))
	assert_true(app.ui.codex.text.contains("灯桩结界"))
	app.start_run(5138)
	var firefly: Dictionary = CONTENT.find_entry(CONTENT.arts, "firefly")
	app.session.arts["firefly"] = 4
	assert_false(app.session.can_awaken_art(firefly))
	app.session.arts["firefly"] = 5
	assert_true(app.session.can_awaken_art(firefly))
	app.session.awakened["firefly"] = true
	assert_false(app.session.can_awaken_art(firefly))


func test_guidance_only_counts_successful_casts_and_can_be_disabled() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	Settings.first_night_guidance = true
	app.start_run(8712)
	assert_true(app._guide.is_active())
	app._use_active()
	assert_eq(app._guide_active_uses, 1)
	app._use_active()
	assert_eq(app._guide_active_uses, 1, "Cooling down must not count as another cast")
	app.world.active_left = 0.0
	app.session.fuel = 0.0
	app._use_active()
	assert_eq(app._guide_active_uses, 1, "An empty lantern must not count as a cast")
	app._on_command_requested("guidance", "0")
	assert_false(app._guide.is_active())
	assert_false(Settings.first_night_guidance)


func test_prepare_respects_map_identity_and_unlock_state() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	NightProfile.wins = 0
	app._show_prepare()
	app._on_command_requested("map", "crystal")
	assert_eq(app.selected_map, "meadow")
	NightProfile.wins = 1
	app._on_command_requested("map", "crystal")
	assert_eq(app.selected_map, "crystal")
	app._on_command_requested("map", "crystal")
	assert_eq(app.selected_map, "crystal", "Selecting the same map must not toggle it")
	app._on_command_requested("map", "unknown")
	assert_eq(app.selected_map, "crystal")
	app._on_command_requested("map", "meadow")
	assert_eq(app.selected_map, "meadow")
	assert_eq(app.page, "prepare")


func test_upgrade_view_uses_real_choices_and_resumes_after_selection() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(2941)
	app.session.pending_levels = 1
	app._on_choices_requested()
	var overlay: Control = app.ui.get_node("Upgrade") as Control
	assert_true(get_tree().paused)
	assert_false(app.world.running)
	var rerolls_before: int = app.session.rerolls
	overlay.get_node("Footer/Reroll").pressed.emit()
	assert_eq(app.session.rerolls, rerolls_before - 1)
	assert_eq(app.page, "upgrade")
	var first: Dictionary = app._choices[0]
	var expected_name: String = str(first.awaken) if first.kind == "awaken" else str(first.name)
	assert_eq(overlay.get_node("Cards/First/Name").text, expected_name)
	overlay.get_node("Cards/First").pressed.emit()
	assert_eq(app.session.pending_levels, 0)
	assert_eq(app.page, "hud")
	assert_false(get_tree().paused)
	assert_true(app.world.running)


func test_failed_save_offers_explicit_exit_without_granting_rewards() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(7821)
	var model: NightSession = app.session
	NightProfile.read_only = true
	NightProfile.last_error = "未来版本保护测试"
	app._show_result(true, false)
	assert_true(app.ui.result_action_control("discard_unsaved").visible)
	assert_false(model.settled)
	app.ui.result_action_control("discard_unsaved").pressed.emit()
	assert_eq(app.page, "menu")
	assert_false(model.settled)
	assert_eq(NightProfile.runs, int(_profile_before.runs))
	assert_eq(NightProfile.stardust, int(_profile_before.stardust))
	assert_true(NightProfile.read_only)


func test_actual_hud_supports_move_and_skill_touches_then_clears_on_pause() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.ui.touch_controls.set("force_show", true)
	app.start_run(2618)
	await get_tree().process_frame
	var stick: Control = app.ui.touch_controls
	var point: Vector2 = stick.get_global_rect().position + Vector2(134, 80)
	var flare: Node2D = app.ui.touch_actions.get_node("Flare") as Node2D
	var flare_point: Vector2 = flare.get_global_transform_with_canvas().origin
	assert_true(stick.is_visible_in_tree())
	assert_true(app.ui.touch_actions.is_visible_in_tree())
	_send_touch(0, point, true)
	assert_gt(Input.get_action_strength(&"move_right"), 0.7)
	_send_touch(1, flare_point, true)
	await get_tree().process_frame
	assert_gt(app.world.active_left, 0.0, "The actual HUD touch must cast the skill")
	assert_gt(Input.get_action_strength(&"move_right"), 0.7)
	app._pause()
	await get_tree().process_frame
	assert_false(stick.is_visible_in_tree())
	assert_false(app.ui.touch_actions.is_visible_in_tree())
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)
	_send_touch(0, point, false)
	_send_touch(1, flare_point, false)
	app._resume()
	await get_tree().process_frame
	assert_true(stick.is_visible_in_tree())
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)


func _send_touch(index: int, position: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)
	Input.flush_buffered_events()


func test_equipment_view_preserves_identity_and_actual_awakened_description() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(3619)
	app.session.arts.assign({"firefly": 5})
	app.session.wicks.assign({"burn": 2, "pull": 1})
	app.session.awakened.assign({"firefly": true})
	var arts: Array[Dictionary] = app._equipment_entries(app.session.arts, "art")
	var wicks: Array[Dictionary] = app._equipment_entries(app.session.wicks, "wick")
	assert_eq(arts[0].id, "firefly")
	assert_eq(arts[0].name, "萤河")
	assert_eq(arts[0].rank, 5)
	assert_true(arts[0].awakened)
	assert_true(str(arts[0].description).contains("经验"))
	assert_eq(wicks[0].id, "burn")
	assert_eq(wicks[0].rank, 2)
	assert_false(wicks[0].awakened)
	assert_eq(wicks[1].id, "pull")
	assert_ne(NightIcons.texture_for(arts[0].id), NightIcons.texture_for(wicks[0].id))


func test_cancel_closes_one_layer_and_restores_the_opening_control() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(4176)
	app._pause()
	var settings_button: Button = app.ui.get_node("Pause/VBox/SettingsButton") as Button
	settings_button.grab_focus()
	settings_button.pressed.emit()
	assert_eq(app.page, "settings")
	_send_cancel(false)
	await get_tree().process_frame
	assert_eq(app.page, "pause")
	assert_true(get_tree().paused)
	assert_eq(get_viewport().gui_get_focus_owner(), settings_button)
	settings_button.pressed.emit()
	var binding_button: Button = app.ui.settings_action_control("key_bindings")
	binding_button.grab_focus()
	binding_button.pressed.emit()
	app.input_settings.up_button.pressed.emit()
	_send_cancel(true)
	await get_tree().process_frame
	assert_true(app.input_settings.visible, "First cancel only cancels capture")
	assert_eq(app.input_settings._capturing, &"")
	_send_cancel(true)
	await get_tree().process_frame
	assert_false(app.input_settings.visible)
	assert_eq(app.page, "settings", "Cancel must not pass through into the next layer")
	assert_eq(get_viewport().gui_get_focus_owner(), binding_button)
	_send_cancel(true)
	await get_tree().process_frame
	assert_eq(app.page, "pause")
	assert_true(get_tree().paused)
	assert_eq(get_viewport().gui_get_focus_owner(), settings_button)
	_send_cancel(true)
	await get_tree().process_frame
	assert_eq(app.page, "hud")
	assert_false(get_tree().paused)
	app._show_result(false, true)
	_send_cancel(true)
	await get_tree().process_frame
	assert_eq(app.page, "result", "Cancel cannot discard or settle a run")
	assert_false(app.session.settled)


func _send_cancel(gamepad: bool) -> void:
	for pressed: bool in [true, false]:
		var event: InputEvent
		if gamepad:
			var button: InputEventJoypadButton = InputEventJoypadButton.new()
			button.button_index = JOY_BUTTON_B
			button.pressed = pressed
			event = button
		else:
			var key: InputEventKey = InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.physical_keycode = KEY_ESCAPE
			key.pressed = pressed
			event = key
		get_viewport().push_input(event, true)
		Input.flush_buffered_events()


func test_menu_children_restore_focus_and_upgrade_cancel_cannot_skip_choice() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	for button_name: String in ["Shop", "Book", "Settings"]:
		var opener: Button = app.ui.get_node("Menu/Actions/" + button_name) as Button
		opener.grab_focus()
		opener.pressed.emit()
		assert_ne(app.page, "menu")
		_send_cancel(true)
		await get_tree().process_frame
		assert_eq(app.page, "menu")
		assert_eq(get_viewport().gui_get_focus_owner(), opener)
	app.start_run(4177)
	app.session.pending_levels = 1
	app._on_choices_requested()
	var choices_before: Array[Dictionary] = app._choices.duplicate(true)
	var rerolls_before: int = app.session.rerolls
	_send_cancel(true)
	await get_tree().process_frame
	assert_eq(app.page, "upgrade")
	assert_eq(app.session.pending_levels, 1)
	assert_eq(app.session.rerolls, rerolls_before)
	assert_eq(app._choices, choices_before)
	assert_true(get_tree().paused)


func test_upgrade_hides_battle_hud_and_restores_it_after_choice() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(4178)
	app.session.pending_levels = 1
	app._on_choices_requested()
	assert_eq(app.page, "upgrade")
	assert_true(get_tree().paused)
	assert_false(app.ui.get_node("HUD").is_visible_in_tree())
	assert_false(app.ui.skill_button.is_visible_in_tree())
	var elapsed: float = app.session.elapsed
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(app.session.elapsed, elapsed)
	(app.ui.get_node("Upgrade/Cards/First") as Button).pressed.emit()
	assert_eq(app.page, "hud")
	assert_false(get_tree().paused)
	assert_true(app.ui.get_node("HUD").is_visible_in_tree())
	assert_true(app.ui.skill_button.is_visible_in_tree())
