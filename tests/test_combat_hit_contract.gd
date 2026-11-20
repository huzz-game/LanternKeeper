extends "res://tests/test_case.gd"
## 通用战斗击打效果与碰撞合同测试（数据驱动、全图鉴遍历）：
## 防止未来新增怪物/角色/武器时再次出现“视觉打中无反应”“静默格挡”“只判脚底不判躯干”等回归。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _make_world(hero_id: String = "ah_ying", seed_val: int = 9101) -> NightWorld:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var session: NightSession = NightSession.new()
	session.setup(CONTENT, hero_id, {}, seed_val)
	world.start(session)
	world._invulnerable_left = 0.0
	return world


func test_all_enemies_full_body_hurtbox_and_hit_feedback_contract() -> void:
	# 数据驱动遍历 CONTENT.enemies 中全部怪物（含未来新增怪物）
	var world: NightWorld = _make_world("ah_ying", 9102)
	assert_gt(CONTENT.enemies.size(), 0, "Enemy roster must not be empty")
	for e_idx: int in range(CONTENT.enemies.size()):
		var enemy: ShadowEnemy = world.spawn_enemy(e_idx, true)
		assert_not_null(enemy, "Spawn enemy index %d" % e_idx)
		var eid: String = str(enemy.data.id)
		enemy.position = Vector2(220.0, 0.0)
		enemy.hp = 9999.0
		enemy.maximum_hp = 9999.0
		enemy._display_hp = 9999.0
		enemy.shield_broken = false

		# 1. 全身受击胶囊几何合同：脚部、躯干中心、肩/头部三段均在受击范围内
		var center: Vector2 = enemy.get_hurtbox_center_world()
		assert_lt(center.y, enemy.position.y,
			"Enemy %s hurtbox center must sit above feet position" % eid)
		assert_true(enemy.get_hurtbox_radius() >= 16.0,
			"Enemy %s hurtbox radius must cover visible body width" % eid)
		var lower_pt: Vector2 = enemy.position + Vector2(0.0, -8.0)
		var upper_pt: Vector2 = enemy.position + Vector2(0.0, -enemy._visual_height * 0.80)
		assert_true(enemy.is_hit_by_circle(lower_pt, 12.0),
			"Enemy %s lower body must be hittable" % eid)
		assert_true(enemy.is_hit_by_circle(center, 12.0),
			"Enemy %s mid torso must be hittable" % eid)
		assert_true(enemy.is_hit_by_circle(upper_pt, 12.0),
			"Enemy %s upper shoulder/head must be hittable" % eid)

		# 2. 真实弹道命中上半身：绝不允许出现“视觉命中但零反应”
		world._frame_hit_vfx = 0
		var sparks_before: int = world._spark_pool._in_use.size()
		var tags_before: int = world._damage_number_pool._in_use.size()
		var hp_before: float = enemy.hp
		var shot: GlimmerShot = world.fire(
			upper_pt + Vector2(-8.0, 0.0), Vector2.RIGHT, 45.0, 480.0, "firefly")
		assert_not_null(shot)
		world._tick_shots(0.025)
		assert_gt(enemy.flash_left, 0.0,
			"Enemy %s upper-body hit must always trigger visible flash" % eid)
		assert_gt(world._spark_pool._in_use.size(), sparks_before,
			"Enemy %s upper-body hit must spawn impact spark" % eid)
		assert_gt(world._damage_number_pool._in_use.size(), tags_before,
			"Enemy %s upper-body hit must spawn damage number or block tag" % eid)
		if eid != "shield":
			assert_lt(enemy.hp, hp_before,
				"Unshielded enemy %s upper-body hit must reduce HP" % eid)
		world._remove_enemy(enemy)
	world.stop()


func test_no_silent_shield_block_contract() -> void:
	var world: NightWorld = _make_world("ah_ying", 9103)
	var knight: ShadowEnemy = world.spawn_enemy(8, true) # 罩灯骑士
	var outer_dist: float = world.effective_radius() * 0.72
	knight.position = Vector2(outer_dist, 0.0)
	knight.hp = 600.0
	knight.maximum_hp = 600.0
	knight.shield_broken = false

	# 1. 内光圈外未破盾格挡：不扣血，但必须完整触发银闪 + 火花 + 「格挡」飘字，禁止静默吞伤害
	world._frame_hit_vfx = 0
	var sparks_0: int = world._spark_pool._in_use.size()
	var tags_0: int = world._damage_number_pool._in_use.size()
	world.deal_damage(knight, 50.0, "star")
	assert_almost_eq(knight.hp, 600.0, 0.01, "Intact shield outside inner light blocks HP damage")
	assert_gt(knight.flash_left, 0.0, "Shield block must trigger metallic flash feedback")
	assert_gt(world._spark_pool._in_use.size(), sparks_0, "Shield block must spawn shield spark")
	assert_gt(world._damage_number_pool._in_use.size(), tags_0, "Shield block must spawn 格挡 tag")

	# 2. 进入内光圈（<= 0.5 * radius）：护盾无法阻挡，立刻正常扣血并显现血条
	knight.position = Vector2(world.effective_radius() * 0.35, 0.0)
	world.deal_damage(knight, 50.0, "star")
	assert_lt(knight.hp, 600.0, "Inside inner light hits pierce shield knight")
	assert_gt(knight._hp_bar_left, 0.0, "Damaged shield knight reveals HP bar")
	world.stop()


