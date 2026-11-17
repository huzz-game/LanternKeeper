extends "res://tests/test_case.gd"
## Unexecuted candidate: fixture assertions, never evidence from the earned chain.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")

var _profile_before: Dictionary = {}
var _guidance_before: bool = true


func before_each() -> void:
	_profile_before = NightProfile.payload().duplicate(true)
	_guidance_before = Settings.first_night_guidance


func after_each() -> void:
	get_tree().paused = false
	NightProfile.apply_payload(_profile_before)
	Settings.first_night_guidance = _guidance_before


func _world(scene_path: String = "res://game/night/night_world.tscn") -> NightWorld:
	var world: NightWorld = add_scene(scene_path) as NightWorld
	world.set_physics_process(false)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 8821)
	model.depth = 8
	model.map_id = "crystal"
	world.start(model)
	return world


func _boss(world: NightWorld, index: int) -> ShadowEnemy:
	var enemy: ShadowEnemy = world.spawn_enemy(index, true)
	assert_not_null(enemy)
	enemy.hp = enemy.maximum_hp * 0.2
	enemy.behavior_left = 0.0
	return enemy


func _assert_cast_reset(enemy: ShadowEnemy) -> void:
	assert_almost_eq(enemy.boss_windup_left, 0.0)
	assert_eq(enemy.boss_phase, 1)
	assert_eq(enemy.boss_target, Vector2.ZERO)
	assert_eq(enemy.boss_secondary_target, Vector2.ZERO)
	assert_false(enemy.boss_has_secondary)


func _activate_both_effects(world: NightWorld) -> void:
	world.hero.position = Vector2(96, 144)
	world.lamps[0].position = Vector2(-160, 240)
	world.lamps[0].lit = true
	var witch: ShadowEnemy = _boss(world, 7)
	world._tick_boss_cast(witch, 0.0)
	world._tick_boss_cast(witch, 1.0)
	var eye: ShadowEnemy = _boss(world, 6)
	world._tick_boss_cast(eye, 0.0)
	world._tick_boss_cast(eye, 1.0)
	assert_gt(world._fog_left, 0.0)
	assert_gt(world.eclipse_left, 0.0)
	assert_true(world._fog_has_lamp)
	assert_ne(world._fog_center, Vector2.ZERO)
	assert_ne(world._fog_lamp_center, Vector2.ZERO)


func test_nonzero_witch_eye_witch_pool_reuse_clears_all_cast_fields() -> void:
	var world: NightWorld = _world()
	world.hero.position = Vector2(128, 192)
	world.lamps[0].position = Vector2(-160, 320)
	world.lamps[0].lit = true
	var previous: ShadowEnemy = null
	for index: int in [7, 6, 7]:
		var enemy: ShadowEnemy = _boss(world, index)
		if previous != null:
			assert_eq(enemy, previous, "The same pool object must change boss identity")
		_assert_cast_reset(enemy)
		world._tick_boss_cast(enemy, 0.0)
		assert_eq(enemy.boss_target, world.hero.position)
		assert_eq(enemy.boss_phase, 3)
		if index == 7:
			assert_true(enemy.boss_has_secondary)
			assert_eq(enemy.boss_secondary_target, world.lamps[0].position)
		else:
			assert_false(enemy.boss_has_secondary)
			assert_eq(enemy.boss_secondary_target, Vector2.ZERO)
		world._remove_enemy(enemy)
		_assert_cast_reset(enemy)
		previous = enemy


func test_active_effects_pause_stop_and_restart_clear_state() -> void:
	var world: NightWorld = _world()
	_activate_both_effects(world)
	var fog_before: float = world._fog_left
	var eclipse_before: float = world.eclipse_left
	var flowers_before: int = world.field.flower_count
	get_tree().paused = true
	world._physics_process(1.5)
	get_tree().paused = false
	assert_almost_eq(world._fog_left, fog_before)
	assert_almost_eq(world.eclipse_left, eclipse_before)
	assert_eq(world.field.flower_count, flowers_before)
	world.stop()
	assert_almost_eq(world._fog_left, 0.0)
	assert_almost_eq(world._fog_tick, 0.0)
	assert_almost_eq(world.eclipse_left, 0.0)
	assert_false(world._fog_has_lamp)
	assert_eq(world.enemies.size(), 0)
	var next: NightSession = NightSession.new()
	next.setup(CONTENT, "ah_ying", {}, 8822)
	world.start(next)
	assert_eq(world._fog_center, Vector2.ZERO)
	assert_eq(world._fog_lamp_center, Vector2.ZERO)
	assert_almost_eq(world._fog_left, 0.0)
	assert_almost_eq(world.eclipse_left, 0.0)
	assert_false(world._fog_has_lamp)


func test_active_effects_real_pause_menu_and_new_run_lifecycle() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	Settings.first_night_guidance = false
	app.start_run(8823)
	var world: NightWorld = app.world as NightWorld
	world.set_physics_process(false)
	world.session.depth = 8
	_activate_both_effects(world)
	var fog_before: float = world._fog_left
	var eclipse_before: float = world.eclipse_left
	app._on_command_requested("pause", "")
	world._physics_process(1.5)
	assert_true(get_tree().paused)
	assert_almost_eq(world._fog_left, fog_before)
	assert_almost_eq(world.eclipse_left, eclipse_before)
	app._on_command_requested("resume", "")
	assert_false(get_tree().paused)
	assert_true(world.running)
	assert_almost_eq(world._fog_left, fog_before)
	app._on_command_requested("menu", "")
	assert_eq(app.page, "menu")
	assert_false(world.running)
	assert_almost_eq(world._fog_left, 0.0)
	assert_almost_eq(world.eclipse_left, 0.0)
	assert_false(world._fog_has_lamp)
	app.start_run(8824)
	assert_eq(app.page, "hud")
	assert_eq(world._fog_center, Vector2.ZERO)
	assert_eq(world._fog_lamp_center, Vector2.ZERO)
	assert_almost_eq(world._fog_left, 0.0)
	assert_almost_eq(world.eclipse_left, 0.0)
	assert_eq(NightProfile.payload(), _profile_before, "No settlement or permanent injection")


