extends "res://tests/test_case.gd"
## 验证 18 项属性体系（3 基础随等级成长 + 15 特质不随等级成长）、B2 幸运机制、战报统计、首领斩杀演出与新版暂停/结算面板。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _session(hero: String = "ah_ying", seed_val: int = 9091) -> NightSession:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, hero, {}, seed_val)
	return model


func test_three_base_stats_grow_with_level_and_fifteen_traits_do_not() -> void:
	var model: NightSession = _session()
	var hp_lv1: float = model.max_health()
	var atk_lv1: float = model.attack_power()
	var def_lv1: float = model.defense_value()
	var crit_lv1: float = model.crit_chance()
	var dodge_lv1: float = model.dodge_chance()
	var speed_lv1: float = model.speed()
	var luck_lv1: float = model.luck_value()
	assert_almost_eq(hp_lv1, 100.0, 0.01)
	assert_almost_eq(def_lv1, 5.0, 0.01)
	assert_almost_eq(crit_lv1, 0.05, 0.001)
	assert_almost_eq(dodge_lv1, 0.0, 0.001)
	assert_almost_eq(luck_lv1, 0.0, 0.001)

	# 升级 4 次至 Lv.5：3 项基础属性成长且同步回复新增生命上限；特质属性不变
	model.health = 60.0
	for i: int in range(4):
		var need: int = NightSession.xp_required(model.level)
		model.add_xp(need)
	assert_eq(model.level, 5)
	assert_almost_eq(model.max_health(), hp_lv1 + 60.0, 0.01)
	assert_almost_eq(model.health, 60.0 + 60.0, 0.01)
	assert_gt(model.attack_power(), atk_lv1)
	assert_almost_eq(model.defense_value(), def_lv1 + 6.0, 0.01)
	assert_almost_eq(model.crit_chance(), crit_lv1, 0.001)
	assert_almost_eq(model.dodge_chance(), dodge_lv1, 0.001)
	assert_almost_eq(model.speed(), speed_lv1, 0.01)
	assert_almost_eq(model.luck_value(), luck_lv1, 0.001)

	# 18 项属性汇总齐全
	var summary: Array[Dictionary] = model.attribute_summary()
	assert_eq(summary.size(), 18)


func test_trait_cards_stack_without_occupying_six_wick_slots_and_luck_b2_works() -> void:
	var model: NightSession = _session()
	model.wicks = {"split": 1, "burn": 1, "pull": 1, "scope": 1, "haste": 1, "guard": 1}
	# 特质卡不占 6 格机制灯芯
	model.apply_choice({"id": "agile", "kind": "trait"})
	model.apply_choice({"id": "crit", "kind": "trait"})
	model.apply_choice({"id": "fortune", "kind": "trait"})
	assert_eq(model.wicks.size(), 6)
	assert_eq(model.traits.size(), 3)
	assert_almost_eq(model.dodge_chance(), 0.07, 0.001)
	assert_almost_eq(model.crit_chance(), 0.13, 0.001)
	assert_almost_eq(model.crit_damage(), 1.68, 0.001)
	assert_almost_eq(model.luck_value(), 15.0, 0.01)
	assert_almost_eq(model.speed_bonus(), 0.08, 0.001)

	# 闪避上限 60%，暴击上限 85%
	model.traits["agile"] = 20
	model.traits["crit"] = 20
	assert_almost_eq(model.dodge_chance(), 0.60, 0.001)
	assert_almost_eq(model.crit_chance(), 0.85, 0.001)


func test_combat_analytics_and_boss_death_cinematic_transition() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	var model: NightSession = _session()
	world.start(model)
	world.set_physics_process(false)
	watch_signals(world)

	model.dawn = 0.8
	world._tick_spawning(0.0)
	assert_not_null(world.boss)
	world.boss.position = world.hero.position + Vector2(30.0, 0.0)
	world.deal_damage(world.boss, world.boss.maximum_hp * 2.0, "sig_ying")
	assert_true(model.boss_defeated)
	assert_gt(model.total_damage, 0.0)
	var bd: Array[Dictionary] = model.damage_breakdown()
	assert_eq(bd.size(), 1)
	assert_eq(str(bd[0].id), "sig_ying")
	assert_almost_eq(float(bd[0].ratio), 1.0, 0.001)
	# 斩杀演出期间尚未立刻弹出结算，推进演出计时后进入黎明破晓并触发 dawn_reached
	assert_signal_not_emitted(world, "dawn_reached")
	assert_gt(world._boss_death_left, 0.0)
	for step: int in range(30):
		world._tick_boss_death_cinematic(0.1)
	assert_almost_eq(world._boss_death_left, 0.0, 0.01)
	assert_almost_eq(model.dawn, 1.0, 0.001)
	assert_signal_emitted(world, "dawn_reached")
	world.stop()


