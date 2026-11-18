class_name CatalystChest
extends Node2D
## 池化地面【觉醒契机】宝箱：阶段精英掉落，拾取触发超武觉醒或免费技能强化。

var age: float = 0.0
var magnetized: bool = false

@onready var _beam: Polygon2D = $Beam
@onready var _halo: Polygon2D = $Halo
@onready var _sprite: Sprite2D = $ChestSprite


func setup(pos: Vector2) -> void:
	position = pos
	age = 0.0
	magnetized = false
	visible = true
	if _sprite != null:
		_sprite.position = Vector2(0.0, -8.0)


func tick(delta: float, hero_pos: Vector2, pull_radius: float = 84.0) -> bool:
	age += delta
	if _sprite != null:
		_sprite.position.y = -8.0 + sin(age * 3.6) * 2.5
	if _halo != null:
		var pulse: float = 0.85 + 0.15 * sin(age * 4.5)
		_halo.scale = Vector2.ONE * pulse
	if _beam != null:
		_beam.color.a = 0.24 + 0.08 * sin(age * 3.2)
	var dist_sq: float = position.distance_squared_to(hero_pos)
	if magnetized or dist_sq <= pull_radius * pull_radius:
		magnetized = true
		position = position.move_toward(hero_pos, delta * 360.0)
	return position.distance_squared_to(hero_pos) <= 900.0


func on_pool_acquired() -> void:
	visible = true
	age = 0.0
	magnetized = false


func on_pool_released() -> void:
	visible = false
	magnetized = false
	age = 0.0
