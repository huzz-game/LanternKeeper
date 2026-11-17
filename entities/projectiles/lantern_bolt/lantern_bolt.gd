class_name LanternBolt
extends Area2D
## 提灯光弹：直线飞行、检测墙壁与敌人 Hitbox，支持对象池复用。

@export var speed: float = 440.0
@export var lifetime: float = 1.1
@export var pierce_limit: int = 0

var _direction: Vector2 = Vector2.RIGHT
var _life_left: float = 0.0
var _pool: ObjectPool = null
var _spent: bool = false
var _pierces_remaining: int = 0

@onready var _hitbox: Hitbox = $Hitbox
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_life_left = lifetime


func launch(
		from_pos: Vector2,
		travel_dir: Vector2,
		damage: int,
		proj_speed: float,
		proj_lifetime: float,
		pierce: int,
		pool: ObjectPool = null
) -> void:
	global_position = from_pos
	_direction = travel_dir.normalized() if travel_dir.length_squared() > 0.0 else Vector2.RIGHT
	rotation = _direction.angle()
	speed = proj_speed
	lifetime = proj_lifetime
	_life_left = proj_lifetime
	pierce_limit = pierce
	_pierces_remaining = pierce
	_pool = pool
	_spent = false
	set_deferred(&"monitoring", true)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", false)
	if _hitbox != null:
		_hitbox.damage = damage
		_hitbox.one_shot = (pierce <= 0)
		_hitbox.rearm()
		_hitbox.set_enabled(true)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _spent:
		return
	global_position += _direction * speed * delta
	if lifetime > 0.0:
		_life_left -= delta
		if _life_left <= 0.0:
			retire()


func retire() -> void:
	if _spent:
		return
	_spent = true
	set_physics_process(false)
	set_deferred(&"monitoring", false)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", true)
	if _hitbox != null:
		_hitbox.set_enabled(false)
	if _pool != null and is_instance_valid(_pool):
		_pool.call_deferred(&"release", self)
		return
	queue_free()


func on_pool_acquired() -> void:
	_spent = false
	visible = true


func on_pool_released() -> void:
	_spent = true
	set_physics_process(false)
	set_deferred(&"monitoring", false)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", true)
	if _hitbox != null:
		_hitbox.set_enabled(false)


func _on_body_entered(_body: Node2D) -> void:
	retire()


func _on_hitbox_hit_landed(_hurtbox: Hurtbox, _dealt_damage: int) -> void:
	AudioManager.play_sfx(&"hit")
	if _pierces_remaining > 0:
		_pierces_remaining -= 1
		return
	retire()
