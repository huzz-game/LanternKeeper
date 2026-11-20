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
	world._remove_enemy(mob)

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

	# Verify Elite dark_pulse spawns 5 indestructible abyss_orbs
	var elite: ShadowEnemy = world.spawn_enemy(5, true)
	elite.position = Vector2(200.0, 0.0)
	elite.cast_kind = "dark_pulse"
	world._resolve_enemy_cast(elite)
	var orb_count: int = 0
	for s: GlimmerShot in world.shots:
		if s.kind == "abyss_orb" and not s.destructible:
			orb_count += 1
	assert_eq(orb_count, 6, "1 existing + 5 newly fired elite abyss_orbs")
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


func test_awakened_beacon_star_does_not_freeze_player_movement() -> void:
	var world: NightWorld = _world("ah_ying")
	var poly: PackedVector2Array = PackedVector2Array([
		Vector2(-120.0, -90.0), Vector2(120.0, -90.0), Vector2(140.0, 80.0),
		Vector2(0.0, 130.0), Vector2(-140.0, 80.0)
	])
	world._resolve_polygon_purification(poly, 80.0, true)
	assert_almost_eq(world._impact_left, 0.0, 0.001,
		"Awakened beacon star skips global hit-stop to avoid repeated stutters")

	# Even when non-evolved hit-stop is active, player movement is never frozen
	world._resolve_polygon_purification(poly, 80.0, false)
	assert_gt(world._impact_left, 0.0)
	world.hero.position = Vector2.ZERO
	Input.action_press(&"move_right")
	world._physics_process(0.05)
	Input.action_release(&"move_right")
	assert_gt(world.hero.position.x, 1.0, "Player continues moving smoothly during enemy hit-stop")
	world.stop()


func test_enemy_hit_triggers_sparks_damage_numbers_recoil_and_hp_bar() -> void:
	var prev_dmg_setting: bool = Settings.show_damage_numbers
	Settings.show_damage_numbers = true
	var world: NightWorld = _world("ah_ying")
	var mob: ShadowEnemy = world.spawn_enemy(5, true)
	mob.position = Vector2(110.0, 0.0)
	mob.hp = 500.0
	mob.maximum_hp = 500.0
	world._frame_hit_vfx = 0
	world.deal_damage(mob, 48.0, "sig_tong")
	assert_gt(mob.flash_left, 0.1, "Heavy hit applies immediate bright white flash")
	assert_gt(mob.knockback.length(), 120.0, "Knockback-capable heavy skill imparts directional knockback (with elite resistance)")
	assert_gt(absf(mob._hit_tilt), 0.15, "Hit applies directional sprite tilt recoil")
	assert_gt(mob._hp_bar_left, 1.0, "Damaged non-boss enemy reveals overhead HP bar")
	assert_gt(world._spark_pool.in_use_count(), 0, "Hit spawns pooled HitSpark burst")
	assert_gt(world._damage_number_pool.in_use_count(), 0, "Hit spawns pooled DamageNumber pop")
	assert_gt(world._shake, 0.1, "Heavy hit adds subtle camera trauma micro-shake")
	world.stop()
	Settings.show_damage_numbers = prev_dmg_setting


