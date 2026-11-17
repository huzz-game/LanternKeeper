extends "res://tests/test_case.gd"
## 核心玩法与 M1/M2/M3/M4 系统单元测试。

const EMBER_SCENE: PackedScene = preload("res://entities/pickups/ember/ember.tscn")
const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://ui/hud/damage_number.tscn")
const HIT_SPARK_SCENE: PackedScene = preload("res://assets/vfx/hit_spark.tscn")
const SOLAR_CROSS_UPG: UpgradeData = preload("res://upgrades/upgrade_solar_cross.tres")
const BOLT_MASTERY_UPG: UpgradeData = preload("res://upgrades/upgrade_bolt_mastery.tres")
const SEARING_BOLT_UPG: UpgradeData = preload("res://upgrades/upgrade_searing_bolt.tres")
const IRON_WARD_UPG: UpgradeData = preload("res://upgrades/upgrade_iron_ward.tres")
const META_RADIANCE: MetaTalentData = preload("res://upgrades/meta/meta_radiance.tres")
const CHAR_PYRO: CharacterData = preload("res://entities/player/char_pyromancer.tres")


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


func test_derived_rng_retains_recorded_sequence_and_parent_independence() -> void:
	var parent_rng: SeededRng = SeededRng.new(4242)
	var control_rng: SeededRng = SeededRng.new(4242)
	var child_rng: SeededRng = parent_rng.derive("waves") as SeededRng
	assert_true(child_rng != null)
	# Recorded from the original implementation in the pinned 4.7.2 release EXE.
	var recorded: Array[int] = [487038, 43787, 567576, 394188, 585858,
		442363, 196171, 506864, 326123, 694979]
	for expected: int in recorded:
		assert_eq(child_rng.randi_range(0, 1000000), expected)
	for index: int in range(10):
		assert_eq(parent_rng.randi_range(0, 1000000), control_rng.randi_range(0, 1000000))
	var other_rng: SeededRng = SeededRng.new(4242).derive("drops") as SeededRng
	assert_true(other_rng.randi_range(0, 1000000) != recorded[0])


func test_health_and_hurtbox_lit_vs_dark_and_armor() -> void:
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

	hurtbox.damage_multiplier = 1.0
	hurtbox.armor = 4
	var armored_dmg: int = hurtbox.take_hit(10)
	assert_eq(armored_dmg, 6)

	hurtbox.take_hit(200)
	assert_eq(health.current_health, 0)
	assert_signal_emitted(health, "died")


func test_light_radius_fuel_decay_refill_and_overdrive() -> void:
	var light: LightRadius = add_scene("res://components/light_radius/light_radius.tscn") as LightRadius
	if not assert_not_null(light):
		return
	light.auto_decay = false
	light.configure(220.0, 90.0, 100.0, 2.0)
	assert_almost_eq(light.get_effective_radius(), 220.0)

	assert_true(light.trigger_overdrive(25.0, 3.0))
	assert_true(light.is_overdrive_active())
	assert_almost_eq(light.current_fuel, 75.0)
	assert_almost_eq(light.get_lit_damage_multiplier(), 1.60)
	assert_gt(light.get_effective_radius(), 220.0)

	light.step_decay(25.0)
	assert_almost_eq(light.current_fuel, 25.0)

	var overflow: float = light.add_fuel(95.0)
	assert_almost_eq(light.current_fuel, 100.0)
	assert_almost_eq(overflow, 20.0)


func test_game_state_level_up_and_meta_separation() -> void:
	var had_save: bool = FileAccess.file_exists(SaveService.DEFAULT_SAVE_PATH)
	var saved_meta: Dictionary = GameState.to_meta_dict()
	GameState.unlocked_achievements = [&"ach_first_watch"]
	var prev_embers: int = GameState.total_soul_embers
	var prev_runs: int = GameState.runs_played
	watch_signals(EventBus)

	GameState.start_run(777, 180.0)
	assert_true(GameState.is_run_active)
	assert_eq(GameState.level, 1)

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
	_restore_save_file(had_save)


