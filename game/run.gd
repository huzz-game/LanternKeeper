extends Node2D
## 一局游戏组合根控制器：协调双关卡切换、Player、12 个对象池、WaveSpawner、顿帧震屏反馈与 UI 叠加层。

@export var stage_data: StageData = preload("res://stages/graveyard/graveyard_data.tres")

var _hit_stop_real_left: float = 0.0

@onready var _graveyard_stage: Node2D = %GraveyardStage
@onready var _abyssal_ruins_stage: Node2D = %AbyssalRuinsStage
@onready var _player: Player = %Player
@onready var _run_camera: RunCamera = $World/Player/RunCamera
@onready var _slime_pool: ObjectPool = %SlimePool
@onready var _bat_pool: ObjectPool = %BatPool
@onready var _wisp_pool: ObjectPool = %WispPool
@onready var _herald_pool: ObjectPool = %HeraldPool
@onready var _boss_pool: ObjectPool = %BossPool
@onready var _archbishop_pool: ObjectPool = %ArchbishopPool
@onready var _projectile_pool: ObjectPool = %ProjectilePool
@onready var _solar_cross_pool: ObjectPool = %SolarCrossPool
@onready var _ember_pool: ObjectPool = %EmberPool
@onready var _chest_pool: ObjectPool = %ChestPool
@onready var _damage_number_pool: ObjectPool = %DamageNumberPool
@onready var _hit_spark_pool: ObjectPool = %HitSparkPool
@onready var _wave_spawner: WaveSpawner = %WaveSpawner
@onready var _virtual_joystick: VirtualJoystickUI = %VirtualJoystick
@onready var _hud: CanvasLayer = %HUD
@onready var _pause_menu: CanvasLayer = %PauseMenu


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	AudioManager.set_music_pitch(1.0)
	var sel_stage: StageData = GameState.get_selected_stage()
	if sel_stage != null:
		stage_data = sel_stage
	_apply_stage_selection()
	_player.set_projectile_pool(_projectile_pool)
	_player.set_solar_cross_pool(_solar_cross_pool)
	var target_time: float = stage_data.victory_time if stage_data != null else 180.0
	var seed_val: int = GameState.run_seed if GameState.run_seed > 0 else 1024
	GameState.start_run(seed_val, target_time)
	_wave_spawner.configure(
		_player,
		_slime_pool,
		_bat_pool,
		_wisp_pool,
		_boss_pool,
		_ember_pool,
		_chest_pool,
		seed_val,
		stage_data,
		_damage_number_pool,
		_hit_spark_pool,
		_herald_pool,
		_archbishop_pool
	)
	_virtual_joystick.refresh_visibility()
	EventBus.upgrade_chosen.connect(_on_upgrade_chosen)
	EventBus.boss_spawned.connect(_on_boss_spawned)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioManager.set_music_pitch(1.0)


func _process(delta: float) -> void:
	if _hit_stop_real_left > 0.0:
		var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
		_hit_stop_real_left = maxf(0.0, _hit_stop_real_left - real_dt)
		if _hit_stop_real_left <= 0.0:
			Engine.time_scale = 1.0
	if not GameState.is_run_active:
		return
	GameState.elapsed_time += delta
	EventBus.run_time_updated.emit(GameState.elapsed_time, GameState.victory_time)
	if GameState.elapsed_time >= GameState.victory_time:
		GameState.finish_run(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and GameState.is_run_active:
		_toggle_pause()


func trigger_hit_stop(duration_sec: float = 0.045, slow_scale: float = 0.15) -> void:
	_hit_stop_real_left = maxf(_hit_stop_real_left, duration_sec)
	Engine.time_scale = clampf(slow_scale, 0.05, 1.0)


func refresh_touch_controls() -> void:
	if _virtual_joystick != null:
		_virtual_joystick.refresh_visibility()


func _apply_stage_selection() -> void:
	var use_ruins: bool = (stage_data != null and stage_data.id == &"abyssal_ruins")
	AudioManager.play_bgm(&"abyss_battle" if use_ruins else &"sanctuary")
	if _graveyard_stage != null:
		_graveyard_stage.visible = not use_ruins
		_graveyard_stage.process_mode = (
			Node.PROCESS_MODE_DISABLED if use_ruins else Node.PROCESS_MODE_INHERIT
		)
	if _abyssal_ruins_stage != null:
		_abyssal_ruins_stage.visible = use_ruins
		_abyssal_ruins_stage.process_mode = (
			Node.PROCESS_MODE_INHERIT if use_ruins else Node.PROCESS_MODE_DISABLED
		)


func _toggle_pause() -> void:
	if _pause_menu == null:
		return
	if _pause_menu.visible and _pause_menu.has_method(&"close_pause"):
		_pause_menu.call(&"close_pause")
	elif not _pause_menu.visible and _pause_menu.has_method(&"open_pause"):
		_pause_menu.call(&"open_pause")


func _on_upgrade_chosen(upgrade: UpgradeData) -> void:
	if _player != null:
		_player.apply_upgrade_effect(upgrade)


func _on_boss_spawned(_boss_name: String, _max_hp: int) -> void:
	AudioManager.play_bgm(&"abyss_battle")
	AudioManager.set_music_pitch(1.05)
	if _run_camera != null:
		_run_camera.add_trauma(0.55)


func _on_wave_spawner_boss_defeated(_world_pos: Vector2) -> void:
	var use_ruins: bool = (stage_data != null and stage_data.id == &"abyssal_ruins")
	AudioManager.play_bgm(&"abyss_battle" if use_ruins else &"sanctuary")
	AudioManager.set_music_pitch(1.0)
	trigger_hit_stop(0.08, 0.12)
	if _run_camera != null:
		_run_camera.add_trauma(0.75)


func _on_player_damaged(amount: int) -> void:
	if _run_camera != null:
		_run_camera.add_trauma(0.52 if amount == 0 else 0.42)
	if amount == 0 and _player != null and _wave_spawner != null:
		_wave_spawner.spawn_burst_spark(
			_player.global_position,
			Color(1.0, 0.78, 0.28, 1.0),
			true
		)
		trigger_hit_stop(0.045, 0.18)


func _on_player_died() -> void:
	Engine.time_scale = 1.0
	AudioManager.set_music_pitch(0.92)
	if GameState.is_run_active:
		GameState.finish_run(false)


func _on_player_flare_cooldown_changed(remaining: float, total: float) -> void:
	if _hud != null and _hud.has_method(&"update_flare_cooldown"):
		_hud.call(&"update_flare_cooldown", remaining, total)


func _on_hud_flare_requested() -> void:
	if _player != null:
		_player.trigger_flare()


func _on_hud_pause_requested() -> void:
	if GameState.is_run_active:
		_toggle_pause()


func _on_virtual_joystick_direction_changed(vec: Vector2) -> void:
	if _player != null:
		_player.set_virtual_move_vector(vec)
