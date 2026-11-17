extends "res://tests/test_case.gd"

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _model() -> NightSession:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 7157)
	return model


func _choice(entries: Array[Dictionary], id: String, kind: String) -> Dictionary:
	var choice: Dictionary = CONTENT.find_entry(entries, id).duplicate(true)
	choice.kind = kind
	return choice


func test_preview_preserves_session_rng_and_reports_actual_rank_change() -> void:
	var model: NightSession = _model()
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
	preview = NightUpgradePreview.build(model, _choice(CONTENT.arts, "star", "art"))
	assert_true(preview.acquired)
	assert_almost_eq(preview.primary.before, 0.0)
	assert_almost_eq(preview.primary.after, 17.0)


func test_every_existing_rank_retains_previous_power_and_cooldown() -> void:
	var model: NightSession = _model()
	model.wicks = {"ribbon": 3, "glass": 2, "bell": 4}
	model.lens = "focus"
	for art: Dictionary in CONTENT.arts:
		for rank: int in range(1, 6):
			var original: float = float(art.damage) * (1.0 + (rank - 1) * 0.35) \
				* model.brightness() * 1.3
			assert_almost_eq(model.weapon_power(art, rank, false), original)
			assert_almost_eq(model.weapon_power(art, rank, true), original * 1.8)
		assert_almost_eq(model.weapon_cooldown(art, false), float(art.cooldown) * 0.76)
		assert_almost_eq(model.weapon_cooldown(art, true), CONTENT.river_interval \
			if str(art.id) == "firefly" else float(art.cooldown) * 0.76)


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
	world._tick_weapons(0.01, 200.0)
	assert_gt(world.shots.size(), 0)
	assert_almost_eq(world.shots[0].damage, preview.primary.after)
	assert_almost_eq(world.cooldowns.firefly, preview.secondary.after)
	var old_shots: int = world.shots.size()
	world.ultimate_left = 1.0
	world.cooldowns.clear()
	world._tick_weapons(0.01, 200.0)
	assert_gt(world.shots.size(), old_shots)
	assert_almost_eq(world.shots[old_shots].damage,
		float(preview.primary.after) * CONTENT.sun_brightness_multiplier)


func test_wicks_lens_and_capped_restore_use_model_values_without_mutation() -> void:
	var model: NightSession = _model()
	var expected: Dictionary[String, float] = {"long_wick": 216.0, "glass": 110.0,
		"oil": 115.0, "bottle": 110.0, "bell": 94.0, "chart": 5.4,
		"shears": 112.0, "wind": 190.8, "ribbon": 110.0, "hearth": 120.0}
	for wick: Dictionary in CONTENT.wicks:
		var choice: Dictionary = wick.duplicate()
		choice.kind = "wick"
		var preview: Dictionary = NightUpgradePreview.build(model, choice)
		assert_almost_eq(preview.primary.after, expected[str(wick.id)], 0.001)
	assert_true(model.wicks.is_empty())
	model.lens = "focus"
	var lens: Dictionary = NightUpgradePreview.build(model, {"kind": "lens", "id": "wide"})
	assert_almost_eq(lens.primary.before, 160.0)
	assert_almost_eq(lens.primary.after, 260.0)
	assert_almost_eq(lens.secondary.before, 140.0)
	assert_almost_eq(lens.secondary.after, 85.0)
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
		model.lens = "focus"
		var radius: Dictionary = NightUpgradePreview.build(model,
			_choice(CONTENT.wicks, "long_wick", "wick"))
		assert_almost_eq(radius.primary.before, model.radius())
		model.apply_choice(_choice(CONTENT.wicks, "long_wick", "wick"))
		assert_almost_eq(radius.primary.after, model.radius())
		model.wicks = {"chart": 3, "bottle": 1, "bell": 2, "glass": 2}
		model.arts = {"firefly": 5, "prism": 4, "star": 2, "orbit": 3}
		var trail: Dictionary = NightUpgradePreview.build(model,
			_choice(CONTENT.wicks, "chart", "wick"))
		assert_almost_eq(trail.primary.before, 5.9 + (1.5 if hero == "tong_hu" else 0.0))
		model.apply_choice(_choice(CONTENT.wicks, "chart", "wick"))
		assert_almost_eq(trail.primary.after, model.trail_duration())
		var choices: Array[Dictionary] = model.choices()
		var state: int = model.rng.state
		for choice: Dictionary in choices:
			var preview: Dictionary = NightUpgradePreview.build(model, choice)
			assert_false(preview.primary.is_empty())
			assert_false(bool(preview.acquired))
		assert_eq(model.rng.state, state)
		assert_eq(model.arts.size(), 4)
		assert_eq(model.wicks.size(), 4)
