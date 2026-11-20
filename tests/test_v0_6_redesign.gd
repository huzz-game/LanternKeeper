extends "res://tests/test_case.gd"
## v0.6 核心重构全面验证：HUD 布局与富内容 Hover、《灯桩结界》破盾聚核、4 角色差异化天生被动、多样化怪物招式与无花海地面。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _world(hero: String = "ah_ying", seed_val: int = 1606) -> NightWorld:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var session: NightSession = NightSession.new()
	session.setup(CONTENT, hero, {}, seed_val)
	world.start(session)
	return world


func test_beacon_weapon_auto_closes_shatters_shield_detonates_cores_and_refunds_cd() -> void:
	var world: NightWorld = _world("hua_ling")
	world.session.arts["beacon"] = 1
	assert_eq(world.session.arts.get("beacon", 0), 1)
	world.session.arts["pulse"] = 1
	world.cooldowns["pulse"] = 2.0

	var shield_knight: ShadowEnemy = world.spawn_enemy(8, true)
	shield_knight.position = Vector2(180.0, 0.0)
	var initial_hp: float = shield_knight.hp
	world.deal_damage(shield_knight, 50.0, "firefly")
	assert_almost_eq(shield_knight.hp, initial_hp, 0.01, "Intact shield blocks outer projectile")

	world._spawn_glimmer(Vector2(170.0, 10.0), 10, true)
	assert_true(world.glimmers.back().is_core)

	# Plant 3 beacons around the knight; the 3rd automatically closes the polygon!
	world._plant_beacon(Vector2(80.0, -90.0), 40.0, false)
	world._plant_beacon(Vector2(280.0, -90.0), 40.0, false)
	assert_eq(world.beacons.size(), 2)
	assert_eq(world.session.loops, 0)
	world._plant_beacon(Vector2(180.0, 110.0), 40.0, true)
	assert_eq(world.beacons.size(), 0, "Beacons clear immediately upon closing loop")
	assert_eq(world.session.loops, 1)
	assert_true(shield_knight.shield_broken, "Beacon loop shatters knight shield")
	assert_lt(shield_knight.hp, initial_hp, "Beacon loop deals purification damage")
	assert_true(world.glimmers.back().magnetized, "Shadow core is magnetized and detonated")
	assert_lt(world.cooldowns["pulse"], 2.0, "Beacon loop refunds other active weapon cooldowns")
	assert_eq(world.leylines.size(), 1, "Awakened beacon leaves burning star leylines")
	world.stop()


func test_four_character_innate_passives_use_distinct_non_uniform_mechanics() -> void:
	# 1. Ah Ying: probability scales with level, no CD sweep, zaps on glimmer pickup
	var w_ying: NightWorld = _world("ah_ying")
	assert_almost_eq(w_ying.session.ah_ying_proc_chance(), 0.18)
	w_ying.session.level = 11
	assert_almost_eq(w_ying.session.ah_ying_proc_chance(), 0.33)
	var p_ying: Dictionary = w_ying.passive_hud_state()
	assert_almost_eq(float(p_ying.cd_left), 0.0)
	var target: ShadowEnemy = w_ying.spawn_enemy(0, true)
	target.position = Vector2(90.0, 0.0)
	target.hp = 500.0
	w_ying._spawn_glimmer(Vector2.ZERO, 5, false)
	w_ying._tick_glimmers(0.05, 200.0)
	assert_lt(target.hp, 500.0, "Ah Ying zaps nearby enemy when collecting glimmer")
	w_ying.stop()

	# 2. Hua Ling: movement-stacked charge ring triggers wave + double cast
	var w_hua: NightWorld = _world("hua_ling")
	assert_almost_eq(float(w_hua.passive_hud_state().charge_ratio), 0.0)
	w_hua.hero.position = Vector2(CONTENT.hua_ling_step_distance + 10.0, 0.0)
	w_hua._tick_hua_ling_steps()
	assert_true(w_hua._double_cast_ready)
	assert_almost_eq(float(w_hua.passive_hud_state().charge_ratio), 1.0)
	w_hua.stop()

	# 3. Xing Chuan: converts scope_bonus into crit damage instead of inflating radius
	var w_xing: NightWorld = _world("xing_chuan")
	var base_r: float = w_xing.session.radius()
	w_xing.session.wicks["scope"] = 2
	assert_almost_eq(w_xing.session.radius(), base_r, 0.01, "Xing Chuan keeps compact radius")
	assert_gt(w_xing.session.xing_chuan_crit_multiplier(), 2.0, "Scope converts to crit damage")
	w_xing.stop()

	# 4. Tong Hu: persistent shield, 10s rebuild CD ONLY after shield breaks
	var w_tong: NightWorld = _world("tong_hu")
	w_tong._invulnerable_left = 0.0
	assert_gt(w_tong._hero_shield, 0.0)
	assert_almost_eq(float(w_tong.passive_hud_state().cd_left), 0.0)
	var hp_before: float = w_tong.session.health
	w_tong._apply_hero_damage(30.0)
	assert_almost_eq(w_tong._hero_shield, 0.0)
	assert_almost_eq(w_tong._tong_hu_cd_left, CONTENT.tong_hu_shield_cooldown)
	assert_lt(w_tong.session.health, hp_before)
	w_tong.stop()


