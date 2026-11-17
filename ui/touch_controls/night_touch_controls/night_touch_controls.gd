extends "res://ui/touch_controls/virtual_joystick.gd"
## Source-isolated touch movement. Physical keyboard/joypad bindings are untouched.

const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down"
]
const NO_POINTER: int = -1
const MOUSE_POINTER: int = -2

# Erasing an InputMap event clears that action's cached physical state in Godot.
# Keep neutral device slots for this process and reuse them on scene re-entry.
static var _available_devices: Array[int] = []

@export var force_show: bool = false:
	set(value):
		force_show = value
		if is_node_ready():
			_refresh_availability()
@export var gameplay_enabled: bool = true:
	set(value):
		gameplay_enabled = value
		if is_node_ready():
			_refresh_availability()

var _pointer: int = NO_POINTER
var _device: int = -1
var _focused: bool = true
var _injected: bool = false
var _direction: Vector2 = Vector2.ZERO


func _ready() -> void:
	super._ready()
	_register_device()
	_refresh_availability()


func _process(_delta: float) -> void:
	_refresh_availability()
	if not is_visible_in_tree() and _pointer != NO_POINTER:
		cancel_touch()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_focused = false
		if is_node_ready():
			cancel_touch()
			_refresh_availability()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_focused = true
		if is_node_ready():
			_refresh_availability()


func _exit_tree() -> void:
	_release_injected()
	if _device >= 0:
		_available_devices.append(_device)
	_device = -1


func _gui_input(_event: InputEvent) -> void:
	# This adapter owns touch indices in _input; the legacy GUI handler must not
	# process a second finger or a mouse event synthesized from the first finger.
	pass


func _input(event: InputEvent) -> void:
	if not _can_capture() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if not touch.pressed or touch.canceled:
			if touch.index == _pointer:
				cancel_touch()
				get_viewport().set_input_as_handled()
		elif _pointer == NO_POINTER and _inside(touch.position):
			_pointer = touch.index
			_dragging = true
			_update_from_local(_local_position(touch.position))
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _pointer:
			_update_from_local(_local_position(drag.position))
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if not button.pressed and _pointer == MOUSE_POINTER:
			cancel_touch()
			get_viewport().set_input_as_handled()
		elif button.pressed and _pointer == NO_POINTER and _inside(button.position):
			_pointer = MOUSE_POINTER
			_dragging = true
			_update_from_local(_local_position(button.position))
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pointer == MOUSE_POINTER:
		_update_from_local(_local_position((event as InputEventMouseMotion).position))
		get_viewport().set_input_as_handled()


func set_gameplay_enabled(enabled: bool) -> void:
	gameplay_enabled = enabled


func cancel_touch() -> void:
	_pointer = NO_POINTER
	_reset_stick()


func touch_direction() -> Vector2:
	return _direction


func _refresh_availability() -> void:
	var preview: bool = get_tree().current_scene == self
	var allowed: bool = (OS.has_feature("mobile") or force_show or preview \
		or Settings.always_show_touch_controls) and gameplay_enabled \
		and _focused and not get_tree().paused and _device >= 0
	if not allowed and (_pointer != NO_POINTER or _injected):
		cancel_touch()
	visible = allowed


func _can_capture() -> bool:
	return is_visible_in_tree() and gameplay_enabled and _focused \
		and not get_tree().paused and _device >= 0


func _inside(viewport_position: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(_local_position(viewport_position))


func _local_position(viewport_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_position


func _register_device() -> void:
	if not _available_devices.is_empty():
		_device = _available_devices.pop_back()
		return
	var occupied: Array[int] = []
	for id: int in Input.get_connected_joypads():
		occupied.append(id)
	for action: StringName in ACTIONS:
		for binding: InputEvent in InputMap.action_get_events(action):
			if binding is InputEventJoypadMotion or binding is InputEventJoypadButton:
				occupied.append(binding.device)
	for candidate: int in range(127, 63, -1):
		if not occupied.has(candidate):
			_device = candidate
			break
	if _device < 0:
		push_error("No isolated virtual input device available for touch movement")
		return
	for index: int in range(ACTIONS.size()):
		var binding: InputEventJoypadMotion = InputEventJoypadMotion.new()
		binding.device = _device
		binding.axis = JOY_AXIS_LEFT_X if index < 2 else JOY_AXIS_LEFT_Y
		binding.axis_value = -1.0 if index % 2 == 0 else 1.0
		InputMap.action_add_event(ACTIONS[index], binding)


func _update_from_local(local_pos: Vector2) -> void:
	super._update_from_local(local_pos)
	var offset: Vector2 = (local_pos - _center).limit_length(max_drag_radius)
	_apply_direction(offset / maxf(max_drag_radius, 1.0))


func _reset_stick() -> void:
	super._reset_stick()
	_release_injected()


func _apply_direction(vector: Vector2) -> void:
	_direction = vector.limit_length(1.0) if _can_capture() else Vector2.ZERO
	if _direction.is_zero_approx():
		_release_injected()
		return
	# Input.get_vector applies the action deadzone radially. Compensate on this
	# virtual device only, without changing keyboard/controller InputMap settings.
	var deadzone: float = 0.0
	for action: StringName in ACTIONS:
		deadzone += InputMap.action_get_deadzone(action) / 4.0
	var strength: float = lerpf(deadzone, 1.0, _direction.length())
	_send_axes(_direction.normalized() * strength)
	_injected = true


func _release_injected() -> void:
	_direction = Vector2.ZERO
	if _injected and _device >= 0:
		_send_axes(Vector2.ZERO)
	_injected = false


func _send_axes(vector: Vector2) -> void:
	# Input events cannot be reused within a frame. Allocation happens only on
	# touch input or lifecycle changes, never in the per-frame movement poll.
	var axis_x: InputEventJoypadMotion = InputEventJoypadMotion.new()
	axis_x.device = _device
	axis_x.axis = JOY_AXIS_LEFT_X
	axis_x.axis_value = vector.x
	var axis_y: InputEventJoypadMotion = InputEventJoypadMotion.new()
	axis_y.device = _device
	axis_y.axis = JOY_AXIS_LEFT_Y
	axis_y.axis_value = vector.y
	Input.parse_input_event(axis_x)
	Input.parse_input_event(axis_y)
	# Only this device is released; physical events retain their own strengths.
	Input.flush_buffered_events()
