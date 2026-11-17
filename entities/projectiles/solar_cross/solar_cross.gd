class_name SolarCrossProjectile
extends Node2D
## 圣银回旋十字投射物：飞至光圈外缘（1.05 * effective_radius）后折返飞回玩家手中，往返均可贯穿伤害敌人。

var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 340.0
var _max_outbound_distance: float = 220.0
var _traveled: float = 0.0
var _returning: bool = false
var _return_elapsed: float = 0.0
var _owner_node: Node2D = null
var _pool: ObjectPool = null
var _released: bool = false

@onready var _sprite: Sprite2D = $Visuals/Sprite2D
@onready var _hitbox: Hitbox = $Hitbox


func launch(
		start_pos: Vector2,
		dir: Vector2,
		spd: float,
		dmg: int,
		max_dist: float,
		owner_ref: Node2D,
		pool: ObjectPool = null,
		evolved: bool = false
) -> void:
	global_position = start_pos
	_direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	_speed = maxf(120.0, spd)
	_max_outbound_distance = maxf(60.0, max_dist)
	_traveled = 0.0
	_returning = false
	_return_elapsed = 0.0
	_owner_node = owner_ref
	_pool = pool
	_released = false
	scale = Vector2.ONE * (1.28 if evolved else 1.0)
	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.92, 0.55, 1.0) if evolved else Color.WHITE
	if _hitbox != null:
		_hitbox.damage = maxi(1, dmg)
		_hitbox.one_shot = false
		_hitbox.rearm()
		_hitbox.set_enabled(true)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _released:
		return
	rotation += 14.0 * delta
	if not _returning:
		var step: float = _speed * delta
		global_position += _direction * step
		_traveled += step
		if _traveled >= _max_outbound_distance:
			_returning = true
			if _hitbox != null:
				_hitbox.rearm()
	else:
		_return_elapsed += delta
		var target_pos: Vector2 = (
			_owner_node.global_position
			if _owner_node != null and is_instance_valid(_owner_node)
			else global_position - _direction * 100.0
		)
		var to_owner: Vector2 = target_pos - global_position
		var dist: float = to_owner.length()
		if dist <= 20.0 or _return_elapsed >= 1.6:
			_Recycle()
			return
		global_position += (to_owner / dist) * (_speed * 1.25 * delta)


func on_pool_acquired() -> void:
	_released = false
	visible = true


func on_pool_released() -> void:
	_released = true
	set_physics_process(false)
	if _hitbox != null:
		_hitbox.set_enabled(false)


func _Recycle() -> void:
	if _released:
		return
	_released = true
	set_physics_process(false)
	if _hitbox != null:
		_hitbox.set_enabled(false)
	if _pool != null and is_instance_valid(_pool):
		_pool.call_deferred(&"release", self)
		return
	queue_free()
