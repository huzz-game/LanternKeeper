class_name LanternBoltWeapon
extends Node2D
## 自动攻击武器：仅索敌当前光照半径内的最近存活敌人并从对象池发射光弹。

@export var weapon_data: WeaponData
@export var bolt_scene: PackedScene = preload("res://entities/projectiles/lantern_bolt/lantern_bolt.tscn")

var max_target_range: float = 220.0
var projectile_pool: ObjectPool = null

@onready var _cooldown_timer: Timer = $CooldownTimer


func _ready() -> void:
	apply_stats()


func set_target_range(radius: float) -> void:
	max_target_range = maxf(24.0, radius)


func set_projectile_pool(pool: ObjectPool) -> void:
	projectile_pool = pool


func apply_stats() -> void:
	var base_cd: float = weapon_data.cooldown if weapon_data != null else 0.55
	var speed_bonus: float = GameState.get_stat(&"attack_speed_bonus", 0.0)
	var eff_cd: float = maxf(0.12, base_cd / (1.0 + maxf(0.0, speed_bonus)))
	if _cooldown_timer != null:
		_cooldown_timer.wait_time = eff_cd


func _on_cooldown_timer_timeout() -> void:
	if not GameState.is_run_active:
		return
	var target: Node2D = _find_nearest_enemy_in_range()
	if target == null:
		return
	_fire_at(target.global_position)


func _find_nearest_enemy_in_range() -> Node2D:
	var best: Node2D = null
	var best_dist_sq: float = max_target_range * max_target_range
	var origin: Vector2 = global_position
	for candidate in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := candidate as Node2D
		if enemy == null or not enemy.visible:
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		var dist_sq: float = origin.distance_squared_to(enemy.global_position)
		if dist_sq <= best_dist_sq:
			best_dist_sq = dist_sq
			best = enemy
	return best


func _fire_at(target_pos: Vector2) -> void:
	var bolt: LanternBolt = null
	if projectile_pool != null:
		bolt = projectile_pool.acquire() as LanternBolt
	elif bolt_scene != null:
		bolt = bolt_scene.instantiate() as LanternBolt
		if bolt != null:
			var scene_root: Node = get_tree().current_scene
			if scene_root != null:
				scene_root.add_child(bolt)
	if bolt == null:
		return
	var base_dmg: int = weapon_data.base_damage if weapon_data != null else 12
	var dmg_bonus: int = roundi(GameState.get_stat(&"damage_bonus", 0.0))
	var proj_speed: float = weapon_data.projectile_speed if weapon_data != null else 440.0
	var proj_life: float = weapon_data.projectile_lifetime if weapon_data != null else 1.1
	var pierce: int = weapon_data.pierce_count if weapon_data != null else 0
	var dir: Vector2 = global_position.direction_to(target_pos)
	bolt.launch(
		global_position,
		dir,
		maxi(1, base_dmg + dmg_bonus),
		proj_speed,
		proj_life,
		pierce,
		projectile_pool
	)
	AudioManager.play_sfx(&"shoot")
