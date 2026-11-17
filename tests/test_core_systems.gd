extends "res://tests/test_case.gd"
## 核心玩法与基础系统单元测试。

const EMBER_SCENE: PackedScene = preload("res://entities/pickups/ember/ember.tscn")


func test_seeded_rng_determinism_and_xp_curve() -> void:
	var rng_a := SeededRng.new(4242)
	var rng_b := SeededRng.new(4242)
	for _i in range(5):
		assert_almost_eq(rng_a.randf_range(0.0, 100.0), rng_b.randf_range(0.0, 100.0))

	assert_eq(SeededRng.xp_for_level(1), 15)
	assert_eq(SeededRng.xp_for_level(2), 27)
	assert_almost_eq(SeededRng.compute_effective_radius(100.0, 100.0, 90.0, 220.0, 1.0), 220.0)
	assert_almost_eq(SeededRng.compute_effective_radius(50.0, 100.0, 90.0, 220.0, 1.0), 155.0)
	assert_almost_eq(SeededRng.compute_effective_radius(0.0, 100.0, 90.0, 220.0, 1.0), 90.0)


func test_health_and_hurtbox_lit_vs_dark_damage() -> void:
	var holder := Node2D.new()
	add_child_autofree(holder)

	var health_packed: PackedScene = load("res://components/health/health.tscn") as PackedScene
	var hurtbox_packed: PackedScene = load("res://components/hurtbox/hurtbox.tscn") as PackedScene
	var health: Health = health_packed.instantiate() as Health
	health.name = "Health"
	health.max_health = 100
	var hurtbox: Hurtbox = hurtbox_packed.instantiate() as Hurtbox
	hurtbox.name = "Hurtbox"
	holder.add_child(health)
	holder.add_child(hurtbox)

	watch_signals(health)
	hurtbox.damage_multiplier = 0.5
	var dark_dmg: int = hurtbox.take_hit(10)
	assert_eq(dark_dmg, 5)
	assert_eq(health.current_health, 95)

	hurtbox.damage_multiplier = 1.25
	var lit_dmg: int = hurtbox.take_hit(10)
	assert_eq(lit_dmg, 13)
	assert_eq(health.current_health, 82)

	hurtbox.take_hit(200)
	assert_eq(health.current_health, 0)
	assert_signal_emitted(health, "died")


func test_light_radius_fuel_decay_and_refill() -> void:
	var light: LightRadius = add_scene("res://components/light_radius/light_radius.tscn") as LightRadius
	if not assert_not_null(light):
		return
	light.auto_decay = false
	light.configure(220.0, 90.0, 100.0, 2.0)
	assert_almost_eq(light.get_effective_radius(), 220.0)

	light.step_decay(25.0)
	assert_almost_eq(light.current_fuel, 50.0)
	assert_almost_eq(light.get_effective_radius(), 155.0)

	var overflow: float = light.add_fuel(70.0)
	assert_almost_eq(light.current_fuel, 100.0)
	assert_almost_eq(overflow, 20.0)
	assert_almost_eq(light.get_effective_radius(), 220.0)


func test_game_state_level_up_and_meta_separation() -> void:
	var had_save: bool = FileAccess.file_exists(SaveService.DEFAULT_SAVE_PATH)
	var saved_meta: Dictionary = GameState.to_meta_dict()
	var prev_embers: int = GameState.total_soul_embers
	var prev_runs: int = GameState.runs_played

	GameState.start_run(777, 180.0)
	assert_true(GameState.is_run_active)
	assert_eq(GameState.level, 1)

	watch_signals(EventBus)
	GameState.add_xp(15)
	assert_eq(GameState.level, 2)
	assert_signal_emitted(EventBus, "player_leveled_up")

	var choices: Array[UpgradeData] = GameState.roll_upgrade_choices(3)
	assert_eq(choices.size(), 3)
	GameState.select_upgrade(choices[0])
	assert_eq(GameState.get_upgrade_rank(choices[0].id), 1)

	var earned: int = GameState.finish_run(false)
	assert_gt(earned, 0)
	assert_eq(GameState.total_soul_embers, prev_embers + earned)
	assert_eq(GameState.runs_played, prev_runs + 1)

	GameState.start_run(778, 180.0)
	assert_eq(GameState.level, 1)
	assert_eq(GameState.total_soul_embers, prev_embers + earned)

	GameState.apply_meta_dict(saved_meta)
	GameState.is_run_active = false
	if had_save:
		SaveService.save_game()
	else:
		for suffix in ["", ".bak", ".tmp"]:
			var p: String = SaveService.DEFAULT_SAVE_PATH + suffix
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func test_save_service_atomic_roundtrip_and_version_guard() -> void:
	var saved_meta: Dictionary = GameState.to_meta_dict()
	var test_path: String = "user://test_save_roundtrip.json"

	GameState.total_soul_embers = 42
	GameState.runs_played = 3
	GameState.best_survival_time = 123.5
	GameState.ads_removed = true
	assert_true(SaveService.save_to_path(test_path))

	GameState.total_soul_embers = 0
	GameState.runs_played = 0
	GameState.best_survival_time = 0.0
	GameState.ads_removed = false
	assert_true(SaveService.load_from_path(test_path))
	assert_eq(GameState.total_soul_embers, 42)
	assert_eq(GameState.runs_played, 3)
	assert_almost_eq(GameState.best_survival_time, 123.5)
	assert_true(GameState.ads_removed)

	var f: FileAccess = FileAccess.open(test_path, FileAccess.WRITE)
	f.store_string("{\"version\": 999, \"total_soul_embers\": 9999}")
	f.close()
	assert_false(SaveService.load_from_path(test_path))
	assert_eq(GameState.total_soul_embers, 42)

	for suffix in ["", ".bak", ".tmp"]:
		var abs_file: String = ProjectSettings.globalize_path(test_path + suffix)
		if FileAccess.file_exists(test_path + suffix):
			DirAccess.remove_absolute(abs_file)
	GameState.apply_meta_dict(saved_meta)


func test_object_pool_acquire_and_release() -> void:
	var pool := ObjectPool.new()
	pool.scene = EMBER_SCENE
	pool.initial_size = 4
	pool.grow = true
	add_child_autofree(pool)

	assert_eq(pool.free_count(), 4)
	assert_eq(pool.in_use_count(), 0)

	var item: EmberPickup = pool.acquire() as EmberPickup
	assert_not_null(item)
	assert_eq(pool.free_count(), 3)
	assert_eq(pool.in_use_count(), 1)
	assert_true(item.visible)
	assert_eq(item.get_parent(), pool)

	pool.release(item)
	await wait_frames(1)
	assert_eq(pool.free_count(), 4)
	assert_eq(pool.in_use_count(), 0)
	assert_false(item.visible)
	assert_eq(item.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_eq(item.get_parent(), pool)
