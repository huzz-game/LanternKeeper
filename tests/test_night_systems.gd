extends "res://tests/test_case.gd"
## 新版规则与完整应用流程回归。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _session(hero: String = "ah_ying") -> NightSession:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, hero, {}, 1261)
	return model


func test_flower_grid_idempotence_erosion_and_bounds() -> void:
	var field: BloomField = add_scene("res://game/bloom/bloom_field.tscn") as BloomField
	var polygon: PackedVector2Array = PackedVector2Array([
		Vector2(-64, -64), Vector2(64, -64), Vector2(64, 64), Vector2(-64, 64)])
	assert_eq(field.fill_polygon(polygon), 16)
	assert_eq(field.fill_polygon(polygon), 0)
	assert_eq(field.flower_count, 16)
	assert_true(field.is_flower(Vector2.ZERO))
	assert_false(field.is_flower(Vector2(9000, 9000)))
	field.erode(Vector2.ZERO, 100.0)
	assert_eq(field.flower_count, 0)
	assert_almost_eq(field.ratio(), 0.0)


func test_trail_closes_square_and_rejects_tiny_loop() -> void:
	var trail: TrailRecorder = add_scene("res://game/bloom/trail_recorder.tscn") as TrailRecorder
	watch_signals(trail)
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2(128, 0), Vector2(128, 128),
		Vector2(0, 128), Vector2.ZERO]
	for edge: int in range(4):
		for step: int in range(8):
			trail.track(corners[edge].lerp(corners[edge + 1], step / 8.0), 0.08)
	trail.track(Vector2.ZERO, 0.08)
	assert_signal_emitted(trail, "loop_closed")
	assert_almost_eq(TrailRecorder.polygon_area(PackedVector2Array(corners)), 16384.0)
	var tiny: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(2, 2)])
	assert_lt(TrailRecorder.polygon_area(tiny), trail.min_area)


func test_dawn_requires_boss_and_is_frame_rate_independent() -> void:
	var model: NightSession = _session()
	model.advance_dawn(600.0, 0.0)
	assert_almost_eq(model.dawn, 0.8)
	model.boss_spawned = true
	model.advance_dawn(600.0, 1.0)
	assert_almost_eq(model.dawn, 0.8)
	model.boss_defeated = true
	model.advance_dawn(120.0, 0.0)
	assert_almost_eq(model.dawn, 1.0)
	var second: NightSession = _session()
	for i: int in range(100):
		second.advance_dawn(0.1, 0.4)
	var third: NightSession = _session()
	third.advance_dawn(10.0, 0.4)
	assert_almost_eq(second.dawn, third.dawn)


func test_card_slots_caps_and_evolution_guarantee() -> void:
	var model: NightSession = _session()
	model.arts = {"firefly": 5, "pulse": 5, "orbit": 5, "beacon": 5}
	model.wicks = {"burn": 5, "haste": 5, "guard": 5, "pull": 5, "split": 5, "scope": 5}
	for normal_card: Dictionary in model.choices():
		assert_true(str(normal_card.kind) != "art")
		assert_true(str(normal_card.kind) != "wick")
		assert_true(str(normal_card.kind) != "awaken")
	var cards: Array[Dictionary] = model.catalyst_choices()
	assert_eq(str(cards[0].kind), "awaken")
	for step: int in range(4):
		var next_cards: Array[Dictionary] = model.catalyst_choices()
		assert_eq(str(next_cards[0].kind), "awaken")
		model.pending_catalysts = 1
		model.opening_catalyst = true
		model.apply_choice(next_cards[0])
		assert_true(model.awakened.has(str(next_cards[0].id)))
	for card: Dictionary in model.choices():
		assert_true(str(card.kind) != "art")
		assert_true(str(card.kind) != "wick")