func test_distinct_monster_death_styles_and_moth_volatile_explosion_damage() -> void:
	var world: NightWorld = _world("ah_ying")
	world._invulnerable_left = 0.0

	# Verify every monster uses its own dedicated PixelLab SpriteFrames death animation (tiered frame counts)
	var expected_death_frames: Dictionary[int, int] = {
		0: 8,   # 团团 (小怪极简)
		1: 8,   # 墨蝠 (小怪极简)
		2: 8,   # 扑灯蛾 (蓄燃爆开)
		3: 8,   # 蚀影虫 (小怪极简)
		4: 12,  # 大雾团 (两段)
		5: 12,  # 熄灯精 (两段)
		6: 20,  # 夜魇·大眼睛 (Boss 三段)
		7: 20,  # 夜魇·织雾婆 (Boss 三段)
		8: 16,  # 罩灯骑士 (两段)
		9: 12,  # 剪影匠 (两段)
	}
	for e_idx: int in expected_death_frames:
		var m: ShadowEnemy = world.spawn_enemy(e_idx, true)
		var eid: String = str(m.data.id)
		var lib: SpriteFrames = ShadowEnemy.ANIMATIONS[eid] as SpriteFrames
		assert_true(lib.has_animation(&"death"), "Monster %s has PixelLab death SpriteFrames" % eid)
		assert_eq(lib.get_frame_count(&"death"), expected_death_frames[e_idx],
			"Monster %s has tiered death frame count" % eid)
		if eid in ["mist", "elite", "shield", "scissors", "eye", "witch"]:
			assert_true(lib.has_animation(&"cast"), "Elite/Boss %s has PixelLab cast SpriteFrames" % eid)
		if e_idx in [0, 1, 3, 4, 8, 9]:
			m.position = Vector2(180.0 + float(e_idx) * 20.0, 0.0)
			world.deal_damage(m, 99999.0, "beacon_loop")
			var active_fx: EnemyDeathFx = world._death_fx_pool._in_use.back() as EnemyDeathFx
			assert_not_null(active_fx)
			assert_eq(active_fx._enemy_id, eid)
			assert_eq(active_fx._frame_count, expected_death_frames[e_idx])
		else:
			world._remove_enemy(m)

	# Moth volatile explosion: hurts BOTH nearby enemies and point-blank player after 0.18s fuse
	var moth: ShadowEnemy = world.spawn_enemy(2, true)
	moth.position = Vector2(45.0, 0.0)
	var bystander: ShadowEnemy = world.spawn_enemy(5, true)
	bystander.position = Vector2(95.0, 0.0)
	bystander.hp = 400.0
	var hp_hero_before: float = world.session.health
	world.deal_damage(moth, 999.0, "firefly")
	assert_eq(world._pending_explosions.size(), 1, "Dying moth schedules volatile phosphor blast")
	world._tick_pending_explosions(EnemyDeathFx.VOLATILE_FUSE + 0.02)
	assert_eq(world._pending_explosions.size(), 0)
	assert_lt(bystander.hp, 400.0, "Moth explosion chains AoE damage onto nearby enemies")
	assert_lt(world.session.health, hp_hero_before, "Moth explosion damages point-blank player")
	world.stop()


func test_dual_collider_hero_hurtbox_and_distinct_hurt_feedback() -> void:
	var world: NightWorld = _world("ah_ying")
	world._invulnerable_left = 0.0
	var hp_before: float = world.session.health
	# Spawn enemy projectile right at Ah Ying's visible torso (~42px above feet position!)
	var torso_pos: Vector2 = world.hero.get_hurtbox_center_world()
	assert_lt(torso_pos.y, world.hero.position.y - 25.0,
		"Combat hurtbox is above feet movement collider")
	world._fire_enemy_shot(torso_pos + Vector2(6.0, 0.0), Vector2.LEFT, 14.0, 120.0, "shadow_bolt")
	world._tick_shots(0.02)
	assert_lt(world.session.health, hp_before,
		"Enemy shot hitting visible torso registers damage instead of passing through")
	assert_gt(world.hurt_vignette, 0.5,
		"Real HP hit triggers distinct crimson screen-edge hurt vignette")
	assert_almost_eq(world.shield_vignette, 0.0, 0.01)

	# Shield-absorbed hit triggers silver-cyan shield vignette instead of crimson HP hurt
	world._invulnerable_left = 0.0
	world.hurt_vignette = 0.0
	world._radiant_shield = 40.0
	var hp_mid: float = world.session.health
	world._fire_enemy_shot(torso_pos + Vector2(6.0, 0.0), Vector2.LEFT, 12.0, 120.0, "shadow_bolt")
	world._tick_shots(0.02)
	assert_almost_eq(world.session.health, hp_mid, 0.01, "Shield fully absorbs hit")
	assert_gt(world.shield_vignette, 0.5, "Shield absorb triggers distinct silver-cyan vignette")
	assert_almost_eq(world.hurt_vignette, 0.0, 0.01)
	world.stop()