func test_weapon_evolution_and_meta_progression() -> void:
	var had_save: bool = FileAccess.file_exists(SaveService.DEFAULT_SAVE_PATH)
	var saved_meta: Dictionary = GameState.to_meta_dict()
	watch_signals(EventBus)

	GameState.total_soul_embers = 100
	GameState.meta_talent_ranks.clear()
	assert_true(GameState.buy_meta_talent(META_RADIANCE))
	assert_eq(GameState.get_meta_talent_rank(&"meta_radiance"), 1)
	assert_eq(GameState.total_soul_embers, 90)

	assert_true(GameState.unlock_character(CHAR_PYRO))
	assert_true(GameState.is_character_unlocked(&"pyromancer"))
	GameState.selected_character_id = &"pyromancer"

	GameState.start_run(900, 180.0)
	assert_almost_eq(GameState.get_stat(&"radius_multiplier", 1.0), 1.08)
	assert_almost_eq(GameState.get_stat(&"cinder_orbit_rank", 0.0), 1.0)

	GameState.apply_upgrade(SEARING_BOLT_UPG)
	GameState.apply_upgrade(BOLT_MASTERY_UPG)
	GameState.apply_upgrade(BOLT_MASTERY_UPG)
	GameState.apply_upgrade(BOLT_MASTERY_UPG)
	assert_true(GameState.is_weapon_evolved(&"lantern_bolt"))
	assert_signal_emitted(EventBus, "weapon_evolved")

	GameState.apply_upgrade(IRON_WARD_UPG)
	assert_almost_eq(GameState.get_stat(&"armor_bonus", 0.0), 2.0)

	GameState.is_run_active = false
	GameState.apply_meta_dict(saved_meta)
	_restore_save_file(had_save)


func test_save_service_atomic_roundtrip_and_version_guard() -> void:
	var saved_meta: Dictionary = GameState.to_meta_dict()
	var test_path: String = "user://test_save_roundtrip.json"

	GameState.total_soul_embers = 42
	GameState.runs_played = 3
	GameState.best_survival_time = 123.5
	GameState.ads_removed = true
	GameState.meta_talent_ranks = {&"meta_might": 2}
	GameState.unlocked_characters = [&"keeper", &"templar"]
	GameState.selected_character_id = &"templar"
	GameState.selected_stage_id = &"abyssal_ruins"
	assert_true(SaveService.save_to_path(test_path))

	GameState.total_soul_embers = 0
	GameState.runs_played = 0
	GameState.best_survival_time = 0.0
	GameState.ads_removed = false
	GameState.meta_talent_ranks.clear()
	GameState.unlocked_characters = [&"keeper"]
	GameState.selected_character_id = &"keeper"
	GameState.selected_stage_id = &"graveyard"
	assert_true(SaveService.load_from_path(test_path))
	assert_eq(GameState.total_soul_embers, 42)
	assert_eq(GameState.runs_played, 3)
	assert_almost_eq(GameState.best_survival_time, 123.5)
	assert_true(GameState.ads_removed)
	assert_eq(GameState.get_meta_talent_rank(&"meta_might"), 2)
	assert_true(GameState.is_character_unlocked(&"templar"))
	assert_eq(GameState.selected_character_id, &"templar")
	assert_eq(GameState.selected_stage_id, &"abyssal_ruins")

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


func test_m3_settings_damage_numbers_and_platform_channels() -> void:
	var had_save: bool = FileAccess.file_exists(SaveService.DEFAULT_SAVE_PATH)
	var saved_meta: Dictionary = GameState.to_meta_dict()
	var prev_shake: float = Settings.screen_shake_scale
	var prev_dmg_num: bool = Settings.show_damage_numbers
	var prev_flash: bool = Settings.reduce_flashing

	Settings.set_screen_shake_scale(0.65)
	Settings.set_show_damage_numbers(false)
	Settings.set_reduce_flashing(true)
	assert_almost_eq(Settings.screen_shake_scale, 0.65)
	assert_false(Settings.show_damage_numbers)
	assert_true(Settings.reduce_flashing)

	var dmg_pool := ObjectPool.new()
	dmg_pool.scene = DAMAGE_NUMBER_SCENE
	dmg_pool.initial_size = 2
	add_child_autofree(dmg_pool)
	var dmg: DamageNumber = dmg_pool.acquire() as DamageNumber
	assert_not_null(dmg)
	dmg.setup(Vector2(10.0, 20.0), 28, true, true, dmg_pool)
	assert_true(dmg.visible)
	dmg_pool.release(dmg)

	var spark_pool := ObjectPool.new()
	spark_pool.scene = HIT_SPARK_SCENE
	spark_pool.initial_size = 2
	add_child_autofree(spark_pool)
	var spark: HitSpark = spark_pool.acquire() as HitSpark
	assert_not_null(spark)
	spark.setup(Vector2(30.0, 40.0), Color.GOLD, true, spark_pool)
	assert_true(spark.visible)
	spark_pool.release(spark)

	var prior_ads_removed: bool = GameState.ads_removed
	watch_signals(PlatformServices)
	assert_false(PlatformServices.purchase_remove_ads())
	assert_eq(GameState.ads_removed, prior_ads_removed)
	assert_signal_emitted_with(PlatformServices, "iap_completed", [&"remove_ads", false])
	PlatformServices.request_rewarded_ad("revive_full_fuel")
	assert_signal_emitted_with(PlatformServices, "rewarded_ad_completed",
		["revive_full_fuel", PlatformServices.is_rewarded_placement_available()])
	assert_false(PlatformServices.uses_ad_for_blessing())

	Settings.set_screen_shake_scale(prev_shake)
	Settings.set_show_damage_numbers(prev_dmg_num)
	Settings.set_reduce_flashing(prev_flash)
	GameState.apply_meta_dict(saved_meta)
	_restore_save_file(had_save)


