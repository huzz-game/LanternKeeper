extends "res://tests/test_case.gd"
## 验证四项战斗手感与节奏改动：
## 1) 怪物之间空间哈希互斥碰撞；
## 2) 小怪x2 / 精英x5 / Bossx10 血量、移速平衡、选择性击退、精英与Boss高低频高威胁节奏；
## 3) 成波次（10~20只）阵型刷新；
## 4) 精英怪长间隔里程碑刷新（不廉价连刷）。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _make_world(hero_id: String = "ah_ying", seed_val: int = 7201) -> NightWorld:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, hero_id, {}, seed_val)
	world.start(model)
	return world


func test_enemy_to_enemy_separation_prevents_overlap_and_respects_mass() -> void:
	var world: NightWorld = _make_world("ah_ying", 7202)
	world.hero.position = Vector2(600.0, 600.0)
	var a: ShadowEnemy = world.spawn_enemy(0, true)
	var b: ShadowEnemy = world.spawn_enemy(0, true)
	a.position = Vector2(100.0, 100.0)
	b.position = Vector2(102.0, 100.0)
	var before_dist: float = a.position.distance_to(b.position)
	for _i: int in range(12):
		world._resolve_enemy_separation(0.05)
	var after_dist: float = a.position.distance_to(b.position)
	assert_gt(after_dist, before_dist + 20.0,
		"Overlapping mobs separate cleanly via enemy-enemy collision")
	assert_true(after_dist >= (a.separation_radius() + b.separation_radius()) * 0.85,
		"Separated mobs maintain their collision footprint")

	# Boss has much higher mass than small mob so mob flows around boss instead of shoving boss
	var boss_unit: ShadowEnemy = world.spawn_enemy(6, true)
	var mob: ShadowEnemy = world.spawn_enemy(0, true)
	boss_unit.position = Vector2(-200.0, 0.0)
	mob.position = Vector2(-190.0, 0.0)
	var boss_before: Vector2 = boss_unit.position
	var mob_before: Vector2 = mob.position
	for _j: int in range(8):
		world._resolve_enemy_separation(0.05)
	var boss_shift: float = boss_unit.position.distance_to(boss_before)
	var mob_shift: float = mob.position.distance_to(mob_before)
	assert_gt(mob_shift, boss_shift * 5.0,
		"Small mobs yield around heavy boss instead of pushing boss away")
	world.stop()


func test_hp_multipliers_speed_balance_and_selective_knockback() -> void:
	var world: NightWorld = _make_world("ah_ying", 7203)
	var expected_hp: Dictionary[String, float] = {
		"round": 40.0, "bat": 28.0, "moth": 24.0, "worm": 70.0, "mist": 160.0,
		"elite": 2000.0, "shield": 2500.0, "scissors": 1600.0,
		"eye": 52000.0, "witch": 55000.0,
	}
	var player_speed: float = world.session.speed()
	for entry: Dictionary in CONTENT.enemies:
		var eid: String = str(entry["id"])
		assert_almost_eq(float(entry["health"]), expected_hp[eid], 0.01,
			"Enemy %s HP matches updated multiplier" % eid)
		var spd: float = float(entry["speed"])
		assert_gt(spd, 95.0, "Enemy %s speed is fast enough to pressure player" % eid)
		assert_lt(spd, player_speed, "Player remains slightly faster than %s" % eid)

	# Non-knockback skills must deal ZERO knockback & ZERO hit-stun
	var mob: ShadowEnemy = world.spawn_enemy(0, true)
	mob.position = Vector2(100.0, 0.0)
	mob.hp = 500.0
	mob.maximum_hp = 500.0
	for non_kb_src: String in ["firefly", "sig_ying", "prism", "star", "orbit", "dandelion"]:
		mob.knockback = Vector2.ZERO
		mob._hit_stun_left = 0.0
		world.deal_damage(mob, 12.0, non_kb_src)
		assert_almost_eq(mob.knockback.length(), 0.0, 0.001,
			"Regular skill %s does not knock back enemies" % non_kb_src)
		assert_almost_eq(mob._hit_stun_left, 0.0, 0.001,
			"Regular skill %s does not hit-stun enemies" % non_kb_src)

	# Knockback-designated skills DO push normal mobs, partially push elites, never push bosses
	world.deal_damage(mob, 25.0, "pulse")
	assert_gt(mob.knockback.length(), 180.0, "Pulse knocks back normal mobs strongly")

	var elite: ShadowEnemy = world.spawn_enemy(5, true)
	elite.position = Vector2(120.0, 0.0)
	world.deal_damage(elite, 25.0, "sig_tong")
	assert_gt(elite.knockback.length(), 100.0)
	assert_lt(elite.knockback.length(), 200.0, "Elites resist part of knockback")
	assert_almost_eq(elite._hit_stun_left, 0.0, 0.001, "Elites are not stun-locked by hit-stun")

	var boss_unit: ShadowEnemy = world.spawn_enemy(6, true)
	boss_unit.position = Vector2(150.0, 0.0)
	world.deal_damage(boss_unit, 25.0, "sig_tong")
	assert_almost_eq(boss_unit.knockback.length(), 0.0, 0.001, "Bosses are immune to knockback")
	world.stop()