func test_orbit_continuous_per_frame_pierce_and_weapon_anchor_launch() -> void:
	var world: NightWorld = _world("ah_ying")
	# 1. Verify weapon anchor sits at Ah Ying's lantern (offset from feet) and mirrors on flip_h
	world.hero.visual.flip_h = false
	var anchor_r: Vector2 = world.hero.get_weapon_anchor_world()
	assert_gt(anchor_r.x, world.hero.position.x + 8.0, "Ah Ying lantern anchor is to her right")
	assert_lt(anchor_r.y, world.hero.position.y - 20.0, "Ah Ying lantern anchor is above her feet")
	world.hero.visual.flip_h = true
	var anchor_l: Vector2 = world.hero.get_weapon_anchor_world()
	assert_lt(anchor_l.x, world.hero.position.x - 8.0, "Weapon anchor mirrors cleanly on flip_h")

	# 2. Verify Boss cast anchors align accurately to Eye pupil & Witch staff tip
	var eye_b: ShadowEnemy = world.spawn_enemy(6, true)
	var eye_anchor: Vector2 = eye_b.get_cast_anchor_local()
	assert_lt(eye_anchor.y, -75.0, "Eye Boss cast anchor aligns upward to exact pupil center")
	var witch_b: ShadowEnemy = world.spawn_enemy(7, true)
	witch_b.sprite.flip_h = false
	var witch_tip_r: Vector2 = witch_b.get_cast_anchor_local()
	assert_gt(witch_tip_r.x, 40.0, "Witch Boss cast anchor aligns to right-hand crescent staff tip")
	witch_b.sprite.flip_h = true
	var witch_tip_l: Vector2 = witch_b.get_cast_anchor_local()
	assert_lt(witch_tip_l.x, -40.0, "Witch staff tip anchor mirrors cleanly on flip_h")
	world._remove_enemy(eye_b)
	world._remove_enemy(witch_b)

	# 3. Verify orbit (环火 / 日轮) hits immediately per frame with permanent pierce + ICD
	world.session.arts["orbit"] = 5
	world.session.awakened["orbit"] = true
	var rad: float = world.effective_radius()
	var area_m: float = world.session.skill_area_multiplier(false, false)
	var orbit_r: float = world._orbit_radius(rad) * area_m
	var comet_pos: Vector2 = world.hero.get_body_center_world() \
		+ Vector2.from_angle(world.session.elapsed * 3.2) * (orbit_r * 1.18)
	var target: ShadowEnemy = world.spawn_enemy(5, true)
	target.position = comet_pos
	target.hp = 500.0
	world._tick_orbit_blades(0.016, rad)
	assert_lt(target.hp, 500.0, "Orbit comet hits enemy immediately on visual contact")
	var hp_after_first: float = target.hp
	world._tick_orbit_blades(0.016, rad)
	assert_almost_eq(target.hp, hp_after_first, 0.01, "Per-target ICD prevents same-frame multi-hit spam")
	world._tick_orbit_blades(0.32, rad)
	assert_lt(target.hp, hp_after_first, "Permanent-pierce orbit comet re-hits after ICD expires")
	world.stop()


func test_enemy_full_body_hurtbox_and_shield_knight_block_feedback() -> void:
	var world: NightWorld = _world("ah_ying")
	# 1. Player projectile hitting the UPPER SHOULDER/HEAD of a tall elite registers immediately
	var elite: ShadowEnemy = world.spawn_enemy(5, true)
	elite.position = Vector2(180.0, 0.0)
	elite.hp = 400.0
	var head_pos: Vector2 = elite.position + Vector2(0.0, -78.0)
	world.fire(head_pos + Vector2(-8.0, 0.0), Vector2.RIGHT, 45.0, 480.0, "star")
	world._tick_shots(0.02)
	assert_lt(elite.hp, 400.0, "Projectile hitting upper body/head of tall elite registers damage")
	assert_gt(elite.flash_left, 0.0, "Hit triggers flash reaction on enemy")
	assert_gt(world._spark_pool._in_use.size(), 0, "Hit spawns impact spark")

	# 2. Shield Knight outside inner light blocks damage BUT gives unmistakable block feedback (spark + flash + 格挡 tag)
	var knight: ShadowEnemy = world.spawn_enemy(8, true)
	knight.position = Vector2(160.0, 0.0) # > radius * 0.5
	knight.hp = 500.0
	knight.shield_broken = false
	var sparks_before: int = world._spark_pool._in_use.size()
	var tags_before: int = world._damage_number_pool._in_use.size()
	var knight_shoulder: Vector2 = knight.position + Vector2(12.0, -72.0)
	world.fire(knight_shoulder + Vector2(-6.0, 0.0), Vector2.RIGHT, 45.0, 480.0, "star")
	world._tick_shots(0.02)
	assert_almost_eq(knight.hp, 500.0, 0.01, "Intact shield outside inner light still blocks HP loss")
	assert_gt(knight.flash_left, 0.0, "Blocked hit triggers visible metallic flash & brace recoil")
	assert_gt(world._spark_pool._in_use.size(), sparks_before, "Blocked hit spawns shield spark")
	assert_gt(world._damage_number_pool._in_use.size(), tags_before, "Blocked hit spawns floating 格挡 tag")
	world.stop()