func test_m4_solar_cross_evolution_braziers_difficulty_and_achievements() -> void:
	var had_save: bool = FileAccess.file_exists(SaveService.DEFAULT_SAVE_PATH)
	var saved_meta: Dictionary = GameState.to_meta_dict()
	GameState.unlocked_achievements.clear()
	GameState.braziers_lit_all_time = 0
	GameState.bosses_defeated_all_time = 0
	GameState.selected_difficulty_tier = 3
	assert_almost_eq(GameState.get_difficulty_hp_multiplier(), 1.75)
	assert_almost_eq(GameState.get_difficulty_reward_multiplier(), 1.80)

	GameState.start_run(999, 180.0)
	GameState.apply_upgrade(BOLT_MASTERY_UPG)
	for _i in range(4):
		GameState.apply_upgrade(SOLAR_CROSS_UPG)
	assert_true(GameState.is_weapon_evolved(&"solar_cross"))
	assert_true(GameState.is_achievement_unlocked(&"ach_first_evolution"))

	for _i in range(5):
		GameState.record_brazier_lit()
	assert_true(GameState.is_achievement_unlocked(&"ach_brazier_keeper"))

	GameState.record_boss_defeated()
	assert_true(GameState.is_achievement_unlocked(&"ach_colossus_bane"))

	GameState.is_run_active = false
	GameState.apply_meta_dict(saved_meta)
	_restore_save_file(had_save)


func test_pixellab_animated_sprites_and_sprite_frames_bound() -> void:
	for ch in GameState.CHARACTERS:
		assert_not_null(ch.sprite_texture)
		assert_not_null(ch.sprite_frames)
		assert_true(ch.sprite_frames.has_animation(&"idle"))
		assert_true(ch.sprite_frames.has_animation(&"walk"))
		assert_eq(ch.sprite_frames.get_frame_count(&"idle"), 4)
		assert_eq(ch.sprite_frames.get_frame_count(&"walk"), 6)

	var player: Player = add_scene("res://entities/player/player.tscn") as Player
	assert_not_null(player)
	var player_anim: AnimatedSprite2D = player.get_node_or_null("Visuals/AnimSprite") as AnimatedSprite2D
	assert_not_null(player_anim)
	assert_not_null(player_anim.sprite_frames)

	var enemy_scenes: Array[String] = [
		"res://entities/enemies/slime/slime.tscn",
		"res://entities/enemies/shadow_bat/shadow_bat.tscn",
		"res://entities/enemies/gloom_wisp/gloom_wisp.tscn",
		"res://entities/enemies/abyss_herald/abyss_herald.tscn",
		"res://entities/enemies/dusk_colossus/dusk_colossus.tscn",
		"res://entities/enemies/night_archbishop/night_archbishop.tscn",
	]
	for scene_path in enemy_scenes:
		var enemy: EnemyBase = add_scene(scene_path) as EnemyBase
		assert_not_null(enemy)
		assert_not_null(enemy.enemy_data.sprite_frames)
		assert_true(enemy.enemy_data.sprite_frames.has_animation(&"move"))
		assert_eq(enemy.enemy_data.sprite_frames.get_frame_count(&"move"), 6)
		var eanim: AnimatedSprite2D = enemy.get_node_or_null("Visuals/AnimSprite") as AnimatedSprite2D
		assert_not_null(eanim)
		assert_not_null(eanim.sprite_frames)


func _restore_save_file(had_save: bool) -> void:
	if had_save:
		SaveService.save_game()
	else:
		for suffix in ["", ".bak", ".tmp"]:
			var p: String = SaveService.DEFAULT_SAVE_PATH + suffix
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
