class_name Glimmer
extends Node2D
## 池化萤火与暗影残核：普通萤火光域内自动吸附，残核可被《灯桩结界》引爆聚拢。

var xp_value: int = 4
var age: float = 0.0
var is_core: bool = false
var core_life: float = 0.0
var magnetized: bool = false

@onready var _spark: Polygon2D = $Spark
@onready var _core: Polygon2D = $Core


func setup(pos: Vector2, value: int, as_core: bool = false, lifetime: float = 9.0) -> void:
	position = pos
	xp_value = value
	age = 0.0
	is_core = as_core
	core_life = lifetime if as_core else 0.0
	magnetized = false
	scale = Vector2.ONE * (1.6 if as_core else 1.0)
	if _spark != null and _core != null:
		_spark.color = Color(0.92, 0.52, 1.0, 1.0) if as_core else Color(1.0, 0.8, 0.35, 1.0)
		_core.color = Color(1.0, 0.95, 0.68, 1.0) if as_core else Color(1.0, 1.0, 0.85, 1.0)
	visible = true


func tick(delta: float, target: Vector2, radius: float) -> bool:
	age += delta
	if is_core:
		core_life -= delta
		rotation = age * 2.4
		var pull_range: float = radius * 0.42
		if magnetized or position.distance_squared_to(target) <= pull_range * pull_range:
			position = position.move_toward(target, delta * (720.0 if magnetized else 420.0))
	else:
		rotation = 0.0
		if magnetized or position.distance_squared_to(target) <= radius * radius:
			position = position.move_toward(target, delta * (680.0 if magnetized else 500.0))
	return position.distance_squared_to(target) < 256.0


func expired() -> bool:
	return is_core and core_life <= 0.0 and not magnetized


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	visible = false
	is_core = false
	magnetized = false
	core_life = 0.0
	scale = Vector2.ONE
	rotation = 0.0