func test_seeded_cards_and_low_fuel_radius() -> void:
	var first: NightSession = _session()
	var second: NightSession = _session()
	assert_eq(first.choices(), second.choices())
	# 方案 A：灯火蓄能改为 3 格战斗技能能量，不再导致基础光域缩水
	first.fuel = 0.0
	assert_almost_eq(first.radius(), 200.0)
	first.fuel = 100.0
	assert_almost_eq(first.radius(), 200.0)
	first.add_xp(200)
	assert_gt(first.level, 1)
	assert_eq(first.pending_levels, first.level - 1)


func test_profile_backup_and_future_version_protection() -> void:
	var original: Dictionary = NightProfile.payload().duplicate(true)
	var original_read_only: bool = NightProfile.read_only
	var path: String = "user://night_profile_test.json"
	NightProfile.read_only = false
	NightProfile.stardust = 42
	assert_true(NightProfile.save_profile(path))
	NightProfile.stardust = 84
	assert_true(NightProfile.save_profile(path))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("broken")
	file.close()
	assert_true(NightProfile.load_profile(path))
	assert_eq(NightProfile.stardust, 42)
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{\"version\":999}")
	file.close()
	assert_false(NightProfile.load_profile(path))
	assert_true(NightProfile.read_only)
	assert_false(NightProfile.save_profile(path))
	NightProfile.apply_payload(original)
	NightProfile.read_only = original_read_only
	NightProfile.last_error = ""
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func test_final_settlement_is_idempotent() -> void:
	var original: Dictionary = NightProfile.payload().duplicate(true)
	var model: NightSession = _session()
	model.kills = 30
	model.dawn = 1.0
	var before: int = NightProfile.stardust
	var before_runs: int = NightProfile.runs
	var reward: int = NightProfile.settle(model, true)
	assert_gt(reward, 0)
	assert_eq(NightProfile.stardust, before + reward)
	NightProfile.settle(model, true)
	assert_eq(NightProfile.stardust, before + reward)
	assert_eq(NightProfile.runs, before_runs + 1)
	NightProfile.apply_payload(original)
	NightProfile.save_profile()


func test_world_revive_and_boss_gate() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	var model: NightSession = _session()
	world.start(model)
	world.set_physics_process(false)
	model.health = 0.0
	assert_true(world.revive())
	assert_eq(model.revives, 1)
	assert_almost_eq(model.health, model.max_health())
	assert_false(world.revive())
	model.dawn = 0.8
	world._tick_spawning(0.0)
	assert_not_null(world.boss)
	assert_true(model.boss_spawned)
	world.boss.position = world.hero.position
	world.deal_damage(world.boss, world.boss.maximum_hp * 2.0)
	assert_true(model.boss_defeated)
	assert_almost_eq(world.boss_hp, 0.0)
	world.stop()


func test_all_arts_characters_and_enemy_pool_reset() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	for hero: Dictionary in CONTENT.characters:
		var model: NightSession = _session(str(hero.id))
		world.start(model)
		for art: Dictionary in CONTENT.arts:
			model.arts[str(art.id)] = 5
			model.awakened[str(art.id)] = true
		for i: int in range(8):
			var enemy: ShadowEnemy = world.spawn_enemy(i)
			enemy.position = Vector2(20.0 + i * 15.0, 0)
		world.field.illuminate(Vector2.ZERO, 300.0, 4.0)
		world._tick_weapons(0.1, 300.0)
		world._tick_shots(0.1)
		world.use_active()
		model.charge = CONTENT.ultimate_charge
		world.use_ultimate()
		assert_almost_eq(model.charge, 0.0)
		assert_gt(world.active_left, 0.0)
		world.stop()
		assert_eq(world.enemies.size(), 0)
		assert_eq(world.shots.size(), 0)
		assert_eq(world.glimmers.size(), 0)
		await wait_frames(1)


