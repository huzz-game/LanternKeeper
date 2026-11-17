class_name SolarCrossWeapon
extends Node2D
## 圣银回旋十字武器：向最近敌人投掷贯穿圣银十字，飞至光圈外缘折返；满级配合精钢矢超武进化为四向【审判天轮】。

@export var weapon_data: WeaponData
@export var projectile_scene: PackedScene = preload("res://entities/projectiles/solar_cross/solar_cross.tscn")

var _projectile_pool: ObjectPool = null
var _target_range: float = 220.0
var _rank: int = 0
var _evolved: bool = false

@onready var _cooldown_timer: Timer = $CooldownTimer


func _ready() -> void:
	apply_stats()


func set_projectile_pool(pool: ObjectPool) -> void:
	_projectile_pool = pool


func set_target_range(radius: float) -> void:
	_target_range = maxf(70.0, radius)


func apply_stats() -> void:
	_rank = roundi(GameState.get_stat(&"solar_cross_rank", 0.0))
	_evolved = GameState.is_weapon_evolved(&"solar_cross")
	if _cooldown_timer == null:
		return
	if _rank <= 0:
		_cooldown_timer.stop()
		return
	var base_cd: float = weapon_data.cooldown if weapon_data != null else 1.45
	var speed_mult: float = GameState.get_stat(&"attack_speed_multiplier", 1.0)
	var rank_haste: float = 1.0 + float(_rank - 1) * 0.10 + (0.20 if _evolved else 0.0)
	_cooldown_timer.wait_time = maxf(0.28, base_cd / maxf(0.25, speed_mult * rank_haste))
	if _cooldown_timer.is_stopped():
		_cooldown_timer.start()


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = (_target_range * 1.25) * (_target_range * 1.25)
	var origin: Vector2 = global_position
	for candidate in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := candidate as Node2D
		if enemy == null or not enemy.visible:
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var d_sq: float = origin.distance_squared_to(enemy.global_position)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best = enemy
	return best


func _on_cooldown_timer_timeout() -> void:
	if not GameState.is_run_active or _rank <= 0:
		return
	var target: Node2D = _find_nearest_enemy()
	if target == null:
		return
	var base_dir: Vector2 = global_position.direction_to(target.global_position)
	var base_dmg: int = weapon_data.base_damage if weapon_data != null else 14
	var bonus_dmg: int = roundi(GameState.get_stat(&"damage_bonus", 0.0))
	var final_dmg: int = base_dmg + bonus_dmg + (_rank - 1) * 4 + (10 if _evolved else 0)
	var spd: float = weapon_data.projectile_speed if weapon_data != null else 340.0
	var max_dist: float = _target_range * (1.18 if _evolved else 1.05)
	var count: int = 4 if _evolved else (2 if _rank >= 3 else 1)
	var owner_actor: Node2D = get_parent() as Node2D
	for i in range(count):
		var angle_offset: float = TAU * float(i) / float(count)
		var shot_dir: Vector2 = base_dir.rotated(angle_offset)
		_spawn_cross(shot_dir, spd, final_dmg, max_dist, owner_actor)
	AudioManager.play_sfx(&"shoot")


func _spawn_cross(
		dir: Vector2,
		spd: float,
		dmg: int,
		max_dist: float,
		owner_actor: Node2D
) -> void:
	var cross: SolarCrossProjectile = null
	if _projectile_pool != null:
		cross = _projectile_pool.acquire() as SolarCrossProjectile
	elif projectile_scene != null:
		cross = projectile_scene.instantiate() as SolarCrossProjectile
		get_tree().current_scene.add_child(cross)
	if cross != null:
		cross.launch(global_position, dir, spd, dmg, max_dist, owner_actor, _projectile_pool, _evolved)
