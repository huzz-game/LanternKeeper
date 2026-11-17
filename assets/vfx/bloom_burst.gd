class_name BloomBurst
extends Node2D
## 池化光波与光迹反馈，不参与命中判定。

var age: float = 0.0
var duration: float = 0.6
var radius: float = 100.0
var pool: ObjectPool
var _polygon: bool = false
var _tint: Color = Color.WHITE
var _mode: String = "wave"

@onready var line: Line2D = $Line2D


func setup(pos: Vector2, size: float, tint: Color, source: ObjectPool,
		polygon: PackedVector2Array = PackedVector2Array(), mode: String = "wave") -> void:
	position = pos
	pool = source
	age = 0.0
	radius = size
	_polygon = not polygon.is_empty()
	_tint = tint
	if Settings.reduce_flashing:
		_tint.a *= 0.45
	_mode = mode
	duration = 0.45 if mode == "dissolve" else 0.6
	line.default_color = _tint
	modulate.a = 1.0
	scale = Vector2.ONE
	if not polygon.is_empty():
		line.points = polygon
	else:
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in range(49):
			points.append(Vector2.from_angle(float(i) * TAU / 48.0) * radius)
		line.points = points
	visible = true
	line.visible = mode != "dissolve"
	line.width = 3.0


func _process(delta: float) -> void:
	age += delta
	modulate.a = maxf(0.0, 1.0 - age / duration)
	var t: float = clampf(age / duration, 0.0, 1.0)
	line.width = lerpf(5.0, 0.5, t)
	if not _polygon:
		scale = Vector2.ONE * (0.2 + 0.8 * (1.0 - pow(1.0 - t, 3.0)))
	queue_redraw()
	if age >= duration and pool != null:
		pool.release(self)


func _draw() -> void:
	if _polygon:
		return
	var t: float = clampf(age / duration, 0.0, 1.0)
	var count: int = 10 if _mode == "dissolve" else 16
	for i: int in range(count):
		var angle: float = float(i) * TAU / count + float(i % 3) * 0.16
		var pos: Vector2 = Vector2.from_angle(angle) * radius * (0.5 + t * 0.7)
		pos.y -= t * t * 28.0
		draw_circle(pos, (2.8 if _mode == "dissolve" else 1.8) * (1.0 - t), _tint)


func on_pool_released() -> void:
	visible = false
	pool = null
