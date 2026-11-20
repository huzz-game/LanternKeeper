extends "res://tests/test_case.gd"
## v0.7 全面验证：经验加成被动卡、无尽狂潮【新】vs【A→B】显示、有限牌库满级归零、时间轴小首领契机掉落、生存被动与通用 UI 防溢出组件。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _session(hero: String = "ah_ying", seed_val: int = 2070) -> NightSession:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, hero, {}, seed_val)
	return model


func test_xp_gain_card_and_new_vs_upgrade_a_to_b_formatting() -> void:
	var model: NightSession = _session()
	var bottle_entry: Dictionary = CONTENT.find_entry(CONTENT.wicks, "bottle")
	assert_false(bottle_entry.is_empty(), "XP gain bonus card (bottle / 启明萤瓶) exists")
	assert_eq(int(bottle_entry.max_rank), 5)

	# 1. Brand new XP card: shows NEW badge and clean initial stat without 0→
	var new_choice: Dictionary = bottle_entry.duplicate(true)
	new_choice["kind"] = "wick"
	new_choice["is_new"] = true
	var preview_new: Dictionary = NightUpgradePreview.build(model, new_choice)
	assert_true(bool(preview_new.acquired))
	var view: Control = add_scene("res://ui/level_up/reference_upgrade/reference_upgrade.tscn") as Control
	var new_cards: Array[Dictionary] = [{
		"art_id": "bottle",
		"name": str(bottle_entry.name),
		"level": 1,
		"kind": "wick",
		"is_new": true,
		"tags": bottle_entry.tags,
		"effect": preview_new,
	}]
	view.fill(new_cards, 1)
	assert_true(view.get_node("Cards/First/NewBadge").visible, "New card displays NEW seal")
	assert_eq(view.get_node("Cards/First/NewBadge/Label").text, "新灯芯")
	assert_false(view.get_node("Cards/First/Details/RankStep").visible)
	assert_eq(view.get_node("Cards/First/Details/Effect/Margin/Row/Value").text,
		"经验获取 118%\n拾取范围 112%")

	# 2. Upgrading owned XP card (Lv.1 -> Lv.2): hides NEW badge, shows Lv.1 → Lv.2 and A→B
	model.apply_choice(new_choice)
	assert_almost_eq(model.experience_multiplier(), 1.18, 0.001)
	var upg_choice: Dictionary = bottle_entry.duplicate(true)
	upg_choice["kind"] = "wick"
	upg_choice["is_new"] = false
	var preview_upg: Dictionary = NightUpgradePreview.build(model, upg_choice)
	assert_false(bool(preview_upg.acquired))
	var upg_cards: Array[Dictionary] = [{
		"art_id": "bottle",
		"name": str(bottle_entry.name),
		"level": 2,
		"kind": "wick",
		"is_new": false,
		"tags": bottle_entry.tags,
		"effect": preview_upg,
	}]
	view.fill(upg_cards, 1)
	assert_false(view.get_node("Cards/First/NewBadge").visible)
	assert_true(view.get_node("Cards/First/Details/RankStep").visible)
	assert_eq(view.get_node("Cards/First/Details/RankStep").text, "Lv.1 → Lv.2")
	assert_eq(view.get_node("Cards/First/Details/Effect/Margin/Row/Value").text,
		"经验获取 118→136%\n拾取范围 112→124%")

	# Verify actual XP acceleration in add_xp
	var baseline: NightSession = _session()
	baseline.add_xp(100)
	var boosted: NightSession = _session()
	boosted.wicks["bottle"] = 5
	assert_almost_eq(boosted.experience_multiplier(), 1.90, 0.001)
	boosted.add_xp(100)
	assert_gt(boosted.level * 1000 + boosted.xp, baseline.level * 1000 + baseline.xp)


