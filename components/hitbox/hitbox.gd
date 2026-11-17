class_name Hitbox
extends Area2D
## 攻击盒组件：支持单发（子弹）与持续接触（敌人碰撞）两种模式。

signal hit_landed(hurtbox: Hurtbox, dealt_damage: int)

@export var damage: int = 10
@export var team: StringName = &"player"
@export var one_shot: bool = false
@export var repeat_interval: float = 0.35

var _spent: bool = false
var _repeat_timer: float = 0.0

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	set_physics_process(not one_shot)


func _physics_process(delta: float) -> void:
	if one_shot or not monitoring:
		return
	_repeat_timer -= delta
	if _repeat_timer <= 0.0:
		_repeat_timer = repeat_interval
		for area in get_overlapping_areas():
			_try_hit_area(area)


func rearm() -> void:
	_spent = false
	_repeat_timer = 0.0
	set_physics_process(not one_shot)


func set_enabled(enabled: bool) -> void:
	set_deferred(&"monitoring", enabled)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", not enabled)
	set_physics_process(enabled and not one_shot)


func _on_area_entered(area: Area2D) -> void:
	_try_hit_area(area)
	if not one_shot:
		_repeat_timer = repeat_interval


func _try_hit_area(area: Area2D) -> void:
	if one_shot and _spent:
		return
	var hurtbox := area as Hurtbox
	if hurtbox == null or hurtbox.team == team:
		return
	var dealt: int = hurtbox.take_hit(damage)
	if dealt > 0:
		_spent = true
		hit_landed.emit(hurtbox, dealt)
