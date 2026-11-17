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

@onready var _line: Line2D = $Line2D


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
