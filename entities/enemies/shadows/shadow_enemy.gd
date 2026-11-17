class_name ShadowEnemy
extends Node2D
## 对象池影团。行为与伤害由世界协调，节点只维护自身状态。

var data: Dictionary = {}
var hp: float = 20.0
var maximum_hp: float = 20.0
var alive: bool = false
var age: float = 0.0
var attack_left: float = 0.0
var behavior_left: float = 0.0
var flash_left: float = 0.0
var knockback: Vector2 = Vector2.ZERO
var destination: Vector2 = Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite2D


func setup(entry: Dictionary, pos: Vector2, multiplier: float) -> void:
	data = entry
	position = pos
	maximum_hp = float(data.health) * multiplier
	hp = maximum_hp
	alive = true
	age = 0.0
	attack_left = 0.6
	behavior_left = 2.0
	flash_left = 0.0
	knockback = Vector2.ZERO
	destination = pos
	sprite.frame = int(data.frame)
	var frame_width: float = sprite.texture.get_width() / 4.0
	sprite.scale = Vector2.ONE * float(data.size) / frame_width
	visible = true


func is_boss() -> bool:
	return int(data.get("frame", 0)) >= 6


func tick(delta: float, target: Vector2, lit: bool, flower: bool) -> void:
	age += delta
	attack_left -= delta
	behavior_left -= delta
	flash_left = maxf(0.0, flash_left - delta)
	var speed: float = float(data.get("speed", 60.0))
	if str(data.get("id", "")) == "bat" and not lit:
		speed *= 1.4
	if flower:
		speed *= 0.75
	position += position.direction_to(target) * speed * delta + knockback * delta
	knockback = knockback.move_toward(Vector2.ZERO, 500.0 * delta)
	sprite.position.y = sin(age * 4.0 + float(get_index())) * 2.0
	sprite.flip_h = target.x < position.x
	sprite.modulate = Color.WHITE if lit else Color(0.42, 0.38, 0.65, 0.9)
	if flash_left > 0.0:
		sprite.modulate = Color(1.3, 1.15, 1.0) if not Settings.reduce_flashing else Color.WHITE


func hit(amount: float, origin: Vector2) -> bool:
	if not alive:
		return false
	hp -= amount
	flash_left = 0.09
	knockback = origin.direction_to(position) * (30.0 if is_boss() else 95.0)
	if hp <= 0.0:
		alive = false
		return true
	return false


func on_pool_acquired() -> void:
	alive = true


func on_pool_released() -> void:
	alive = false
	visible = false
	knockback = Vector2.ZERO