func test_three_tier_projectile_pierce_and_orbit_continuous_hit_contract() -> void:
	var world: NightWorld = _make_world("ah_ying", 9104)

	# Tier 1: 非穿透弹道 (pierce_left == 0) 命中首个目标立即销毁
	var m1: ShadowEnemy = world.spawn_enemy(4, true)
	m1.position = Vector2(180.0, 0.0)
	m1.hp = 500.0
	var p0: GlimmerShot = world.fire(
		m1.get_hurtbox_center_world() + Vector2(-8.0, 0.0), Vector2.RIGHT, 30.0, 480.0, "firefly")
	p0.pierce_left = 0
	world._tick_shots(0.025)
	assert_lt(m1.hp, 500.0, "Non-piercing projectile damages first target")
	assert_eq(world.shots.size(), 0, "Non-piercing projectile despawns immediately on hit")

	# Tier 2: 有限穿透弹道 (pierce_left == 1) 穿透第 1 个后保留，命中第 2 个后立即销毁
	var m2: ShadowEnemy = world.spawn_enemy(4, true)
	m2.position = Vector2(260.0, 0.0)
	m2.hp = 500.0
	var p1: GlimmerShot = world.fire(
		m1.get_hurtbox_center_world() + Vector2(-8.0, 0.0), Vector2.RIGHT, 30.0, 600.0, "sig_xing")
	p1.pierce_left = 1
	world._tick_shots(0.025)
	assert_eq(world.shots.size(), 1, "Finite-pierce projectile survives first hit")
	assert_eq(p1.pierce_left, 0, "Finite-pierce decrements pierce_left on hit")
	p1.position = m2.get_hurtbox_center_world() + Vector2(-6.0, 0.0)
	world._tick_shots(0.025)
	assert_lt(m2.hp, 500.0, "Finite-pierce projectile damages second target")
	assert_eq(world.shots.size(), 0, "Finite-pierce projectile despawns once pierce exhausted")

	# Tier 3A: 永久穿透回旋星 (star) 穿透目标不消失
	var hp_m1: float = m1.hp
	var s_shot: GlimmerShot = world.fire(
		m1.get_hurtbox_center_world() + Vector2(-8.0, 0.0), Vector2.RIGHT, 35.0, 500.0, "star")
	world._tick_shots(0.025)
	assert_lt(m1.hp, hp_m1, "Boomerang star damages target")
	assert_eq(world.shots.size(), 1, "Permanent-pierce boomerang star stays active after hit")
	world._remove_enemy(m1)
	world._remove_enemy(m2)
	world.shots.clear()

	# Tier 3B: 环火 / 觉醒日轮 (orbit) 每帧连续真实碰撞 + 单目标独立受击冷却
	world.session.arts["orbit"] = 3
	var rad: float = world.effective_radius()
	var area_m: float = world.session.skill_area_multiplier(false, false)
	var orbit_r: float = world._orbit_radius(rad) * area_m
	var orb_pos: Vector2 = world.hero.get_body_center_world() \
		+ Vector2.from_angle(world.session.elapsed * 2.5) * orbit_r
	var orb_target: ShadowEnemy = world.spawn_enemy(5, true)
	orb_target.position = orb_pos + Vector2(0.0, 42.0) # 令火球精确擦过怪物上半身而非脚底
	orb_target.hp = 500.0
	world._tick_orbit_blades(0.016, rad)
	assert_lt(orb_target.hp, 500.0, "Orbit fireball hits enemy upper body immediately on contact")
	var hp_after_orb: float = orb_target.hp
	world._tick_orbit_blades(0.016, rad)
	assert_almost_eq(orb_target.hp, hp_after_orb, 0.01, "Orbit respects per-target ICD")
	world._tick_orbit_blades(0.36, rad)
	assert_lt(orb_target.hp, hp_after_orb, "Orbit re-hits after ICD expires (permanent pierce)")
	world.stop()


