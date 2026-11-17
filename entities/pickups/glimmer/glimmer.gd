class_name Glimmer
extends Node2D
## 池化萤火，光域内自动吸附；经验值允许合并。

var xp_value: int = 4
var age: float = 0.0


func setup(pos: Vector2, value: int) -> void:
	position = pos
	xp_value = value
	age = 0.0
	visible = true


func tick(delta: float, target: Vector2, radius: float) -> bool:
	age += delta
	if position.distance_squared_to(target) <= radius * radius:
		position = position.move_toward(target, delta * 500.0)
	return position.distance_squared_to(target) < 225.0


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	visible = false
