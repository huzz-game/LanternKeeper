class_name CatalystChest
extends Node2D
## 池化地面【觉醒契机】宝箱：零磁吸防误触，仅当玩家角色脚底中心主动踩上时开启。

var age: float = 0.0

@onready var _beam: Polygon2D = $Beam
@onready var _halo: Polygon2D = $Halo
@onready var _sprite: Sprite2D = $ChestSprite


func setup(pos: Vector2) -> void:
	position = pos
	age = 0.0
	visible = true
	if _sprite != null:
		_sprite.position = Vector2(0.0, -8.0)


func tick(delta: float, hero_pos: Vector2) -> bool:
	age += delta
	if _sprite != null:
		_sprite.position.y = -8.0 + sin(age * 3.6) * 2.5
	if _halo != null:
		var pulse: float = 0.85 + 0.15 * sin(age * 4.5)
		_halo.scale = Vector2.ONE * pulse
	if _beam != null:
		_beam.color.a = 0.22 + 0.08 * sin(age * 3.2)
	return position.distance_squared_to(hero_pos) <= 441.0


func on_pool_acquired() -> void:
	visible = true
	age = 0.0


func on_pool_released() -> void:
	visible = false
	age = 0.0
