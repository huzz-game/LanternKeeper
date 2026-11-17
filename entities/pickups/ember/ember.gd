class_name EmberPickup
extends Area2D
## 掉落火种：同时提供经验值与灯油燃料，支持磁吸与对象池复用。

@export var move_speed: float = 340.0

var xp_value: int = 5
var fuel_value: float = 6.0

var _target: Node2D = null
var _pool: ObjectPool = null
var _collected: bool = false

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D


func setup(world_pos: Vector2, xp: int, fuel: float, pool: ObjectPool = null) -> void:
	global_position = world_pos
	xp_value = xp
	fuel_value = fuel
	_target = null
	_pool = pool
	_collected = false
	set_deferred(&"monitorable", true)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", false)
	set_physics_process(false)


func attract_to(target: Node2D) -> void:
	if _collected or target == null:
		return
	_target = target
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _collected or _target == null or not is_instance_valid(_target):
		set_physics_process(false)
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	if dist <= 16.0:
		_collect()
		return
	global_position += (to_target / dist) * move_speed * delta


func on_pool_acquired() -> void:
	_collected = false
	_target = null
	visible = true


func on_pool_released() -> void:
	_collected = true
	_target = null
	set_physics_process(false)
	set_deferred(&"monitorable", false)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", true)


func _collect() -> void:
	if _collected:
		return
	_collected = true
	set_physics_process(false)
	if _target != null and _target.has_method(&"collect_ember"):
		_target.call(&"collect_ember", xp_value, fuel_value)
	AudioManager.play_sfx(&"pickup")
	set_deferred(&"monitorable", false)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", true)
	if _pool != null and is_instance_valid(_pool):
		_pool.call_deferred(&"release", self)
		return
	queue_free()
