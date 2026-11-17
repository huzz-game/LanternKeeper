class_name VirtualJoystickUI
extends Control
## 触屏/鼠标虚拟摇杆控件：输出归一化移动向量 direction_changed。

signal direction_changed(vec: Vector2)

@export var max_drag_radius: float = 54.0

var _dragging: bool = false
var _center: Vector2 = Vector2(80.0, 80.0)

@onready var _tip_circle: Polygon2D = $TipCircle


func _ready() -> void:
	refresh_visibility()


func refresh_visibility() -> void:
	visible = OS.has_feature("mobile") or Settings.always_show_touch_controls


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_dragging = true
			_update_from_local(touch.position)
		else:
			_reset_stick()
	elif event is InputEventScreenDrag:
		if _dragging:
			_update_from_local((event as InputEventScreenDrag).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_update_from_local(mb.position)
			else:
				_reset_stick()
	elif event is InputEventMouseMotion:
		if _dragging:
			_update_from_local((event as InputEventMouseMotion).position)


func _update_from_local(local_pos: Vector2) -> void:
	var offset: Vector2 = local_pos - _center
	var clamped: Vector2 = offset.limit_length(max_drag_radius)
	if _tip_circle != null:
		_tip_circle.position = _center + clamped
	direction_changed.emit(clamped / maxf(max_drag_radius, 1.0))


func _reset_stick() -> void:
	_dragging = false
	if _tip_circle != null:
		_tip_circle.position = _center
	direction_changed.emit(Vector2.ZERO)