func test_elite_and_boss_threat_cadence_and_wave_and_elite_spacing() -> void:
	var world: NightWorld = _make_world("ah_ying", 7204)
	world._invulnerable_left = 0.0

	# 1. Wave spawning delivers 10~20 mobs per wave
	world._spawn_left = 0.0
	world._tick_spawning(0.0)
	var w1: int = world.enemies.size()
	assert_true(w1 >= CONTENT.wave_min_count and w1 <= CONTENT.wave_max_count,
		"First wave spawns 10~20 enemies as a cohesive pack (got %d)" % w1)

	# 2. Elite milestones are sparse (4 total, >= 0.16 dawn apart)
	assert_eq(NightWorld.ELITE_DAWN_STEPS.size(), 4)
	for idx: int in range(1, NightWorld.ELITE_DAWN_STEPS.size()):
		assert_true(NightWorld.ELITE_DAWN_STEPS[idx] - NightWorld.ELITE_DAWN_STEPS[idx - 1] >= 0.15,
			"Elite milestones are spaced widely apart so drops feel earned")

	# 3. Shield knight low-freq high-dmg cleave hits for ~1/3 player HP (~34 dmg)
	var knight: ShadowEnemy = world.spawn_enemy(8, true)
	knight.position = world.hero.position + Vector2(95.0, 0.0)
	knight.dash_dir = Vector2.LEFT
	knight.cast_kind = "cleave"
	var hp_before: float = world.session.health
	world._resolve_enemy_cast(knight)
	var expected_cleave: float = 34.0 * (1.0 - world.session.armor_reduction())
	assert_almost_eq(hp_before - world.session.health, expected_cleave, 0.5,
		"Shield knight heavy cleave chunks ~1/3 player HP")
	assert_gt(hp_before - world.session.health, 30.0,
		"Heavy cleave deals over 30 actual HP damage even after base armor")

	# 4. Scissors high-freq low-dmg triple scissor bolts fire even at long range (520px)
	world.shots.clear()
	var sc: ShadowEnemy = world.spawn_enemy(9, true)
	sc.position = world.hero.position + Vector2(520.0, 0.0)
	sc.behavior_left = 0.0
	world._tick_enemy_special(sc, "scissors", 520.0, 0.02)
	assert_eq(world.shots.size(), 3, "Scissors fires triple fast bolts from long range at high cadence")
	assert_almost_eq(sc.behavior_left, 1.7, 0.01)

	# 5. Shield knight triggers long-range shield_lance charge + 3 shockwaves at 520px
	world.shots.clear()
	var far_knight: ShadowEnemy = world.spawn_enemy(8, true)
	far_knight.position = world.hero.position + Vector2(520.0, 0.0)
	far_knight.behavior_left = 0.0
	world._tick_enemy_special(far_knight, "shield", 520.0, 0.02)
	assert_eq(far_knight.cast_kind, "shield_lance",
		"Shield knight initiates long-range shield charge lance from afar")
	world._resolve_enemy_cast(far_knight)
	assert_gt(far_knight.dash_left, 0.3, "Shield lance launches armored forward dash")
	assert_eq(world.shots.size(), 3, "Shield lance fires 3 heavy abyss shockwave orbs")

	# 6. Extinguisher elite casts dark_pulse from 540px and punishes distant hero with targeted hazard
	world.shots.clear()
	world.hazards.clear()
	var far_elite: ShadowEnemy = world.spawn_enemy(5, true)
	far_elite.position = world.hero.position + Vector2(-540.0, 0.0)
	far_elite.behavior_left = 0.0
	world._tick_enemy_special(far_elite, "elite", 540.0, 0.02)
	assert_eq(far_elite.cast_kind, "dark_pulse")
	world._resolve_enemy_cast(far_elite)
	assert_eq(world.shots.size(), 5, "Far elite fires 5 long-range abyss orbs")
	assert_eq(world.hazards.size(), 1, "Far elite drops targeted hazard pool under distant hero")

	# 7. Boss fires mid-cycle harass volley in between faster 3.8s major casts
	world.shots.clear()
	var eye: ShadowEnemy = world.spawn_enemy(6, true)
	eye.position = world.hero.position + Vector2(280.0, 0.0)
	eye.behavior_left = 2.5
	eye.boss_windup_left = 0.0
	eye.boss_harass_left = 0.0
	world._tick_boss_cast(eye, 0.05)
	assert_gt(world.shots.size(), 0, "Boss harasses with mid-cycle volley between major casts")
	world.stop()


