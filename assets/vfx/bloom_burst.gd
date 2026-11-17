class_name BloomBurst
extends Node2D
## 池化光波与光迹反馈，不参与命中判定。

var age: float = 0.0
var duration: float = 0.6
var radius: float = 100.0
var pool: ObjectPool

@onready var line: Line2D = $Line2D


func setup(pos: Vector2, size: float, tint: Color, source: ObjectPool,
		polygon: PackedVector2Array = PackedVector2Array()) -> void:
	position = pos
	pool = source
	age = 0.0
	radius = size
	line.default_color = tint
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


func _process(delta: float) -> void:
	age += delta
	modulate.a = maxf(0.0, 1.0 - age / duration)
	line.width = lerpf(8.0, 1.0, minf(1.0, age / duration))
	if age >= duration and pool != null:
		pool.release(self)


func on_pool_released() -> void:
	visible = false
	pool = null
