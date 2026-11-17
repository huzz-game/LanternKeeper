class_name Hurtbox
extends Area2D
## 受击盒组件：接收 Hitbox 伤害，应用明暗易伤倍率与护甲减伤后转发给 Health。

signal hurt(final_damage: int)

@export var team: StringName = &"enemy"
@export var health_path: NodePath = ^"../Health"
@export var damage_multiplier: float = 1.0
@export var armor: int = 0

var health: Health = null

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	monitoring = false
	monitorable = true
	if not health_path.is_empty():
		health = get_node_or_null(health_path) as Health


func take_hit(raw_damage: int) -> int:
	if raw_damage <= 0:
		return 0
	if health == null and not health_path.is_empty():
		health = get_node_or_null(health_path) as Health
	var scaled: int = int(round(float(raw_damage) * damage_multiplier))
	var final_damage: int = maxi(1, scaled - maxi(0, armor))
	if health != null and not health.apply_damage(final_damage):
		return 0
	hurt.emit(final_damage)
	return final_damage


func set_enabled(enabled: bool) -> void:
	set_deferred(&"monitorable", enabled)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", not enabled)