func test_non_boss_enemies_execute_distinct_telegraphed_attacks() -> void:
	var world: NightWorld = _world("ah_ying")

	# Moth: winds up linear arrow then dashes
	var moth: ShadowEnemy = world.spawn_enemy(2, true)
	moth.position = Vector2(140.0, 0.0)
	moth.behavior_left = 0.0
	world._tick_enemies(0.01, 200.0)
	assert_eq(moth.cast_kind, "moth_dash")
	world._tick_enemies(CONTENT.moth_windup_seconds + 0.02, 200.0)
	assert_gt(moth.dash_left, 0.0)

	# Bat: fires pooled enemy shadow_bolt projectile
	var bat: ShadowEnemy = world.spawn_enemy(1, true)
	bat.position = Vector2(220.0, 0.0)
	bat.behavior_left = 0.0
	var shots_before: int = world.shots.size()
	world._tick_enemies(0.01, 200.0)
	assert_gt(world.shots.size(), shots_before)
	assert_true(world.shots.back().enemy_shot)

	# Mist: winds up and spawns corrosive ground hazard pool
	var mist: ShadowEnemy = world.spawn_enemy(4, true)
	mist.position = Vector2(180.0, 80.0)
	mist.behavior_left = 0.0
	world._tick_enemies(0.01, 200.0)
	assert_eq(mist.cast_kind, "hazard")
	world._tick_enemies(CONTENT.hazard_windup_seconds + 0.02, 200.0)
	assert_eq(world.hazards.size(), 1)
	world.stop()


func test_hud_dawn_gauge_radial_cd_rich_tooltip_and_flower_free_ground() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(9090)
	assert_false(app.world.field.flowers_enabled, "Combat ground disables flower clutter")
	assert_false(app.ui.has_node("HUD/ReferenceLayout/BloomBadge"), "Old flower percentage badge is removed")
	app.session.dawn = 0.68
	app.session.arts["firefly"] = 1
	app.session.wicks["pull"] = 1
	app.world.cooldowns["firefly"] = 0.5
	app.world.cooldown_durations["firefly"] = 0.8
	app._hud_left = 0.0
	app._process(0.1)
	assert_eq(app.ui.dawn_percent.text, "68%")
	assert_false(app.ui._slots[0]._cd_text.visible)
	assert_almost_eq(app.ui._slots[0].cooldown_ratio, 0.0)
	assert_true(app.ui._tag_pins[0].visible)

	# Hovering Dawn gauge opens RichTooltipPanel with structured meter & milestone
	app.ui._on_hud_hover(true, "dawn")
	assert_true(app.ui.rich_tooltip.visible)
	assert_eq(app.ui.rich_tooltip.get_node("Margin/Content/Header/Title").text, "黎明进度")
	assert_true(app.ui.rich_tooltip.get_node("Margin/Content/MeterRow").visible)

	# RichTooltipPanel also wraps arbitrary custom Control widgets cleanly
	var custom_box: HBoxContainer = HBoxContainer.new()
	var custom_badge: Label = Label.new()
	custom_badge.text = "自定义组件"
	custom_box.add_child(custom_badge)
	app.ui.rich_tooltip.present_custom(Rect2(100, 100, 64, 64), "扩展容器", null, custom_box)
	assert_true(app.ui.rich_tooltip.visible)
	assert_true(app.ui.rich_tooltip.get_node("Margin/Content/CustomSlot").visible)
	app.ui.rich_tooltip.dismiss()
	assert_false(app.ui.rich_tooltip.visible)
	app.world.stop()