func test_full_pool_skips_ring_without_eviction_or_late_retry() -> void:
	var world: NightWorld = _world()
	var eye: ShadowEnemy = _boss(world, 6)
	for index: int in range(CONTENT.max_enemies - 1):
		assert_not_null(world.spawn_enemy(0))
	var identities: Array[int] = []
	for enemy: ShadowEnemy in world.enemies:
		identities.append(enemy.get_instance_id())
	world._tick_boss_cast(eye, 0.0)
	world._tick_boss_cast(eye, 1.0)
	assert_eq(world.enemies.size(), CONTENT.max_enemies)
	for enemy: ShadowEnemy in world.enemies:
		assert_true(identities.has(enemy.get_instance_id()))
	world._remove_enemy(world.enemies.back())
	world._tick_boss_cast(eye, 0.1)
	assert_eq(world.enemies.size(), CONTENT.max_enemies - 1)


func test_boundary_ring_stays_in_arena_and_reports_warning_displacement() -> void:
	var world: NightWorld = _world()
	world.hero.position = Vector2(900, 0)
	var eye: ShadowEnemy = _boss(world, 6)
	world._tick_boss_cast(eye, 0.0)
	world._tick_boss_cast(eye, 1.0)
	var spawned: Array[Dictionary] = []
	for enemy: ShadowEnemy in world.enemies:
		if enemy == eye:
			continue
		assert_true(absf(enemy.position.x) <= 990.0 and absf(enemy.position.y) <= 990.0)
		spawned.append({"id": str(enemy.data.id), "position": enemy.position})
	assert_eq(spawned.size(), 6)
	print("BOSS_CANDIDATE_BOUNDARY " + JSON.stringify({"center": eye.boss_target,
		"radius": CONTENT.boss_ring_radius, "actual": spawned,
		"scope": "Characterization; clamped positions do not prove warning alignment"}))


func test_real_obstacle_ring_placement_avoids_blocked_warning_point() -> void:
	var world: NightWorld = _world(
		"res://tools/tests/boss_coverage_candidate/obstacle_world.tscn")
	await get_tree().physics_frame
	var eye: ShadowEnemy = _boss(world, 6)
	assert_false(eye.mover.is_clear_at(world.to_global(Vector2(310, 0))))
	world._tick_boss_cast(eye, 0.0)
	world._tick_boss_cast(eye, 1.0)
	for enemy: ShadowEnemy in world.enemies:
		if enemy == eye:
			continue
		assert_true(enemy.mover.is_clear_at(world.to_global(enemy.position)))
		assert_ne(enemy.position, Vector2(310, 0))
	assert_eq(world.enemies.size(), 7)


func test_characterizes_second_placement_failure_retaining_first_spawn() -> void:
	var world: NightWorld = _world(
		"res://tools/tests/boss_coverage_candidate/placement_probe_world.tscn")
	var eye: ShadowEnemy = _boss(world, 6)
	world.set("reject_ring_placement", true)
	world._tick_boss_cast(eye, 0.0)
	world._tick_boss_cast(eye, 1.0)
	var rejected: Dictionary = world.get("rejected_targets")
	var retained: Dictionary = world.get("retained_positions")
	assert_eq(rejected.size(), 6)
	assert_eq(world.enemies.size(), 7)
	for enemy: ShadowEnemy in world.enemies:
		if enemy == eye:
			continue
		var identity: int = enemy.get_instance_id()
		assert_true(rejected.has(identity))
		assert_eq(enemy.position, retained[identity])
		assert_ne(enemy.position, rejected[identity])
	print("BOSS_CANDIDATE_PLACEMENT_FAILURE " + JSON.stringify({
		"retained": retained, "warned": rejected,
		"scope": "Injected failure characterization, not acceptable-warning-position proof"}))


func test_spawned_worm_selects_flower_moves_and_erodes_it() -> void:
	var world: NightWorld = _world()
	var eye: ShadowEnemy = _boss(world, 6)
	world._tick_boss_cast(eye, 0.0)
	world._tick_boss_cast(eye, 1.0)
	var worm: ShadowEnemy = null
	for enemy: ShadowEnemy in world.enemies:
		if str(enemy.data.id) == "worm":
			worm = enemy
			break
	if not assert_not_null(worm):
		return
	for enemy: ShadowEnemy in world.enemies.duplicate():
		if enemy != worm:
			world._remove_enemy(enemy)
	world.field.reset()
	var flower: Vector2 = world.field.center(world.field.world_cell(Vector2(128, 128)))
	world.field.illuminate(flower, 20.0, 4.0)
	assert_true(world.field.is_flower(flower))
	worm.position = flower - Vector2(96, 0)
	worm.behavior_left = 0.0
	world.hero.position = Vector2(-700, -700)
	world._tick_enemies(0.0, 200.0)
	assert_eq(worm.destination, flower)
	var distance_before: float = worm.position.distance_to(flower)
	for tick: int in range(600):
		world._tick_enemies(1.0 / 60.0, 200.0)
		if not world.field.is_flower(flower):
			break
	assert_lt(worm.position.distance_to(flower), distance_before)
	assert_false(world.field.is_flower(flower))