func test_finite_deck_zero_probability_at_max_and_no_useless_full_hp_restore() -> void:
	var model: NightSession = _session()
	# Fill signature + all 4 weapon slots to Lv.5 -> 0% weapon card probability
	model.signature_rank = 5
	model.arts = {"firefly": 5, "beacon": 5, "orbit": 5, "prism": 5}
	model.wicks = {"bottle": 2, "armor": 2, "lifesteal": 1, "barrier": 1, "regen": 1, "haste": 3}
	for roll_idx: int in range(30):
		for c: Dictionary in model.choices():
			assert_ne(str(c.kind), "art", "Maxed 4xLv.5 weapons have strictly 0% probability")
			assert_ne(str(c.kind), "signature", "Maxed Lv.5 signature has strictly 0% probability")
			assert_ne(str(c.kind), "awaken", "Normal level-up never offers awakenings")
			if str(c.kind) == "wick":
				assert_true(model.wicks.has(str(c.id)), "Full 6 passive slots block unowned passives")

	# Max all 6 mechanism wicks AND all trait cards to Lv.5 while at full HP & Fuel
	model.wicks = {"split": 5, "burn": 5, "pull": 5, "scope": 5, "haste": 5, "guard": 5}
	model.traits = {"bottle": 5, "lifesteal": 5, "armor": 5, "barrier": 5, "regen": 5,
		"agile": 5, "crit": 5, "fortune": 5}
	model.health = model.max_health()
	model.fuel = model.max_fuel()
	var pinnacle: Array[Dictionary] = model.choices()
	assert_eq(pinnacle.size(), 3)
	for p_card: Dictionary in pinnacle:
		assert_ne(str(p_card.kind), "art")
		assert_ne(str(p_card.kind), "wick")
		assert_ne(str(p_card.kind), "trait")
		assert_ne(str(p_card.kind), "restore", "Full HP/Fuel never offers 100→100 restore card")
		assert_eq(str(p_card.kind), "boon")
		var prev: Dictionary = NightUpgradePreview.build(model, p_card)
		assert_gt(float(prev.primary.after), float(prev.primary.before))


func test_timeline_elites_drop_catalysts_and_catalyst_fallback_rules() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var model: NightSession = _session()
	world.start(model)

	# Simulate advancing through all 4 spaced pre-boss timeline milestones (0.22 .. 0.74)
	var spawned_elites: int = 0
	for step_dawn: float in NightWorld.ELITE_DAWN_STEPS:
		model.dawn = step_dawn + 0.005
		var before_cnt: int = world.enemies.size()
		world._tick_spawning(0.01)
		spawned_elites += world.enemies.size() - before_cnt
	assert_eq(spawned_elites, NightWorld.ELITE_DAWN_STEPS.size(),
		"Timeline spawns 4 well-spaced stage elites before Final Boss")

	# Killing an elite drops a pooled CatalystChest on the ground
	var elite_enemy: ShadowEnemy = null
	for e: ShadowEnemy in world.enemies:
		if str(e.data.id) in ["elite", "shield", "scissors"]:
			elite_enemy = e
			break
	assert_not_null(elite_enemy)
	elite_enemy.position = Vector2(40.0, 0.0)
	world.deal_damage(elite_enemy, 99999.0, "beacon_loop")
	assert_eq(world.catalysts.size(), 1, "Defeating stage elite drops a CatalystChest")

	# Collecting the CatalystChest grants pending_catalysts without inflating XP levels
	world.catalysts[0].position = world.hero.position
	world._tick_catalysts(0.05)
	assert_eq(world.catalysts.size(), 0)
	assert_eq(model.pending_catalysts, 1)

	# Since player starts with Lv.1 signature + 0/4 active slots, catalyst offers signature + random new skills
	var cat_early: Array[Dictionary] = model.catalyst_choices()
	assert_eq(cat_early.size(), 3)
	var saw_owned_sig: bool = false
	var saw_new_art: bool = false
	for cc: Dictionary in cat_early:
		assert_true(str(cc.kind) in ["art", "signature"])
		if str(cc.kind) == "signature":
			saw_owned_sig = true
			assert_false(bool(cc.is_new))
		elif bool(cc.is_new):
			saw_new_art = true
	assert_true(saw_owned_sig and saw_new_art)

	# Once a weapon reaches Lv.5 + matching passive, catalyst prioritizes Awakening!
	model.arts["firefly"] = 5
	model.wicks["burn"] = 1
	var cat_awaken: Array[Dictionary] = model.catalyst_choices()
	assert_eq(str(cat_awaken[0].kind), "awaken")
	assert_eq(str(cat_awaken[0].id), "firefly")
	world.stop()