func test_all_damage_sources_produce_complete_hit_feedback_contract() -> void:
	var world: NightWorld = _make_world("ah_ying", 9105)
	var sources: Array[String] = [
		"firefly", "star", "orbit", "prism", "pulse", "dandelion", "beacon",
		"sig_ying", "sig_hua", "sig_xing", "sig_tong",
	]
	for src: String in sources:
		var enemy: ShadowEnemy = world.spawn_enemy(4, true) # 大雾团
		enemy.position = Vector2(140.0, 0.0)
		enemy.hp = 1000.0
		enemy.maximum_hp = 1000.0
		world._frame_hit_vfx = 0
		var sparks_0: int = world._spark_pool._in_use.size()
		var nums_0: int = world._damage_number_pool._in_use.size()
		world.deal_damage(enemy, 32.0, src)
		assert_lt(enemy.hp, 1000.0, "Source %s deals damage" % src)
		assert_gt(enemy.flash_left, 0.0, "Source %s triggers enemy flash" % src)
		assert_gt(absf(enemy._hit_tilt), 0.0, "Source %s triggers knockback tilt recoil" % src)
		assert_gt(enemy._hp_bar_left, 0.0, "Source %s reveals enemy HP bar" % src)
		assert_gt(world._spark_pool._in_use.size(), sparks_0, "Source %s spawns hit spark" % src)
		assert_gt(world._damage_number_pool._in_use.size(), nums_0, "Source %s spawns damage number" % src)
		world._remove_enemy(enemy)
	world.stop()


func test_all_heroes_dual_collider_weapon_anchor_and_hurt_feedback_contract() -> void:
	for ch: Dictionary in CONTENT.characters:
		var cid: String = str(ch["id"])
		var world: NightWorld = _make_world(cid, 9106)
		# 1. 武器锚点与躯干受击中心严格分离于脚底且支持镜像
		world.hero.visual.flip_h = false
		var w_r: Vector2 = world.hero.get_weapon_anchor_world()
		world.hero.visual.flip_h = true
		var w_l: Vector2 = world.hero.get_weapon_anchor_world()
		assert_gt(w_r.x, world.hero.position.x + 4.0, "Hero %s weapon anchor right of center" % cid)
		assert_lt(w_l.x, world.hero.position.x - 4.0, "Hero %s weapon anchor mirrors left" % cid)
		var torso: Vector2 = world.hero.get_hurtbox_center_world()
		assert_lt(torso.y, world.hero.position.y - 25.0, "Hero %s hurtbox sits above feet" % cid)

		# 2. 敌方弹道击中躯干必须立刻触发扣血与全屏红晕反馈
		world._radiant_shield = 0.0
		world._guard_shield = 0.0
		world._barrier_shield = 0.0
		world._hero_shield = 0.0
		world._invulnerable_left = 0.0
		var hp_0: float = world.session.health
		world._fire_enemy_shot(torso + Vector2(6.0, 0.0), Vector2.LEFT, 15.0, 140.0, "shadow_bolt")
		world._tick_shots(0.025)
		assert_lt(world.session.health, hp_0, "Hero %s torso hit reduces HP" % cid)
		assert_gt(world.hurt_vignette, 0.5, "Hero %s real HP hit triggers crimson hurt vignette" % cid)
		assert_gt(world.hero._hurt_tint_left, 0.0, "Hero %s displays distinct warm red hurt tint" % cid)

		# 3. 护盾全额吸收时必须触发冷银蓝盾晕而非红晕或静默无反馈
		world._invulnerable_left = 0.0
		world.hurt_vignette = 0.0
		world._radiant_shield = 50.0
		var hp_1: float = world.session.health
		world._fire_enemy_shot(torso + Vector2(6.0, 0.0), Vector2.LEFT, 12.0, 140.0, "abyss_orb")
		world._tick_shots(0.025)
		assert_almost_eq(world.session.health, hp_1, 0.01, "Hero %s shield absorbs damage" % cid)
		assert_gt(world.shield_vignette, 0.5, "Hero %s shield absorb triggers silver-cyan vignette" % cid)
		assert_gt(world.hero._shield_hit_left, 0.0, "Hero %s shield absorb triggers shield flash" % cid)
		world.stop()


func test_all_enemies_pixellab_animation_and_cast_anchor_contract() -> void:
	for entry: Dictionary in CONTENT.enemies:
		var eid: String = str(entry["id"])
		var lib: SpriteFrames = ShadowEnemy.ANIMATIONS.get(eid) as SpriteFrames
		assert_not_null(lib, "Enemy %s must have SpriteFrames library" % eid)
		assert_true(lib.has_animation(&"move"), "Enemy %s must have move animation" % eid)
		assert_true(lib.has_animation(&"death"), "Enemy %s must have PixelLab death animation" % eid)
		assert_true(lib.get_frame_count(&"death") >= 8, "Enemy %s death has >= 8 frames" % eid)
		if eid in ["mist", "elite", "shield", "scissors", "eye", "witch"]:
			assert_true(lib.has_animation(&"cast"), "Elite/Boss %s must have PixelLab cast animation" % eid)
			assert_true(lib.get_frame_count(&"cast") >= 8, "Elite/Boss %s cast has >= 8 frames" % eid)
		if bool(entry.get("is_boss", false)):
			assert_true(lib.get_frame_count(&"death") >= 16,
				"Boss %s must have multi-stage >= 16-frame death animation" % eid)
