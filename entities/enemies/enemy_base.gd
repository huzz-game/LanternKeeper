class_name EnemyBase
extends CharacterBody2D
## 敌人基类：支持像素精灵动画、暗处潜行加速、蚀光吸油、Boss 蓄力冲锋/永夜黑雾与对象池复用。

signal enemy_damaged(world_pos: Vector2, damage: int, is_lit: bool, is_overdrive: bool)
signal enemy_died(enemy: EnemyBase, world_pos: Vector2, xp_value: int, fuel_value: float, is_boss: bool)

@export var enemy_data: EnemyData

var _target: Node2D = null
var _pool: ObjectPool = null
var _is_lit: bool = false
var _lit_multiplier: float = 0.50
var _dead: bool = false
var _charge_timer: float = 0.0
var _charge_active_left: float = 0.0
var _flash_left: float = 0.0
var _squash_left: float = 0.0
var _bob_phase: float = 0.0

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _visuals: Node2D = $Visuals
@onready var _anim_sprite: AnimatedSprite2D = $Visuals/AnimSprite
@onready var _body_sprite: Sprite2D = $Visuals/BodySprite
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
	_flash_left = 0.0
	_squash_left = 0.0
	_bob_phase = 0.0
	_charge_active_left = 0.0
	_charge_timer = enemy_data.charge_interval if enemy_data != null else 0.0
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
	if enemy_data != null and enemy_data.is_boss:
		AudioManager.play_sfx(&"boss_alert", 0.0)
		EventBus.boss_spawned.emit(enemy_data.display_name, _health.max_health)


func is_alive() -> bool:
	return not _dead and _health != null and _health.is_alive()


func set_lit(lit: bool, lit_mult: float = 1.25) -> void:
	_is_lit = lit
	_lit_multiplier = lit_mult if lit else 0.50
	if _hurtbox != null:
		_hurtbox.damage_multiplier = _lit_multiplier
	if _flash_left <= 0.0:
		_refresh_visual_tint()


func _physics_process(delta: float) -> void:
	_bob_phase += delta * 8.5
	_update_hit_juice(delta)
	if _dead or _target == null or not is_instance_valid(_target):
		velocity = Vector2.ZERO
		return
	var move_spd: float = enemy_data.move_speed if enemy_data != null else 58.0
	if not _is_lit and enemy_data != null:
		move_spd *= maxf(1.0, enemy_data.dark_speed_multiplier)
	if enemy_data != null and enemy_data.is_boss and enemy_data.charge_interval > 0.0:
		if _charge_active_left > 0.0:
			_charge_active_left = maxf(0.0, _charge_active_left - delta)
			move_spd *= maxf(1.0, enemy_data.charge_speed_multiplier)
		else:
			_charge_timer -= delta
			if _charge_timer <= 0.0:
				_charge_timer = enemy_data.charge_interval
				_charge_active_left = 0.65
				_trigger_boss_eclipse()
	var dir: Vector2 = global_position.direction_to(_target.global_position)
	velocity = dir * move_spd
	if _anim_sprite != null and absf(velocity.x) > 3.0:
		_anim_sprite.flip_h = velocity.x < 0.0
	if _body_sprite != null:
		if absf(velocity.x) > 3.0:
			_body_sprite.flip_h = velocity.x < 0.0
		_body_sprite.position.y = sin(_bob_phase) * 1.6
	move_and_slide()


func on_pool_acquired() -> void:
	_dead = false
	visible = true


func on_pool_released() -> void:
	_dead = true
	_flash_left = 0.0
	_squash_left = 0.0
	velocity = Vector2.ZERO
	_apply_data_visuals()
	set_physics_process(false)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", true)
	if _hurtbox != null:
		_hurtbox.set_enabled(false)
	if _hitbox != null:
		_hitbox.set_enabled(false)


func _trigger_boss_eclipse() -> void:
	if enemy_data == null or enemy_data.eclipse_fuel_drain <= 0.0:
		return
	if _target != null and is_instance_valid(_target):
		if global_position.distance_to(_target.global_position) <= 360.0:
			if _target.has_method(&"drain_fuel"):
				_target.call(&"drain_fuel", enemy_data.eclipse_fuel_drain)