func test_survival_passives_and_universal_ui_components_prevent_overflow() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var model: NightSession = _session()
	model.wicks = {"armor": 3, "barrier": 2, "regen": 3, "lifesteal": 2}
	model.health = 70.0
	world.start(model)
	world._invulnerable_left = 0.0
	world._tick_innate_passives_pre_move(1.0)
	assert_gt(model.health, 72.0, "Regen passive restores HP continuously")
	assert_almost_eq(world._barrier_shield, model.barrier_max_shield(), 0.01)

	# Armor reduces damage + barrier absorbs before HP
	var hp_before: float = model.health
	world._apply_hero_damage(20.0)
	assert_almost_eq(model.health, hp_before, 0.01, "Barrier shield absorbs reduced hit")
	assert_lt(world._barrier_shield, model.barrier_max_shield())

	# Lifesteal heals on enemy kill
	model.health = 60.0
	world._leech_cd_left = 0.0
	var fodder: ShadowEnemy = world.spawn_enemy(0, true)
	world.deal_damage(fodder, 9999.0, "firefly")
	assert_almost_eq(model.health, 60.0 + model.lifesteal_heal(), 0.01)
	world.stop()

	# FramedPanel / RichTooltipPanel expands horizontally on Lv.47 long summary without overflow
	var tip: RichTooltipPanel = add_scene("res://ui/common/rich_tooltip/rich_tooltip.tscn") as RichTooltipPanel
	tip.present_card(Rect2(325, 566, 84, 84), {
		"icon": NightIcons.hero_passive_texture("ah_ying"),
		"title": "拾光余烬",
		"row1": {"key": "等级成长", "value": "Lv.47 自动强化"},
		"row2": {"key": "当前效果", "value": "爆核概率 55%  ·  火花伤害 151"},
	})
	var margin_min: Vector2 = (tip.get_node("Margin") as Control).get_combined_minimum_size()
	assert_true(tip.size.x >= margin_min.x, "FramedPanel width always encompasses inner MarginContainer")
	assert_true(tip.size.y >= margin_min.y, "FramedPanel height always encompasses inner MarginContainer")


func test_multi_scene_bgm_and_distinct_weapon_ui_sfx_routing() -> void:
	var original: Dictionary = NightProfile.payload().duplicate(true)
	NightProfile.wins = 1
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	assert_eq(AudioManager.current_bgm(), &"menu")

	# Village scenes switch to village BGM
	app._on_command_requested("prepare", "")
	assert_eq(AudioManager.current_bgm(), &"village")
	assert_eq(AudioManager.last_sfx(), &"ui_click")

	# Meadow combat switches to meadow BGM
	app.selected_map = "meadow"
	app._on_command_requested("start", "")
	assert_eq(AudioManager.current_bgm(), &"meadow")
	assert_eq(AudioManager.last_sfx(), &"card_select")

	# Boss spawn switches to boss BGM
	app.world.set_physics_process(false)
	app.session.dawn = 0.8
	app.world._tick_spawning(0.0)
	assert_eq(AudioManager.current_bgm(), &"boss")
	app._on_command_requested("abandon", "")
	assert_eq(AudioManager.current_bgm(), &"menu")

	# Crystal cave switches to crystal BGM
	app.selected_map = "crystal"
	app.start_run(5150)
	assert_eq(AudioManager.current_bgm(), &"crystal")

	# Distinct weapon SFX & card hover SFX
	app.world.set_physics_process(false)
	AudioManager._sfx_last_usec.clear()
	app.world._plant_beacon(Vector2(60, 0), 30.0, false)
	assert_eq(AudioManager.last_sfx(), &"wpn_beacon_stake")
	app.world._plant_beacon(Vector2(-60, 40), 30.0, false)
	app.world._plant_beacon(Vector2(0, -60), 30.0, false)
	assert_eq(AudioManager.last_sfx(), &"wpn_beacon_loop")

	var card_view: Control = app.ui.get_node("Upgrade/Cards/First") as Control
	AudioManager._sfx_last_usec.clear()
	app.session.add_xp(30)
	app._on_choices_requested()
	assert_eq(AudioManager.last_sfx(), &"level_up")
	var second_card: Button = app.ui.get_node("Upgrade/Cards/Second") as Button
	AudioManager._sfx_last_usec.clear()
	second_card.grab_focus()
	assert_eq(AudioManager.last_sfx(), &"ui_hover")
	assert_not_null(card_view)

	app.world.stop()
	get_tree().paused = false
	NightProfile.apply_payload(original)
	NightProfile.save_profile()
