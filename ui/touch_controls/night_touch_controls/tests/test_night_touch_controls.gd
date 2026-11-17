extends "res://tests/test_case.gd"

const SCENE: String = "res://ui/touch_controls/night_touch_controls/night_touch_controls.tscn"
const FIXTURE: String = "res://ui/touch_controls/night_touch_controls/tests/multitouch_fixture.tscn"


func after_each() -> void:
	get_tree().paused = false
	_key(false)
	_joy(0.0)
	_touch(0, Vector2.ZERO, false)
	_touch(1, Vector2.ZERO, false)


func test_touch_release_preserves_keyboard_and_controller() -> void:
	var stick: Control = add_scene(SCENE) as Control
	stick.set("force_show", true)
	await get_tree().process_frame
	var point: Vector2 = stick.get_global_rect().position + Vector2(134, 80)
	_key(true)
	_touch(0, point, true)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 1.0)
	_touch(0, point, false)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 1.0)
	_key(false)
	_joy(0.9)
	_touch(0, point, true)
	_touch(0, point, false)
	assert_gt(Input.get_action_strength(&"move_right"), 0.7)
	_joy(0.0)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)


func test_keyboard_release_preserves_touch_and_second_finger_cannot_steal() -> void:
	var stick: Control = add_scene(SCENE) as Control
	stick.set("force_show", true)
	await get_tree().process_frame
	var origin: Vector2 = stick.get_global_rect().position
	_key(true)
	_touch(0, origin + Vector2(134, 80), true)
	_key(false)
	assert_gt(Input.get_action_strength(&"move_right"), 0.9)
	_touch(1, origin + Vector2(26, 80), true)
	_drag(1, origin + Vector2(26, 80))
	_touch(1, origin + Vector2(26, 80), false)
	assert_gt(Input.get_action_strength(&"move_right"), 0.9)
	assert_almost_eq(Input.get_action_strength(&"move_left"), 0.0)
	_touch(0, origin + Vector2(1000, 80), false)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)


func test_two_fingers_can_move_and_press_skill_simultaneously() -> void:
	var fixture: Control = add_scene(FIXTURE) as Control
	var stick: Control = fixture.get_node("NightTouchControls") as Control
	await get_tree().process_frame
	var point: Vector2 = stick.get_global_rect().position + Vector2(134, 80)
	_touch(0, point, true)
	_touch(1, Vector2(1110, 620), true)
	assert_gt(Input.get_action_strength(&"move_right"), 0.9)
	assert_true(Input.is_action_pressed(&"flare"))
	_touch(1, Vector2(1110, 620), false)
	assert_false(Input.is_action_pressed(&"flare"))
	assert_gt(Input.get_action_strength(&"move_right"), 0.9)
	_touch(1, Vector2(1230, 625), true)
	assert_true(Input.is_action_pressed(&"ultimate"))
	assert_gt(Input.get_action_strength(&"move_right"), 0.9)
	(fixture.get_node("TouchActions") as Node2D).hide()
	assert_false(Input.is_action_pressed(&"ultimate"))
	_touch(1, Vector2(1230, 625), false)
	_touch(0, point, false)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)


func test_pause_focus_and_disable_clear_only_injected_motion() -> void:
	var stick: Control = add_scene(SCENE) as Control
	stick.set("force_show", true)
	await get_tree().process_frame
	var point: Vector2 = stick.get_global_rect().position + Vector2(134, 80)
	_touch(0, point, true)
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)
	assert_false(stick.visible)
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	_touch(0, point, true)
	_key(true)
	stick.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 1.0)
	_key(false)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)
	stick.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_touch(0, point, true)
	stick.call("set_gameplay_enabled", false)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)
	assert_false(stick.visible)


func test_destroy_reuses_neutral_device_and_keeps_physical_key() -> void:
	var stick: Control = add_scene(SCENE) as Control
	stick.set("force_show", true)
	await get_tree().process_frame
	var count: int = InputMap.action_get_events(&"move_right").size()
	_touch(0, stick.get_global_rect().position + Vector2(134, 80), true)
	_key(true)
	stick.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(InputMap.action_get_events(&"move_right").size(), count)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 1.0)
	_key(false)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)
	var replacement: Control = add_scene(SCENE) as Control
	replacement.set("force_show", true)
	await get_tree().process_frame
	assert_eq(InputMap.action_get_events(&"move_right").size(), count)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)


func test_canceled_touch_and_outside_drag_are_bounded() -> void:
	var stick: Control = add_scene(SCENE) as Control
	stick.set("force_show", true)
	await get_tree().process_frame
	var origin: Vector2 = stick.get_global_rect().position
	_touch(0, origin + Vector2(134, 80), true)
	assert_gt(Input.get_action_strength(&"move_right"), 0.9)
	_drag(0, origin + Vector2(1000, 80))
	assert_almost_eq(Input.get_action_strength(&"move_right"), 1.0)
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = 0
	event.position = origin + Vector2(1000, 80)
	event.canceled = true
	get_viewport().push_input(event, true)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)
	_drag(0, origin + Vector2(134, 80))
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)


func test_creation_preserves_held_physical_key() -> void:
	_key(true)
	var stick: Control = add_scene(SCENE) as Control
	stick.set("force_show", true)
	await get_tree().process_frame
	assert_almost_eq(Input.get_action_strength(&"move_right"), 1.0)
	_key(false)
	assert_almost_eq(Input.get_action_strength(&"move_right"), 0.0)


func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)
	Input.flush_buffered_events()


func _drag(index: int, position: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = position
	get_viewport().push_input(event, true)
	Input.flush_buffered_events()


func _key(pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.device = InputEvent.DEVICE_ID_KEYBOARD
	event.keycode = KEY_D
	event.physical_keycode = KEY_D
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _joy(strength: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.device = 0
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = strength
	Input.parse_input_event(event)
	Input.flush_buffered_events()
