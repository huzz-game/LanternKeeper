extends "res://tests/test_case.gd"

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _model(hero: String = "ah_ying") -> NightSession:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, hero, {}, 7157)
	return model


func _choice(entries: Array[Dictionary], id: String, kind: String) -> Dictionary:
	var choice: Dictionary = CONTENT.find_entry(entries, id).duplicate(true)
	choice.kind = kind
	return choice


func test_preview_preserves_session_rng_and_reports_actual_rank_change() -> void:
	var model: NightSession = _model()
	model.arts["firefly"] = 1
	model.pending_levels = 2
	var rng_state: int = model.rng.state
	var choice: Dictionary = _choice(CONTENT.arts, "firefly", "art")
	var preview: Dictionary = NightUpgradePreview.build(model, choice)
	assert_almost_eq(preview.primary.before, 13.0)
	assert_almost_eq(preview.primary.after, 17.55)
	assert_false(preview.acquired)
	assert_eq(model.arts, {"firefly": 1})
	assert_eq(model.pending_levels, 2)
	assert_eq(model.rng.state, rng_state)
	model.arts.firefly = 4
	preview = NightUpgradePreview.build(model, choice)
	assert_almost_eq(preview.primary.before, 26.65)
	assert_almost_eq(preview.primary.after, 31.2)
	assert_lt(float(preview.primary.after) / float(preview.primary.before), 1.35)
	preview = NightUpgradePreview.build(model, _choice(CONTENT.arts, "beacon", "art"))
	assert_true(preview.acquired)
	assert_almost_eq(preview.primary.before, 0.0)
	assert_almost_eq(preview.primary.after, 32.0)
	assert_almost_eq(preview.secondary.after, 3.0)


func test_every_existing_rank_retains_power_and_haste_scaling() -> void:
	var model: NightSession = _model()
	model.wicks = {"split": 2, "haste": 1}
	model.lens = "focus"
	for art: Dictionary in CONTENT.arts:
		for rank: int in range(1, 6):
			var expected: float = float(art.damage) * (1.0 + (rank - 1) * 0.35) \
				* model.brightness() * model.power_multiplier()
			assert_almost_eq(model.weapon_power(art, rank, false), expected)
			assert_almost_eq(model.weapon_power(art, rank, true), expected * 1.8)
		assert_almost_eq(model.weapon_cooldown(art, false),
			float(art.cooldown) * model.cooldown_multiplier())


func test_awaken_preview_matches_real_shot_and_keeps_temporary_bonus_separate() -> void:
	var model: NightSession = _model()
	model.arts.firefly = 5
	var choice: Dictionary = _choice(CONTENT.arts, "firefly", "awaken")
	var preview: Dictionary = NightUpgradePreview.build(model, choice)
	assert_almost_eq(preview.primary.before, 31.2)
	assert_almost_eq(preview.primary.after, 56.16)
	assert_almost_eq(preview.secondary.after, CONTENT.river_interval)
	assert_false(model.awakened.has("firefly"))
	model.apply_choice(choice)
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	world.start(model)
	var enemy: ShadowEnemy = world.spawn_enemy(0)
	enemy.position = Vector2(80, 0)
	world._sig_cd_left = 5.0
	world._tick_weapons(0.01, 200.0)
	assert_gt(world.shots.size(), 0)
	assert_almost_eq(world.shots.back().damage, preview.primary.after)
	assert_almost_eq(world.cooldowns.firefly, preview.secondary.after)
	var old_shots: int = world.shots.size()
	world.ultimate_left = 1.0
	world.cooldowns.clear()
	world._tick_weapons(0.01, 200.0)
	assert_gt(world.shots.size(), old_shots)
	assert_almost_eq(world.shots.back().damage,
		float(preview.primary.after) * CONTENT.sun_brightness_multiplier)


func test_synergy_wicks_and_capped_restore_use_model_values_without_mutation() -> void:
	var model: NightSession = _model()
	var expected: Dictionary[String, float] = {
		"split": 1.0,
		"burn": 20.0,
		"pull": 125.0,
		"scope": 118.0,
		"haste": 12.0,
		"guard": 12.0,
		"bottle": 118.0,
		"lifesteal": 1.5,
		"armor": 21.0 / 121.0 * 100.0,
		"barrier": 18.0,
		"regen": 120.0,
		"agile": 194.4,
		"crit": 13.0,
		"fortune": 15.0,
	}
	for wick: Dictionary in CONTENT.wicks:
		var choice: Dictionary = wick.duplicate(true)
		choice.kind = "trait" if str(wick.get("category", "wick")) == "trait" else "wick"
		var preview: Dictionary = NightUpgradePreview.build(model, choice)
		assert_true(bool(preview.acquired), str(wick.id))
		assert_almost_eq(preview.primary.after, expected[str(wick.id)], 0.01)
	assert_true(model.wicks.is_empty())
	assert_true(model.traits.is_empty())
	var xing: NightSession = _model("xing_chuan")
	var xing_scope: Dictionary = NightUpgradePreview.build(xing, _choice(CONTENT.wicks, "scope", "wick"))
	assert_eq(str(xing_scope.primary.label), "转化暴伤")
	assert_almost_eq(xing_scope.primary.before, 160.0)
	assert_almost_eq(xing_scope.primary.after, 187.0)
	model.health = 93.0
	model.fuel = 89.0
	var heal: Dictionary = NightUpgradePreview.build(model, {"kind": "restore", "id": "heal"})
	assert_almost_eq(heal.primary.after, 100.0)
	assert_almost_eq(heal.secondary.after, 100.0)
	assert_almost_eq(model.health, 93.0)
	assert_almost_eq(model.fuel, 89.0)


func test_preview_copies_low_fuel_hero_depth_buildings_and_full_slot_choices() -> void:
	for hero: String in ["ah_ying", "hua_ling", "xing_chuan", "tong_hu"]:
		var model: NightSession = NightSession.new()
		model.setup(CONTENT, hero, {"lamp": 3, "glass": 2, "workshop": 2}, 7175)
		model.depth = 8
		model.fuel = 20.0
		model.wicks = {"split": 1, "burn": 1, "pull": 2, "haste": 1, "bottle": 2, "armor": 1}
		model.arts = {"beacon": 4, "firefly": 4, "star": 2, "orbit": 3}
		var pull_preview: Dictionary = NightUpgradePreview.build(model,
			_choice(CONTENT.wicks, "pull", "wick"))
		assert_almost_eq(pull_preview.primary.before, (1.0 + model.pull_bonus()) * 100.0)
		model.apply_choice(_choice(CONTENT.wicks, "pull", "wick"))
		assert_almost_eq(pull_preview.primary.after, (1.0 + model.pull_bonus()) * 100.0)
		var choices: Array[Dictionary] = model.choices()
		var state: int = model.rng.state
		for choice: Dictionary in choices:
			var preview: Dictionary = NightUpgradePreview.build(model, choice)
			assert_false(preview.primary.is_empty())
			assert_false(bool(preview.acquired))
		assert_eq(model.rng.state, state)
		assert_eq(model.arts.size(), 4)
		assert_eq(model.wicks.size(), 6)