func _update_hit_juice(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left <= 0.0:
			_refresh_visual_tint()
	if _squash_left > 0.0:
		_squash_left = maxf(0.0, _squash_left - delta)
		var base_scale: float = enemy_data.visual_scale if enemy_data != null else 1.0
		if _visuals != null:
			var t: float = _squash_left / 0.12
			_visuals.scale = Vector2(
				lerpf(1.0, 1.24, t) * base_scale,
				lerpf(1.0, 0.80, t) * base_scale
			)


func _apply_data_visuals() -> void:
	var base_scale: float = enemy_data.visual_scale if enemy_data != null else 1.0
	if _visuals != null:
		_visuals.scale = Vector2.ONE * base_scale
	if _body_sprite != null and enemy_data != null and enemy_data.sprite_texture != null:
		_body_sprite.texture = enemy_data.sprite_texture
	if _anim_sprite != null and enemy_data != null and enemy_data.sprite_frames != null:
		_anim_sprite.sprite_frames = enemy_data.sprite_frames
		_anim_sprite.play(&"move")
		_anim_sprite.visible = true
		if _body_sprite != null:
			_body_sprite.visible = false
		if _body_polygon != null:
			_body_polygon.visible = false
	elif _body_sprite != null and _body_sprite.texture != null:
		_body_sprite.visible = true
		if _body_polygon != null:
			_body_polygon.visible = false
	_refresh_visual_tint()


func _refresh_visual_tint() -> void:
	var sprite_tint: Color = (
		Color(1.12, 1.08, 1.0, 1.0) if _is_lit else Color(0.55, 0.58, 0.72, 1.0)
	)
	if _anim_sprite != null:
		_anim_sprite.modulate = sprite_tint
	if _body_sprite != null:
		_body_sprite.modulate = sprite_tint
	if _body_polygon != null:
		var base_col: Color = enemy_data.tint_color if enemy_data != null else Color(0.55, 0.85, 0.55, 1.0)
		_body_polygon.color = base_col.lightened(0.28) if _is_lit else base_col.darkened(0.45)


func _on_hitbox_hit_landed(hurtbox: Hurtbox, _dealt_damage: int) -> void:
	if enemy_data == null or enemy_data.fuel_drain_on_hit <= 0.0:
		return
	if hurtbox == null or hurtbox.team != &"player":
		return
	var target_owner: Node = hurtbox.get_parent()
	if target_owner != null and target_owner.has_method(&"drain_fuel"):
		target_owner.call(&"drain_fuel", enemy_data.fuel_drain_on_hit)


func _on_hurtbox_hurt(final_damage: int) -> void:
	if enemy_data != null and enemy_data.is_boss and _health != null:
		EventBus.boss_health_changed.emit(_health.current_health, _health.max_health)
	var is_overdrive: bool = _lit_multiplier >= 1.5
	enemy_damaged.emit(global_position, final_damage, _is_lit, is_overdrive)
	if _dead or not is_inside_tree():
		return
	_flash_left = 0.06
	_squash_left = 0.12
	var flash_col: Color = (
		Color(1.35, 1.32, 1.25, 1.0) if Settings.reduce_flashing else Color(2.4, 2.3, 2.1, 1.0)
	)
	if _anim_sprite != null:
		_anim_sprite.modulate = flash_col
	if _body_sprite != null:
		_body_sprite.modulate = flash_col
	if _body_polygon != null:
		_body_polygon.color = Color.WHITE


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
	var boss_flag: bool = enemy_data != null and enemy_data.is_boss
	if boss_flag and _health != null:
		EventBus.boss_health_changed.emit(0, _health.max_health)
	enemy_died.emit(self, global_position, xp_val, fuel_val, boss_flag)
	GameState.record_kill(global_position, xp_val, fuel_val)
	if _pool != null and is_instance_valid(_pool):
		_pool.call_deferred(&"release", self)
		return
	queue_free()
