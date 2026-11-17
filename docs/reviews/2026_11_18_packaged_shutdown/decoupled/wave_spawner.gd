class_name WaveSpawner
extends Node2D
## 局内波次导演：按时间曲线生成 4 类常规/精英怪与双阶段 Boss（暮光巨像 + 永夜大主教），联动危级难度倍率与对象池。

signal boss_defeated(world_pos: Vector2)

@export var stage_data: StageData = preload("res://stages/graveyard/graveyard_data.tres")

var _target: Node2D = null
var _slime_pool: ObjectPool = null
var _bat_pool: ObjectPool = null
var _wisp_pool: ObjectPool = null
var _herald_pool: ObjectPool = null
var _boss_pool: ObjectPool = null
var _archbishop_pool: ObjectPool = null
var _ember_pool: ObjectPool = null
var _chest_pool: ObjectPool = null
var _damage_number_pool: ObjectPool = null
var _hit_spark_pool: ObjectPool = null
var _rng: SeededRng = SeededRng.new()
var _spawn_timer: float = 0.45
var _next_boss_index: int = 0


func configure(
		target: Node2D,
		slime_pool: ObjectPool,
		bat_pool: ObjectPool,
		wisp_pool: ObjectPool,
		boss_pool: ObjectPool,
		ember_pool: ObjectPool,
		chest_pool: ObjectPool,
		seed_value: int,
		active_stage: StageData = null,
		damage_number_pool: ObjectPool = null,
		hit_spark_pool: ObjectPool = null,
		herald_pool: ObjectPool = null,
		archbishop_pool: ObjectPool = null
) -> void:
	_target = target
	_slime_pool = slime_pool
	_bat_pool = bat_pool
	_wisp_pool = wisp_pool
	_herald_pool = herald_pool
	_boss_pool = boss_pool
	_archbishop_pool = archbishop_pool
	_ember_pool = ember_pool
	_chest_pool = chest_pool
	_damage_number_pool = damage_number_pool
	_hit_spark_pool = hit_spark_pool
	if active_stage != null:
		stage_data = active_stage
	_rng = SeededRng.new(seed_value).derive("waves") as SeededRng
	_spawn_timer = 0.35
	_next_boss_index = 0


func _process(delta: float) -> void:
	if not GameState.is_run_active or _target == null or not is_instance_valid(_target):
		return
	_check_scheduled_boss()
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = _current_spawn_interval()
		_spawn_one()


func spawn_boss_now(use_archbishop: bool = false) -> EnemyBase:
	var chosen_boss_pool: ObjectPool = (
		_archbishop_pool if use_archbishop and _archbishop_pool != null else _boss_pool
	)
	if chosen_boss_pool == null or _target == null:
		return null
	var boss := chosen_boss_pool.acquire() as EnemyBase
	if boss == null:
		return null
	var spawn_pos: Vector2 = _pick_spawn_position(360.0, 420.0)
	var diff_mult: float = GameState.get_difficulty_hp_multiplier()
	var hp_scale: float = (1.0 + float(floori(GameState.elapsed_time / 75.0)) * 0.35) * diff_mult
	_bind_enemy_signals(boss)
	boss.setup_enemy(spawn_pos, _target, chosen_boss_pool, hp_scale)
	return boss


func spawn_burst_spark(world_pos: Vector2, color: Color, is_big: bool = false) -> void:
	if _hit_spark_pool == null:
		return
	var spark := _hit_spark_pool.acquire() as HitSpark
	if spark != null:
		spark.setup(world_pos, color, is_big, _hit_spark_pool)


func _bind_enemy_signals(enemy: EnemyBase) -> void:
	if not enemy.enemy_died.is_connected(_on_enemy_died):
		enemy.enemy_died.connect(_on_enemy_died)
	if not enemy.enemy_damaged.is_connected(_on_enemy_damaged):
		enemy.enemy_damaged.connect(_on_enemy_damaged)


func _check_scheduled_boss() -> void:
	if stage_data == null or _boss_pool == null:
		return
	if _next_boss_index >= stage_data.boss_spawn_times.size():
		return
	var trigger_t: float = stage_data.boss_spawn_times[_next_boss_index]
	if GameState.elapsed_time >= trigger_t:
		var is_second_boss: bool = _next_boss_index >= 1
		_next_boss_index += 1
		spawn_boss_now(is_second_boss)


