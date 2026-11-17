extends "res://tests/test_case.gd"
## Regression gates for persistence feedback and the settings integration.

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
	assert_false(app.ui.result_info.text.contains("已存档"))
	assert_true(app.ui.result_info.text.contains("尚未保存"))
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


func test_recipes_are_available_before_first_discovery() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	NightProfile.discoveries.clear()
	app._show_codex()
	assert_true(app.ui.codex.text.contains("萤河"))
	assert_true(app.ui.codex.text.contains("五级"))
	app.start_run(5138)
	var hint: String = app._recipe_hint({"kind": "art", "id": "firefly"})
	assert_true(hint.contains("觉醒搭配"))
	assert_false(hint.contains("✓"))
	app.session.wicks["bottle"] = 1
	assert_true(app._recipe_hint({"kind": "art", "id": "firefly"}).contains("✓"))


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
	assert_true(app.ui.discard_button.visible)
	assert_false(model.settled)
	app.ui.discard_button.pressed.emit()
	assert_eq(app.page, "menu")
	assert_false(model.settled)
	assert_eq(NightProfile.runs, int(_profile_before.runs))
	assert_eq(NightProfile.stardust, int(_profile_before.stardust))
	assert_true(NightProfile.read_only)