func test_pause_panel_displays_eighteen_attributes_and_scrollable_passives() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(9191)
	app.session.traits["agile"] = 2
	app.session.traits["fortune"] = 1
	app.session.wicks["split"] = 2
	app._pause()
	assert_eq(app.page, "pause")
	var pause_view: Control = app.ui.pause_view
	assert_true(pause_view.visible)
	assert_true((pause_view.get_node("%StatsPane") as ScrollContainer).visible)
	assert_eq((pause_view.get_node("%StatList") as GridContainer).get_child_count(), 18)
	# 暂停态也可一键切换至「本夜战报」页签查看实时输出占比
	(pause_view.get_node("%TabReport") as Button).pressed.emit()
	assert_true((pause_view.get_node("%ReportPane") as VBoxContainer).visible)
	assert_false((pause_view.get_node("%StatsPane") as ScrollContainer).visible)
	# 1 已获机制灯芯 + 2 已获特质 = 3 个真实槽位（不预占位）
	assert_eq((pause_view.get_node("%PassiveGrid") as GridContainer).get_child_count(), 3)
	assert_not_null(app.ui.pause_action_control("resume"))
	assert_not_null(app.ui.pause_action_control("settings"))
	assert_not_null(app.ui.pause_action_control("abandon"))
	app._resume()
	app.world.stop()


func test_three_bar_lantern_energy_and_upgrade_keeps_hud_visible() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(4242)
	var s: NightSession = app.session
	# 1. 开局自带 1 格蓄能，可释放 1 次 Space，且不随时间自然衰减
	assert_eq(s.energy_bars(), 1)
	assert_true(s.can_use_active())
	assert_false(s.is_ultimate_ready())
	var before_tick_fuel: float = s.fuel
	app.world._step_simulation(1.0)
	assert_almost_eq(s.fuel, before_tick_fuel, 0.01, "灯火蓄能不应随时间自然掉油")
	# 2. Space 消耗恰好 1 格，归零后无法继续释放
	app.world.use_active()
	assert_eq(s.energy_bars(), 0)
	assert_false(s.can_use_active())
	# 3. 蓄满 3 格后可释放 Q 大招并清空 3 格
	s.add_energy(s.max_fuel())
	assert_eq(s.energy_bars(), 3)
	assert_true(s.is_ultimate_ready())
	app.world.use_ultimate()
	assert_eq(s.energy_bars(), 0)
	assert_almost_eq(s.fuel, 0.0, 0.01)
	# 4. 升级选卡界面保留底层真实战斗 HUD 不隐藏、不位移
	s.pending_levels = 1
	app._on_choices_requested()
	assert_eq(app.page, "upgrade")
	assert_true(app.ui.get_node("HUD").visible, "升级选卡时真实战斗 HUD 应保持显示")
	assert_false(app.ui.get_node("Upgrade").has_node("BuildDock"), "升级界面不应复制第二套构筑栏")
	app.world.stop()


func test_glimmer_shot_uses_handcrafted_sprites_and_shared_batched_materials() -> void:
	var shot_a: GlimmerShot = add_scene("res://entities/projectiles/glimmer_shot/glimmer_shot.tscn") as GlimmerShot
	var shot_b: GlimmerShot = add_scene("res://entities/projectiles/glimmer_shot/glimmer_shot.tscn") as GlimmerShot
	assert_false(shot_a.has_node("EmberParticles"), "高频弹体禁止自带独立 CPUParticles2D")
	assert_false(shot_a.has_node("OrbShader"), "弹头应使用手绘精灵贴图而非裸几何圆球")
	shot_a.setup(Vector2.ZERO, Vector2.RIGHT, 20.0, 260.0, "abyss_orb")
	shot_b.setup(Vector2(20, 0), Vector2.LEFT, 20.0, 260.0, "abyss_orb")
	assert_true(shot_a.enemy_shot)
	assert_false(shot_a.destructible)
	assert_true(shot_a.art.visible and shot_a.art.texture != null)
	assert_false(shot_a.core_trail.visible, "敌方黑核弹体不应叠加亮白加法内芯尾迹")
	assert_eq(shot_a.outer_trail.material, shot_b.outer_trail.material,
		"同弹种必须共享同一 ShaderMaterial 以实现 2D 合批")
	shot_a.setup(Vector2.ZERO, Vector2.RIGHT, 12.0, 260.0, "shadow_bolt")
	assert_true(shot_a.enemy_shot and shot_a.destructible)
	assert_true(shot_a.art.visible and shot_a.art.texture != null)
	assert_false(shot_a.core_trail.visible)
	shot_a.setup(Vector2.ZERO, Vector2.RIGHT, 18.0, 420.0, "sig_xing")
	shot_b.setup(Vector2(10, 0), Vector2.RIGHT, 18.0, 240.0, "dandelion")
	assert_false(shot_a.enemy_shot)
	assert_true(shot_a.art.visible and shot_a.art.texture != null)
	assert_true(shot_a.core_trail.visible)
	assert_eq(shot_a.outer_trail.material, shot_b.outer_trail.material,
		"友方月白系弹体共享同一暖月白材质实现合批")
