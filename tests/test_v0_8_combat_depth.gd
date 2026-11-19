extends "res://tests/test_case.gd"
## v0.8 战斗节奏与爽感重构验证：觉醒箱零吸附、本命灯技（1+4五武体系）、无转圈槽位、三大跨技能质变引擎与双层敌弹博弈。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _world(hero: String = "ah_ying", seed_val: int = 2080) -> NightWorld:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var session: NightSession = NightSession.new()
	session.setup(CONTENT, hero, {}, seed_val)
	world.start(session)
	return world


func test_catalyst_chest_has_strictly_zero_magnet_and_opens_only_on_direct_step() -> void:
	var world: NightWorld = _world("ah_ying")
	world.session.wicks["bottle"] = 5
	assert_gt(world.session.pickup_magnet_multiplier(), 1.5)

	world._spawn_catalyst(Vector2(65.0, 0.0))
	assert_eq(world.catalysts.size(), 1)
	var chest: CatalystChest = world.catalysts[0]
	for step_idx: int in range(10):
		world._tick_catalysts(0.1)
	assert_eq(world.catalysts.size(), 1, "Catalyst chest is never magnetically pulled at 65px")
	assert_almost_eq(chest.position.x, 65.0, 0.001, "Catalyst chest position stays fixed")

	# Closing a beacon purification polygon directly over the chest also never pulls it
	var poly: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -90.0), Vector2(140.0, -90.0), Vector2(70.0, 110.0)
	])
	world._resolve_polygon_purification(poly, 50.0, true)
	world._tick_catalysts(0.2)
	assert_eq(world.catalysts.size(), 1, "Beacon loop never magnetizes CatalystChest")
	assert_almost_eq(chest.position.x, 65.0, 0.001)

	# Stepping within <= 21px center distance opens the chest immediately
	world.hero.position = Vector2(50.0, 0.0)
	world._tick_catalysts(0.05)
	assert_eq(world.catalysts.size(), 0)
	assert_eq(world.session.pending_catalysts, 1)
	world.stop()


func test_four_character_signatures_open_four_active_slots_and_awaken_cleanly() -> void:
	var expected_sigs: Dictionary[String, String] = {
		"ah_ying": "sig_ying",
		"hua_ling": "sig_hua",
		"xing_chuan": "sig_xing",
		"tong_hu": "sig_tong",
	}
	for hero_id: String in expected_sigs:
		var world: NightWorld = _world(hero_id)
		assert_eq(world.session.signature_id, expected_sigs[hero_id])
		assert_eq(world.session.signature_rank, 1)
		assert_false(world.session.signature_awakened)
		assert_eq(world.session.arts.size(), 0, "All 4 general active slots start open")

		# Equip 4 distinct active weapons alongside the character's signature (1 + 4 = 5 weapons)
		for aid: String in ["beacon", "pulse", "orbit", "prism"]:
			var choice: Dictionary = CONTENT.find_entry(CONTENT.arts, aid).duplicate(true)
			choice["kind"] = "art"
			world.session.apply_choice(choice)
		assert_eq(world.session.arts.size(), 4)

		# Fire signature attack against a nearby dummy
		var dummy: ShadowEnemy = world.spawn_enemy(0, true)
		dummy.position = Vector2(95.0, 0.0)
		dummy.hp = 800.0
		world.cooldowns = {"beacon": 9.0, "pulse": 9.0, "orbit": 9.0, "prism": 9.0}
		world._sig_cd_left = 0.0
		world._tick_weapons(0.02, 220.0)
		for step_i: int in range(5):
			world._tick_shots(0.03)
		assert_lt(dummy.hp, 800.0, hero_id + " signature weapon damages enemies independently")

		# Upgrade signature to Lv.5 + matching tag -> Catalyst offers sig_awaken
		world.session.signature_rank = 5
		var sig_entry: Dictionary = world.session.signature_entry()
		world.session.wicks[str(sig_entry.wick)] = 1
		assert_true(world.session.can_awaken_signature())
		var cat_cards: Array[Dictionary] = world.session.catalyst_choices()
		var found_sig_awk: bool = false
		for card: Dictionary in cat_cards:
			if str(card.kind) == "sig_awaken":
				found_sig_awk = true
				world.session.opening_catalyst = true
				world.session.apply_choice(card)
				break
		assert_true(found_sig_awk, hero_id + " catalyst offers signature awakening")
		assert_true(world.session.signature_awakened)
		world.stop()


