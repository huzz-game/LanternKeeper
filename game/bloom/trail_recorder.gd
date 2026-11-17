class_name TrailRecorder
extends Node2D
## 有界光迹采样与自交闭合；多边形判定可脱离场景单测。

signal loop_closed(polygon: PackedVector2Array)

@export var duration: float = 5.0
@export var min_area: float = 4096.0
@export var sample_distance: float = 8.0
@export var snap_distance: float = 24.0

var positions: PackedVector2Array = PackedVector2Array()
var times: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
var _cooldown: float = 0.0
var width_multiplier: float = 1.0
var _star: PackedVector2Array = PackedVector2Array([
	Vector2(0, -13), Vector2(3.5, -4.5), Vector2(12.4, -4),
	Vector2(5.7, 1.9), Vector2(7.6, 10.5), Vector2(0, 6),
	Vector2(-7.6, 10.5), Vector2(-5.7, 1.9), Vector2(-12.4, -4),
	Vector2(-3.5, -4.5)])

@onready var _line: Line2D = $Line2D
@onready var _glow: Line2D = $Glow
@onready var _soft_glow: Line2D = $SoftGlow


static func polygon_area(polygon: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in range(polygon.size()):
		total += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return absf(total) * 0.5


func reset() -> void:
	positions.clear()
	times.clear()
	_time = 0.0
	_cooldown = 0.0
	if _line != null:
		_line.clear_points()
	if _glow != null:
		_glow.clear_points()
	if _soft_glow != null:
		_soft_glow.clear_points()
	queue_redraw()


func _process(_delta: float) -> void:
	_glow.points = _line.points
	_soft_glow.points = _line.points
	_glow.width = 10.0 * width_multiplier
	_soft_glow.width = 24.0 * width_multiplier
	_line.width = 2.0 * width_multiplier
	queue_redraw()


func _draw() -> void:
	if positions.size() < 12:
		return
	var pos: Vector2 = positions[0]
	var pulse: float = 0.85 + sin(_time * 6.0) * 0.15
	draw_circle(pos, 14.0 * pulse, Color(1.0, 0.77, 0.30, 0.12))
	draw_set_transform(pos, 0.0, Vector2.ONE * pulse)
	draw_colored_polygon(_star, Color(1.0, 0.77, 0.24))
	draw_set_transform(pos, 0.0, Vector2.ONE * pulse * 0.7)
	draw_colored_polygon(_star, Color(1.0, 0.95, 0.66))
	draw_set_transform(Vector2.ZERO)


func cut_near(pos: Vector2, radius: float) -> bool:
	for i: int in range(positions.size() - 1, -1, -1):
		if positions[i].distance_squared_to(pos) <= radius * radius:
			positions = positions.slice(i + 1)
			times = times.slice(i + 1)
			_line.points = positions
			return true
	return false


func track(pos: Vector2, delta: float) -> void:
	_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	while not times.is_empty() and _time - times[0] > duration:
		times.remove_at(0)
		positions.remove_at(0)
	if _cooldown > 0.0:
		return
	if not positions.is_empty() and positions[-1].distance_to(pos) < sample_distance:
		_line.points = positions
		return
	if positions.size() > 5:
		var previous: Vector2 = positions[-1]
		for i: int in range(positions.size() - 3):
			if _time - times[i + 1] < 0.3:
				continue
			var intersection: Variant = Geometry2D.segment_intersects_segment(
				previous, pos, positions[i], positions[i + 1])
			var close: bool = pos.distance_to(positions[i]) <= snap_distance
			if intersection == null and not close:
				continue
			var polygon: PackedVector2Array = positions.slice(i)
			polygon.append(pos)
			if polygon_area(polygon) >= min_area:
				positions.clear()
				times.clear()
				_line.clear_points()
				_cooldown = 0.5
				loop_closed.emit(polygon)
				return
	positions.append(pos)
	times.append(_time)
	_line.points = positions
