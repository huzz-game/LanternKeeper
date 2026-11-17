extends "res://tests/test_case.gd"
## Binding conflicts, persistence and modal cancellation without touching player saves.

const TEST_PATH: String = "user://input_bindings_test.cfg"

var _previous: Dictionary[StringName, Array] = {}
var _bindings: Dictionary[StringName, int] = {}


func before_each() -> void:
	_bindings = Settings.keyboard_bindings.duplicate()
	for action: StringName in Settings.REBIND_ACTIONS:
		_previous[action] = InputMap.action_get_events(action)
	Settings.reset_keyboard(false)


func after_each() -> void:
	Settings.keyboard_bindings = _bindings
	for action: StringName in _previous:
		InputMap.action_erase_events(action)
		for event: InputEvent in _previous[action]:
			InputMap.action_add_event(action, event)
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(TEST_PATH)


func test_keyboard_rebind_preserves_gamepad_and_removes_old_keys() -> void:
	var before: int = _gamepad_events(&"move_up")
	assert_gt(before, 0)
	assert_eq(Settings.rebind_key(&"move_up", KEY_I, false), "")
	assert_eq(_gamepad_events(&"move_up"), before)
	assert_eq(Settings.key_label(&"move_up"), "I")
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_W
	assert_false(InputMap.event_is_action(key, &"move_up"))
	key.physical_keycode = KEY_I
	assert_true(InputMap.event_is_action(key, &"move_up"))


func test_duplicate_keys_are_rejected_without_losing_existing_binding() -> void:
	var before: String = Settings.key_label(&"ultimate")
	assert_false(Settings.rebind_key(&"ultimate", KEY_W, false).is_empty())
	assert_eq(Settings.key_label(&"ultimate"), before)
	assert_eq(Settings.key_conflict(&"ultimate", KEY_W), &"move_up")
	assert_true(Settings.keyboard_bindings.is_empty())


func test_invalid_and_modifier_keys_cannot_break_actions() -> void:
	for code: int in [0, -10, 99999999, KEY_ESCAPE, KEY_ALT, KEY_CTRL, KEY_SHIFT]:
		assert_false(Settings.rebind_key(&"flare", code, false).is_empty())
	assert_false(Settings.rebind_key(&"not_a_game_action", KEY_I, false).is_empty())
	assert_true(Settings.keyboard_bindings.is_empty())


func test_saved_swapped_keys_load_as_one_valid_mapping() -> void:
	# Swap through a spare key, matching a user's sequence in the settings screen.
	assert_eq(Settings.rebind_key(&"move_up", KEY_I, false), "")
	assert_eq(Settings.rebind_key(&"move_down", KEY_W, false), "")
	assert_eq(Settings.rebind_key(&"move_up", KEY_S, false), "")
	assert_true(Settings.save_settings(TEST_PATH))
	Settings.reset_keyboard(false)
	Settings.load_settings(TEST_PATH)
	assert_eq(Settings.key_label(&"move_up"), "S")
	assert_eq(Settings.key_label(&"move_down"), "W")
	assert_gt(_gamepad_events(&"move_up"), 0)


func test_corrupted_or_conflicting_config_restores_safe_defaults() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("keyboard", "move_up", KEY_S)
	assert_eq(cfg.save(TEST_PATH), OK)
	Settings.load_settings(TEST_PATH)
	assert_true(Settings.keyboard_bindings.is_empty())
	assert_true(Settings.key_label(&"move_up").contains("W"))
	cfg.set_value("keyboard", "move_up", "invalid")
	assert_eq(cfg.save(TEST_PATH), OK)
	Settings.load_settings(TEST_PATH)
	assert_true(Settings.keyboard_bindings.is_empty())
	assert_true(Settings.key_label(&"pause").contains("Escape"))


func test_restore_defaults_recovers_secondary_keys_and_controller() -> void:
	assert_eq(Settings.rebind_key(&"flare", KEY_I, false), "")
	assert_true(Settings.reset_keyboard(false))
	assert_true(Settings.key_label(&"flare").contains("Space"))
	assert_true(Settings.key_label(&"flare").contains("E"))
	assert_gt(_gamepad_events(&"flare"), 0)
	assert_true(Settings.keyboard_bindings.is_empty())


func test_escape_cancels_capture_before_closing_overlay() -> void:
	var overlay: Control = add_scene("res://ui/input_settings/input_settings.tscn") as Control
	overlay.call("_on_binding_pressed", &"flare")
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.keycode = KEY_ESCAPE
	event.pressed = true
	overlay.call("_input", event)
	assert_true(overlay.visible)
	assert_eq(overlay.get("_capturing"), &"")
	assert_true(Settings.keyboard_bindings.is_empty())
	overlay.call("_input", event)
	assert_false(overlay.visible)


func _gamepad_events(action: StringName) -> int:
	var count: int = 0
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			count += 1
	return count