func test_threat_pointers_show_direction_for_offscreen_and_dark_elites_and_boss() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(7205)
	app.world.set_physics_process(false)
	app.world.hero.position = Vector2.ZERO

	# Spawn off-screen Boss to the right and off-screen Elite above
	var eye: ShadowEnemy = app.world.spawn_enemy(6, true)
	eye.position = Vector2(760.0, 0.0)
	var knight: ShadowEnemy = app.world.spawn_enemy(8, true)
	knight.position = Vector2(0.0, -580.0)

	var markers: Array[Dictionary] = app.world.threat_indicators()
	assert_eq(markers.size(), 2, "Both off-screen Boss and Elite produce directional threat markers")
	assert_true(bool(markers[0]["is_boss"]), "Boss marker is prioritized first")
	app.ui.update_threat_indicators(markers, 0.016)
	var ptr0: ThreatPointer = app.ui._threat_pointers[0]
	var ptr1: ThreatPointer = app.ui._threat_pointers[1]
	assert_true(ptr0.visible and ptr1.visible)
	assert_not_null(ptr0._portrait.texture, "Boss pointer shows actual boss sprite texture")
	assert_eq(ptr0._tag.text, "首领")
	assert_eq(ptr1._tag.text, "精英")
	assert_gt(ptr0.position.x, 900.0, "Right-side boss pins pointer to right HUD edge")
	assert_lt(ptr1.position.y, 140.0, "Top-side elite pins pointer to top HUD edge")

	# Boss winding up switches label to casting alert
	eye.boss_windup_left = 0.6
	app.ui.update_threat_indicators(app.world.threat_indicators(), 0.016)
	assert_eq(ptr0._tag.text, "首领·蓄力")

	# Moving elite inside hero's lantern light hides its edge pointer while boss pointer remains
	knight.position = Vector2(80.0, 0.0)
	var markers_close: Array[Dictionary] = app.world.threat_indicators()
	assert_eq(markers_close.size(), 1, "Illuminated nearby elite hides its edge pointer")
	app.ui.update_threat_indicators(markers_close, 0.016)
	assert_true(ptr0.visible)
	assert_false(ptr1.visible)
	app.world.stop()