func test_active_slots_hide_radial_cooldown_and_lv1_cds_are_stretched() -> void:
	for art: Dictionary in CONTENT.arts:
		assert_true(float(art.cooldown) >= 1.8, str(art.id) + " Lv.1 cooldown >= 1.8s")

	var slot: NightAbilitySlot = add_scene("res://ui/night/ability_slot.tscn") as NightAbilitySlot
	slot.present("beacon", 3, false, 3.2, 4.6)
	assert_almost_eq(slot.cooldown_ratio, 0.0)
	assert_false(slot._cd_text.visible)


func test_three_cross_awakening_synergy_engines_and_tighter_xp_curve() -> void:
	assert_eq(NightSession.xp_required(1), 18)
	assert_gt(NightSession.xp_required(12), 1000)
	assert_gt(NightSession.xp_required(18), 3500)

	var world: NightWorld = _world("tong_hu")
	world._invulnerable_left = 0.0
	world.session.signature_rank = 5
	world.session.signature_awakened = true
	world.session.arts = {"pulse": 5, "beacon": 5}
	world.session.awakened = {"pulse": true, "beacon": true}
	world.cooldowns = {"pulse": 2.4, "beacon": 2.4}

	# Engine 1: Awakened sig_tong builds Radiant Shield, boosts skill area, and counter-novas on overflow/hit
	var mob: ShadowEnemy = world.spawn_enemy(5, true)
	mob.position = Vector2(90.0, 0.0)
	mob.hp = 4000.0
	var base_area: float = world.session.skill_area_multiplier(true, false)
	world._sig_cd_left = 0.0
	world._tick_signature_weapon(0.02, 220.0, base_area)
	assert_gt(world._radiant_shield, 0.0, "Awakened sig_tong stacks Radiant Shield")
	var boosted_area: float = world.session.skill_area_multiplier(true, world._radiant_shield > 0.0)
	assert_almost_eq(boosted_area / base_area, 1.30, 0.001)

	# Overflowing Radiant Shield triggers Radiant Counter-Nova & refunds 0.4s active CDs
	var hp_before_nova: float = mob.hp
	world._radiant_nova_cd = 0.0
	world._grant_radiant_shield(500.0)
	assert_lt(mob.hp, hp_before_nova, "Radiant shield overflow triggers Counter-Nova damage")
	assert_lt(world.cooldowns["beacon"], 2.4, "Counter-Nova refunds active cooldowns")

	# Engine 2: Friendly projectile crossing a golden leyline empowers damage (1.45x) and speed (1.35x)
	world.leylines.append({
		"polygon": PackedVector2Array([
			Vector2(50.0, -80.0), Vector2(50.0, 80.0), Vector2(180.0, 0.0)
		]),
		"left": 5.0,
		"tick": 0.5,
		"damage": 20.0,
	})
	var shot: GlimmerShot = world.fire(Vector2(45.0, 0.0), Vector2.RIGHT, 40.0, 400.0, "firefly")
	var raw_dmg: float = shot.damage
	var raw_spd: float = shot.speed
	world._tick_shots(0.02)
	assert_true(shot.empowered, "Projectile crossing leyline becomes empowered")
	assert_almost_eq(shot.damage, raw_dmg * 1.45, 0.01)
	assert_almost_eq(shot.speed, raw_spd * 1.35, 0.01)

	# Engine 3: Awakened pulse (晨钟) detonates Shadow Cores and refunds 0.35s CD per core
	world._spawn_glimmer(Vector2(75.0, 15.0), 8, true)
	world._spawn_glimmer(Vector2(-65.0, -10.0), 8, true)
	world.cooldowns["beacon"] = 2.5
	var pulse_art: Dictionary = CONTENT.find_entry(CONTENT.arts, "pulse")
	world._cast_weapon("pulse", pulse_art, 5, true, 90.0, 220.0, 1.2, 0)
	assert_almost_eq(world.cooldowns["beacon"], 1.8, 0.01, "2 detonated cores refund 0.7s CD")
	world.stop()


