class_name WaveSpawner
extends Node2D
## 局内波次刷怪器：基于确定性种子在玩家视野圈外生成敌人，并从对象池生成掉落火种。

@export var stage_data: StageData = preload("res://stages/graveyard/graveyard_data.tres")

var _target: Node2D = null
var _slime_pool: ObjectPool = null
var _bat_pool: ObjectPool = null
var _ember_pool: ObjectPool = null
var _rng: SeededRng = SeededRng.new()
var _spawn_timer: float = 0.45


func configure(
		target: Node2D,
		slime_pool: ObjectPool,
		bat_pool: ObjectPool,
		ember_pool: ObjectPool,
		seed_value: int
) -> void:
	_target = target
	_slime_pool = slime_pool
	_bat_pool = bat_pool
	_ember_pool = ember_pool
	_rng = SeededRng.new(seed_value).derive("waves")
	_spawn_timer = 0.35


func _process(delta: float) -> void:
	if not GameState.is_run_active or _target == null or not is_instance_valid(_target):
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = _current_spawn_interval()
		_spawn_one()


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
	var unlock_bat_t: float = stage_data.bat_unlock_time if stage_data != null else 30.0
	var use_bat: bool = (
		GameState.elapsed_time >= unlock_bat_t
		and _bat_pool != null
		and _rng.randf() < 0.38
	)
	var chosen_pool: ObjectPool = _bat_pool if use_bat else _slime_pool
	if chosen_pool == null:
		return
	var enemy := chosen_pool.acquire() as EnemyBase
	if enemy == null:
		return
	var angle: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(340.0, 430.0)
	var half_size: Vector2 = (
		stage_data.arena_half_size - Vector2(60.0, 60.0)
		if stage_data != null
		else Vector2(1040.0, 1040.0)
	)
	var raw_pos: Vector2 = _target.global_position + Vector2(cos(angle), sin(angle)) * dist
	var spawn_pos := Vector2(
		clampf(raw_pos.x, -half_size.x, half_size.x),
		clampf(raw_pos.y, -half_size.y, half_size.y)
	)
	var hp_scale: float = 1.0 + float(floori(GameState.elapsed_time / 60.0)) * 0.25
	if not enemy.enemy_died.is_connected(_on_enemy_died):
		enemy.enemy_died.connect(_on_enemy_died)
	enemy.setup_enemy(spawn_pos, _target, chosen_pool, hp_scale)


func _on_enemy_died(
		_enemy: EnemyBase,
		world_pos: Vector2,
		xp_value: int,
		fuel_value: float
) -> void:
	if _ember_pool == null:
		return
	var ember := _ember_pool.acquire() as EmberPickup
	if ember == null:
		return
	ember.setup(world_pos, xp_value, fuel_value, _ember_pool)
