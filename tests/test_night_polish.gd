extends "res://tests/test_case.gd"
## Rules most likely to regress when visual timelines and pooled effects overlap.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _model(id: String = "ah_ying") -> NightSession:
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, id, {}, 7301)
	return model


func _world(model: NightSession) -> NightWorld:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	world.start(model)
	return world


func test_loop_damage_is_immediate_while_bloom_wave_is_delayed() -> void:
	var model: NightSession = _model()
	var world: NightWorld = _world(model)
	var enemy: ShadowEnemy = world.spawn_enemy(0)
	enemy.position = Vector2.ZERO
	world._on_loop_closed(PackedVector2Array([
		Vector2(-128, -128), Vector2(128, -128), Vector2(128, 128), Vector2(-128, 128)]))
	assert_eq(model.loops, 1)
	assert_eq(model.kills, 1)
	assert_true(world.field.is_flower(Vector2.ZERO))
	var index: int = 32 * 64 + 32
	assert_almost_eq(world.field.visual_growth[index], 0.0)
	assert_gt(world.field.bloom_due[index], world.field.bloom_due[28 * 64 + 32])
	for i: int in range(12):
		world.field.tick(0.1)
	assert_almost_eq(world.field.visual_growth[index], 1.0)
	assert_gt(world._impact_left, 0.0)
	for i: int in range(5):
		world._physics_process(0.02)
	assert_almost_eq(world._impact_left, 0.0)
	world.stop()
	assert_almost_eq(Engine.time_scale, 1.0)


func test_meteor_night_schedules_twenty_four_impacts_over_eight_seconds() -> void:
	var model: NightSession = _model("xing_chuan")
	var world: NightWorld = _world(model)
	model.charge = CONTENT.ultimate_charge
	world.use_ultimate()
	assert_eq(world._meteors_left, 24)
	world._tick_character_effects(0.1)
	assert_eq(world._meteors_left, 23)
	for i: int in range(39):
		world._tick_character_effects(0.1)
	assert_true(world._meteors_left >= 11 and world._meteors_left <= 12)
	for i: int in range(40):
		world._tick_character_effects(0.1)
	assert_eq(world._meteors_left, 0)
	assert_almost_eq(model.charge, 0.0)


func test_character_costs_dash_and_flare_expiry() -> void:
	var model: NightSession = _model("tong_hu")
	var world: NightWorld = _world(model)
	model.fuel = model.max_fuel()
	var fuel: float = model.fuel
	world.use_active()
	assert_almost_eq(model.fuel, fuel - model.energy_bar_cost(), 0.01)
	assert_almost_eq(world.active_left, 6.0)
	assert_almost_eq(world.hero.position.x, 0.0)
	world._tick_character_effects(0.15)
	assert_almost_eq(world.hero.position.x, 120.0)
	world._tick_character_effects(0.3)
	assert_almost_eq(world.hero.position.x, 240.0, 0.001)
	model = _model()
	world.start(model)
	world.use_active()
	assert_gt(world.effective_radius(), model.radius())
	world._flare_boost_left = 0.0
	assert_almost_eq(world.effective_radius(), model.radius())


func test_morning_bell_requires_five_hits_and_star_has_four_directions() -> void:
	var model: NightSession = _model()
	var world: NightWorld = _world(model)
	model.arts = {"pulse": 5}
	model.awakened = {"pulse": true}
	model.fuel = 30.0
	for i: int in range(4):
		var enemy: ShadowEnemy = world.spawn_enemy(0)
		enemy.position = Vector2(i * 10, 0)
	world._tick_weapons(0.01, 200.0)
	# 4 杀仅获得击杀蓄能（4 * 1.2 = 4.8），未触发晨钟 5 命中额外回能
	assert_almost_eq(model.fuel, 34.8, 0.01)
	world.cooldowns.clear()
	for i: int in range(5):
		var enemy: ShadowEnemy = world.spawn_enemy(0)
		enemy.position = Vector2(i * 10, 0)
	world._tick_weapons(0.01, 200.0)
	# 5 杀获得击杀蓄能（5 * 1.2 = 6.0）+ 晨钟 5 命中回能（5.0）= +11.0
	assert_almost_eq(model.fuel, 45.8, 0.01)
	model.arts = {"star": 5}
	model.awakened = {"star": true}
	world.shots.clear()
	world._sig_cd_left = 9.0
	world._tick_weapons(0.01, 200.0)
	assert_eq(world.shots.size(), 8)
	assert_almost_eq(world.shots[0].direction.dot(world.shots[2].direction), 0.0)
	assert_almost_eq(world.shots[0].direction.dot(world.shots[4].direction), -1.0)


func test_global_flower_expansion_and_triangle_coverage() -> void:
	var field: BloomField = add_scene("res://game/bloom/bloom_field.tscn") as BloomField
	field.illuminate(Vector2(-700, -700), 30.0, 4.0)
	field.illuminate(Vector2(700, 700), 30.0, 4.0)
	var before: int = field.flower_count
	field.expand_flowers(2)
	assert_gt(field.flower_count, before * 2)
	assert_true(field.is_flower(Vector2(-650, -700)))
	assert_true(field.is_flower(Vector2(650, 700)))
	var triangle: PackedVector2Array = PackedVector2Array([
		Vector2.ZERO, Vector2(128, 0), Vector2(0, 128)])
	assert_almost_eq(field.polygon_flower_fraction(triangle), 0.0)
	field.fill_polygon(triangle)
	assert_almost_eq(field.polygon_flower_fraction(triangle), 1.0)


func test_shield_inner_light_scissors_and_pool_status_reset() -> void:
	var model: NightSession = _model()
	var world: NightWorld = _world(model)
	var shield: ShadowEnemy = world.spawn_enemy(8)
	shield.position = Vector2(180, 0)
	var hp: float = shield.hp
	world.deal_damage(shield, 100.0)
	assert_almost_eq(shield.hp, hp)
	shield.position = Vector2(20, 0)
	world.deal_damage(shield, 20.0)
	assert_lt(shield.hp, hp)
	shield.root_left = 2.0
	shield.slow_factor = 0.5
	world._remove_enemy(shield)
	var reused: ShadowEnemy = world.spawn_enemy(0)
	assert_almost_eq(reused.root_left, 0.0)
	assert_almost_eq(reused.slow_factor, 1.0)
	for i: int in range(20):
		world.trail.track(Vector2(i * 10, 0), 0.03)
	assert_true(world.trail.cut_near(Vector2(100, 0), 15.0))
	assert_true(world.trail.positions[0].x > 100.0)
	assert_eq(world.trail.positions.size(), world.trail.times.size())


func test_stop_and_restart_clear_all_character_timelines() -> void:
	var world: NightWorld = _world(_model("xing_chuan"))
	world.session.charge = CONTENT.ultimate_charge
	world.use_ultimate()
	world.use_active()
	world.start(_model("tong_hu"))
	assert_eq(world._meteors_left, 0)
	assert_almost_eq(world._beam_left, 0.0)
	assert_almost_eq(world._impact_left, 0.0)
	assert_eq(world.shots.size(), 0)
	assert_eq(world.summons.size(), 0)