func _current_spawn_interval() -> float:
	var base_int: float = stage_data.base_spawn_interval if stage_data != null else 1.35
	var min_int: float = stage_data.min_spawn_interval if stage_data != null else 0.40
	var progress: float = clampf(
		GameState.elapsed_time / maxf(1.0, GameState.victory_time),
		0.0,
		1.0
	)
	return lerpf(base_int, min_int, progress)


func _spawn_one() -> void:
	var chosen_pool: ObjectPool = _pick_regular_enemy_pool()
	if chosen_pool == null:
		return
	var enemy := chosen_pool.acquire() as EnemyBase
	if enemy == null:
		return
	var spawn_pos: Vector2 = _pick_spawn_position(340.0, 430.0)
	var diff_mult: float = GameState.get_difficulty_hp_multiplier()
	var hp_scale: float = (1.0 + float(floori(GameState.elapsed_time / 60.0)) * 0.25) * diff_mult
	_bind_enemy_signals(enemy)
	enemy.setup_enemy(spawn_pos, _target, chosen_pool, hp_scale)


func _pick_regular_enemy_pool() -> ObjectPool:
	var unlock_bat_t: float = stage_data.bat_unlock_time if stage_data != null else 25.0
	var unlock_wisp_t: float = stage_data.wisp_unlock_time if stage_data != null else 55.0
	var unlock_herald_t: float = unlock_wisp_t + 25.0
	var roll: float = _rng.randf()
	if GameState.elapsed_time >= unlock_herald_t and _herald_pool != null and roll < 0.16:
		return _herald_pool
	if GameState.elapsed_time >= unlock_wisp_t and _wisp_pool != null and roll < 0.36:
		return _wisp_pool
	if GameState.elapsed_time >= unlock_bat_t and _bat_pool != null and roll < 0.64:
		return _bat_pool
	return _slime_pool


func _pick_spawn_position(min_dist: float, max_dist: float) -> Vector2:
	var angle: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(min_dist, max_dist)
	var half_size: Vector2 = (
		stage_data.arena_half_size - Vector2(60.0, 60.0)
		if stage_data != null
		else Vector2(1040.0, 1040.0)
	)
	var origin: Vector2 = _target.global_position if _target != null else Vector2.ZERO
	var raw_pos: Vector2 = origin + Vector2(cos(angle), sin(angle)) * dist
	return Vector2(
		clampf(raw_pos.x, -half_size.x, half_size.x),
		clampf(raw_pos.y, -half_size.y, half_size.y)
	)


func _on_enemy_damaged(
		world_pos: Vector2,
		damage: int,
		is_lit: bool,
		is_overdrive: bool
) -> void:
	if not Settings.show_damage_numbers or _damage_number_pool == null:
		return
	var dmg_node := _damage_number_pool.acquire() as DamageNumber
	if dmg_node != null:
		var jitter := Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-4.0, 4.0))
		dmg_node.setup(world_pos + jitter, damage, is_lit, is_overdrive, _damage_number_pool)


func _on_enemy_died(
		enemy: EnemyBase,
		world_pos: Vector2,
		xp_value: int,
		fuel_value: float,
		is_boss: bool
) -> void:
	if _hit_spark_pool != null:
		var spark := _hit_spark_pool.acquire() as HitSpark
		if spark != null:
			var col: Color = (
				enemy.enemy_data.tint_color.lightened(0.30)
				if enemy != null and enemy.enemy_data != null
				else Color(1.0, 0.85, 0.38, 1.0)
			)
			spark.setup(world_pos, col, is_boss, _hit_spark_pool)
	if _ember_pool != null:
		var ember := _ember_pool.acquire() as EmberPickup
		if ember != null:
			ember.setup(world_pos, xp_value, fuel_value, _ember_pool)
	if is_boss:
		GameState.record_boss_defeated()
		if _chest_pool != null:
			var chest := _chest_pool.acquire() as RelicChestPickup
			if chest != null:
				chest.setup(world_pos + Vector2(18.0, 0.0), _chest_pool)
		boss_defeated.emit(world_pos)
