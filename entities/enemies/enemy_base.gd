class_name EnemyBase
extends CharacterBody2D
## 敌人基类：通过场景继承与 EnemyData 驱动区分种类，内置明暗易伤与对象池支持。

signal enemy_died(enemy: EnemyBase, world_pos: Vector2, xp_value: int, fuel_value: float)

@export var enemy_data: EnemyData

var _target: Node2D = null
var _pool: ObjectPool = null
var _is_lit: bool = false
var _dead: bool = false

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _visuals: Node2D = $Visuals
@onready var _body_polygon: Polygon2D = $Visuals/BodyPolygon
@onready var _health: Health = $Health
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _hitbox: Hitbox = $Hitbox


func _ready() -> void:
	_apply_data_visuals()


func setup_enemy(
		spawn_pos: Vector2,
		target_node: Node2D,
		pool: ObjectPool = null,
		hp_scale: float = 1.0
) -> void:
	global_position = spawn_pos
	_target = target_node
	_pool = pool
	_dead = false
	_apply_data_visuals()
	var base_hp: int = enemy_data.max_health if enemy_data != null else 24
	var scaled_hp: int = maxi(1, roundi(float(base_hp) * maxf(0.1, hp_scale)))
	_health.reset(scaled_hp)
	if _hitbox != null:
		_hitbox.damage = enemy_data.contact_damage if enemy_data != null else 10
		_hitbox.rearm()
		_hitbox.set_enabled(true)
	if _hurtbox != null:
		_hurtbox.set_enabled(true)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", false)
	set_lit(false)
	set_physics_process(true)


func is_alive() -> bool:
	return not _dead and _health != null and _health.is_alive()


func set_lit(lit: bool) -> void:
	_is_lit = lit
	if _hurtbox != null:
		_hurtbox.damage_multiplier = 1.25 if lit else 0.50
	_refresh_visual_tint()


func _physics_process(_delta: float) -> void:
	if _dead or _target == null or not is_instance_valid(_target):
		velocity = Vector2.ZERO
		return
	var move_spd: float = enemy_data.move_speed if enemy_data != null else 58.0
	var dir: Vector2 = global_position.direction_to(_target.global_position)
	velocity = dir * move_spd
	move_and_slide()


func on_pool_acquired() -> void:
	_dead = false
	visible = true


func on_pool_released() -> void:
	_dead = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", true)
	if _hurtbox != null:
		_hurtbox.set_enabled(false)
	if _hitbox != null:
		_hitbox.set_enabled(false)


func _apply_data_visuals() -> void:
	if enemy_data != null and _visuals != null:
		_visuals.scale = Vector2.ONE * enemy_data.visual_scale
	_refresh_visual_tint()


func _refresh_visual_tint() -> void:
	if _body_polygon == null:
		return
	var base_col: Color = enemy_data.tint_color if enemy_data != null else Color(0.55, 0.85, 0.55, 1.0)
	_body_polygon.color = base_col.lightened(0.28) if _is_lit else base_col.darkened(0.45)


func _on_hurtbox_hurt(_final_damage: int) -> void:
	if _dead or not is_inside_tree() or _body_polygon == null:
		return
	_body_polygon.color = Color.WHITE
	var tween: Tween = create_tween()
	tween.tween_interval(0.06)
	tween.tween_callback(_refresh_visual_tint)


func _on_health_died() -> void:
	if _dead:
		return
	_dead = true
	set_physics_process(false)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", true)
	if _hurtbox != null:
		_hurtbox.set_enabled(false)
	if _hitbox != null:
		_hitbox.set_enabled(false)
	var xp_val: int = enemy_data.xp_value if enemy_data != null else 5
	var fuel_val: float = enemy_data.fuel_value if enemy_data != null else 6.0
	enemy_died.emit(self, global_position, xp_val, fuel_val)
	GameState.record_kill(global_position, xp_val, fuel_val)
	if _pool != null and is_instance_valid(_pool):
		_pool.call_deferred(&"release", self)
		return
	queue_free()