func test_destructible_shadow_bolts_vs_indestructible_abyss_orbs() -> void:
	var world: NightWorld = _world("hua_ling")
	var light_bolt: GlimmerShot = world._fire_enemy_shot(
		Vector2(85.0, 0.0), Vector2.LEFT, 8.0, 205.0, "shadow_bolt")
	var heavy_orb: GlimmerShot = world._fire_enemy_shot(
		Vector2(85.0, 12.0), Vector2.LEFT, 18.0, 162.0, "abyss_orb")
	assert_true(light_bolt.destructible)
	assert_false(heavy_orb.destructible)
	assert_eq(world.shots.size(), 2)

	# Hua Ling's fan signature slices light shadow_bolt while heavy abyss_orb survives!
	world.hero.facing = Vector2.RIGHT
	world._sig_cd_left = 0.0
	world._tick_signature_weapon(0.02, 220.0, 1.0)
	assert_eq(world.shots.size(), 1, "Destructible shadow_bolt is sliced out of the air")
	assert_eq(world.shots[0].kind, "abyss_orb", "Elite/Boss abyss_orb cannot be destroyed by skills")

	# Verify Elite dark_pulse spawns 3 indestructible abyss_orbs
	var elite: ShadowEnemy = world.spawn_enemy(5, true)
	elite.position = Vector2(200.0, 0.0)
	elite.cast_kind = "dark_pulse"
	world._resolve_enemy_cast(elite)
	var orb_count: int = 0
	for s: GlimmerShot in world.shots:
		if s.kind == "abyss_orb" and not s.destructible:
			orb_count += 1
	assert_eq(orb_count, 4, "1 existing + 3 newly fired elite abyss_orbs")
	world.stop()


func test_lv5_skill_and_signature_awaken_from_catalyst_with_zero_passives() -> void:
	var world: NightWorld = _world("ah_ying")
	assert_true(world.session.wicks.is_empty(), "Player owns zero passives")
	world.session.signature_rank = 5
	world.session.arts["beacon"] = 5
	assert_true(world.session.can_awaken_signature(), "Lv.5 signature awakens without passive lock")
	var beacon_entry: Dictionary = CONTENT.find_entry(CONTENT.arts, "beacon")
	assert_true(world.session.can_awaken_art(beacon_entry), "Lv.5 art awakens without passive lock")
	var cards: Array[Dictionary] = world.session.catalyst_choices()
	assert_eq(str(cards[0].kind), "sig_awaken")
	assert_eq(str(cards[1].kind), "awaken")
	assert_eq(str(cards[1].id), "beacon")
	world.stop()


func test_four_property_driven_character_synergy_engines() -> void:
	# 1. Ah Ying: every 4 skill casts trigger Golden Spark Cascade (auto-vacuum glimmers + 3 sparks)
	var w_ying: NightWorld = _world("ah_ying")
	w_ying._spawn_glimmer(Vector2(210.0, 0.0), 5, false)
	var mob_y: ShadowEnemy = w_ying.spawn_enemy(0, true)
	mob_y.position = Vector2(180.0, 0.0)
	mob_y.hp = 500.0
	for c_idx: int in range(4):
		w_ying._on_skill_cast()
	assert_true(w_ying.glimmers[0].magnetized, "4 casts trigger Ah Ying ember vacuum")
	assert_lt(mob_y.hp, 500.0, "4 casts fire Ah Ying resonance sparks")
	w_ying.stop()

	# 2. Hua Ling: slicing bullets / multi-hit charges step wave + double cast without moving
	var w_hua: NightWorld = _world("hua_ling")
	for b_i: int in range(5):
		w_hua._fire_enemy_shot(Vector2(80.0, 0.0), Vector2.LEFT, 6.0, 200.0, "shadow_bolt")
	w_hua.destroy_enemy_bolts_in_radius(Vector2(80.0, 0.0), 40.0)
	assert_true(w_hua._double_cast_ready, "Slicing bullets feeds Hua Ling double-cast charge")
	assert_gt(w_hua._hua_ling_haste_left, 0.0, "Slicing bullets grants Hua Ling haste")
	w_hua.stop()

	# 3. Xing Chuan: 6 outer-ring crits call down a free starlight meteor
	var w_xing: NightWorld = _world("xing_chuan")
	var mob_x: ShadowEnemy = w_xing.spawn_enemy(5, true)
	mob_x.position = Vector2(150.0, 0.0)
	mob_x.hp = 1000.0
	for k_i: int in range(6):
		w_xing._on_xing_chuan_crit(mob_x.position)
	assert_lt(mob_x.hp, 1000.0, "6 crit marks call down Xing Chuan starlight meteor")
	w_xing.stop()

	# 4. Tong Hu: casting skills refills steam shield and overflows into pressurized radiant shield
	var w_tong: NightWorld = _world("tong_hu")
	w_tong._hero_shield = 10.0
	w_tong._on_skill_cast()
	assert_almost_eq(w_tong._hero_shield, 14.5, 0.01, "Skill cast pumps Tong Hu steam shield")
	w_tong._hero_shield = w_tong.session.tong_hu_max_shield()
	w_tong._on_skill_cast()
	assert_gt(w_tong._radiant_shield, 0.0, "Full steam shield overflows into pressurized blast charge")
	w_tong.stop()