func test_long_night_requires_two_bosses() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	var model: NightSession = _session()
	model.long_night = true
	model.map_id = "crystal"
	world.start(model)
	world.set_physics_process(false)
	model.advance_dawn(10000.0, 1.0)
	assert_almost_eq(model.dawn, 0.4)
	world._tick_spawning(0.0)
	assert_not_null(world.boss)
	world.deal_damage(world.boss, world.boss.maximum_hp * 2.0)
	assert_eq(model.bosses_defeated, 1)
	assert_false(model.boss_defeated)
	assert_false(model.boss_spawned)
	model.advance_dawn(10000.0, 1.0)
	assert_almost_eq(model.dawn, 0.8)
	world._tick_spawning(0.0)
	assert_not_null(world.boss)
	world.deal_damage(world.boss, world.boss.maximum_hp * 2.0)
	assert_eq(model.bosses_defeated, 2)
	assert_true(model.boss_defeated)
	model.advance_dawn(10000.0, 1.0)
	assert_almost_eq(model.dawn, 1.0)
	world.stop()


func test_prism_chain_hits_distinct_enemies() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	var model: NightSession = _session("xing_chuan")
	model.arts["prism"] = 1
	world.start(model)
	world._sig_cd_left = 5.0
	world.set_physics_process(false)
	var first: ShadowEnemy = world.spawn_enemy(5)
	var second: ShadowEnemy = world.spawn_enemy(5)
	first.position = Vector2(40, 0)
	second.position = Vector2(80, 0)
	first.hp = 1000.0
	second.hp = 1000.0
	world._tick_weapons(0.1, 200.0)
	assert_lt(first.hp, 1000.0)
	assert_lt(second.hp, 1000.0)
	assert_gt(first.hp, 900.0)
	world.stop()


func test_application_upgrade_pause_and_end_flow() -> void:
	var original: Dictionary = NightProfile.payload().duplicate(true)
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(123)
	assert_eq(app.page, "hud")
	app.session.add_xp(20)
	app._on_choices_requested()
	assert_eq(app.page, "upgrade")
	assert_true(get_tree().paused)
	app._on_command_requested("upgrade", "0")
	assert_eq(app.page, "hud")
	assert_false(get_tree().paused)
	app._on_command_requested("pause", "")
	assert_eq(app.page, "pause")
	app._on_command_requested("settings", "")
	app._on_command_requested("settings_back", "")
	assert_eq(app.page, "pause")
	app._on_command_requested("resume", "")
	app._on_player_fell()
	assert_eq(app.page, "result")
	assert_false(app.session.settled)
	app._on_command_requested("revive", "")
	assert_eq(app.page, "hud")
	app._on_command_requested("abandon", "")
	assert_true(app.session.settled)
	app._on_command_requested("return", "")
	assert_eq(app.page, "menu")
	assert_false(get_tree().paused)
	NightProfile.apply_payload(original)
	NightProfile.save_profile()


func test_full_capacity_combat_stays_bounded_on_both_maps() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	for map_id: String in ["meadow", "crystal"]:
		var model: NightSession = _session()
		model.map_id = map_id
		model.arts = {"firefly": 5, "star": 5, "prism": 5, "thorn": 5}
		world.start(model)
		world._invulnerable_left = 1000.0
		for frame: int in range(600):
			while world.enemies.size() < CONTENT.max_enemies:
				var enemy: ShadowEnemy = world.spawn_enemy(frame % 5)
				assert_not_null(enemy)
				if enemy == null:
					break
				var angle: float = model.rng.randf_range(0.0, TAU)
				enemy.position = Vector2.from_angle(angle) * model.rng.randf_range(80.0, 300.0)
			world._physics_process(1.0 / 60.0)
			while model.pending_levels > 0:
				model.apply_choice(model.choices()[0])
			world.running = true
		assert_true(world.enemies.size() <= CONTENT.max_enemies)
		assert_true(world.shots.size() <= 128)
		assert_true(world.glimmers.size() <= 400)
		assert_gt(model.kills, 0)
		assert_gt(model.elapsed, 9.9)
		world.stop()
