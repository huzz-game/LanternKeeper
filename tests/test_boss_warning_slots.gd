extends "res://tests/boss_test_helper.gd"
## New requirements for the separate repair overlay. Original baseline stays immutable.

const CAPTURE: String = "res://tests/fixtures/boss_warning_capture.tscn"


func _assert_spawned_slots(world: NightWorld, eye: ShadowEnemy,
		points: PackedVector2Array, kinds: PackedInt32Array) -> void:
	assert_eq(world.enemies.size(), points.size() + 1)
	var index: int = 0
	for enemy: ShadowEnemy in world.enemies:
		if enemy == eye:
			continue
		assert_eq(enemy.position, points[index])
		assert_eq(str(enemy.data.id), str(CONTENT.enemies[kinds[index]].id))
		assert_true(enemy.mover.is_clear_at(world.to_global(enemy.position)))
		index += 1


func test_one_second_locked_slots_types_and_single_resolution() -> void:
	var world: NightWorld = _world()
	var eye: ShadowEnemy = _boss(world)
	world._tick_boss_cast(eye, 0.0)
	var points: PackedVector2Array = eye.boss_ring_positions.duplicate()
	var kinds: PackedInt32Array = eye.boss_ring_kinds.duplicate()
	assert_eq(points.size(), CONTENT.boss_ring_count)
	assert_eq(kinds, PackedInt32Array([3, 3, 3, 0, 0, 0]))
	world.hero.position = Vector2(-700, -700)
	world._tick_boss_cast(eye, 0.99)
	assert_eq(world.enemies.size(), 1)
	assert_eq(eye.boss_ring_positions, points)
	world._tick_boss_cast(eye, 0.011)
	_assert_spawned_slots(world, eye, points, kinds)
	assert_eq(eye.boss_ring_positions.size(), 0)
	assert_eq(eye.boss_ring_kinds.size(), 0)
	world._tick_boss_cast(eye, 0.1)
	assert_eq(world.enemies.size(), 7)


func test_phase_one_empty_and_phase_two_round_slots() -> void:
	var world: NightWorld = _world()
	var eye: ShadowEnemy = _boss(world)
	eye.hp = eye.maximum_hp
	world._begin_boss_cast(eye)
	assert_eq(eye.boss_ring_positions.size(), 0)
	eye.hp = eye.maximum_hp * 0.4
	world._begin_boss_cast(eye)
	assert_eq(eye.boss_ring_positions.size(), CONTENT.boss_ring_count)
	assert_eq(eye.boss_ring_kinds, PackedInt32Array([0, 0, 0, 0, 0, 0]))


func test_boundary_actual_warning_arguments_equal_spawn_positions() -> void:
	var world: NightWorld = _world(CAPTURE)
	await get_tree().physics_frame
	world.hero.position = Vector2(900, 0)
	var eye: ShadowEnemy = _boss(world)
	world._tick_boss_cast(eye, 0.0)
	var points: PackedVector2Array = eye.boss_ring_positions.duplicate()
	var kinds: PackedInt32Array = eye.boss_ring_kinds.duplicate()
	assert_eq(points.size(), 6)
	world._draw_boss_warning(eye)
	var warnings: PackedVector2Array = world.get("warning_centers")
	assert_eq(warnings.slice(1), points, "First warning is the eye itself; rest are ring slots")
	for point: Vector2 in points:
		assert_true(absf(point.x) <= 990.0 and absf(point.y) <= 990.0)
	world._tick_boss_cast(eye, 1.0)
	_assert_spawned_slots(world, eye, points, kinds)


func test_obstacle_planned_once_warning_and_spawn_use_same_points() -> void:
	var world: NightWorld = _world(CAPTURE)
	await get_tree().physics_frame
	var eye: ShadowEnemy = _boss(world)
	assert_false(eye.mover.is_clear_at(world.to_global(Vector2(310, 0))))
	world._tick_boss_cast(eye, 0.0)
	var points: PackedVector2Array = eye.boss_ring_positions.duplicate()
	var kinds: PackedInt32Array = eye.boss_ring_kinds.duplicate()
	assert_eq(points.size(), 6)
	assert_ne(points[0], Vector2(310, 0))
	world._draw_boss_warning(eye)
	var warnings: PackedVector2Array = world.get("warning_centers")
	assert_eq(warnings.slice(1), points)
	world._tick_boss_cast(eye, 1.0)
	_assert_spawned_slots(world, eye, points, kinds)


func test_late_obstacle_cancels_slot_without_relocation_or_pool_leak() -> void:
	var world: NightWorld = _world(CAPTURE)
	await get_tree().physics_frame
	var eye: ShadowEnemy = _boss(world)
	world._tick_boss_cast(eye, 0.0)
	var points: PackedVector2Array = eye.boss_ring_positions.duplicate()
	assert_eq(points.size(), 6)
	var blocker: StaticBody2D = world.get_node("RingBlocker") as StaticBody2D
	blocker.position = points[1]
	blocker.force_update_transform()
	await get_tree().physics_frame
	assert_false(eye.mover.is_clear_at(world.to_global(points[1])))
	world._tick_boss_cast(eye, 1.0)
	assert_lt(world.enemies.size(), 7)
	for enemy: ShadowEnemy in world.enemies:
		if enemy != eye:
			assert_true(points.has(enemy.position), "No random fallback or relocation")
			assert_ne(enemy.position, points[1])
	assert_eq(world._enemy_pool.in_use_count(), world.enemies.size())
	var count_after: int = world.enemies.size()
	blocker.position = Vector2(310, 0)
	world._tick_boss_cast(eye, 0.1)
	assert_eq(world.enemies.size(), count_after, "Cancelled slots never retry")


func test_full_pool_cancels_all_slots_without_eviction_or_late_fill() -> void:
	var world: NightWorld = _world()
	var eye: ShadowEnemy = _boss(world)
	world._tick_boss_cast(eye, 0.0)
	var ids: Array[int] = [eye.get_instance_id()]
	for index: int in range(CONTENT.max_enemies - 1):
		var enemy: ShadowEnemy = world.spawn_enemy(0)
		assert_not_null(enemy)
		ids.append(enemy.get_instance_id())
	world._tick_boss_cast(eye, 1.0)
	assert_eq(world.enemies.size(), CONTENT.max_enemies)
	for enemy: ShadowEnemy in world.enemies:
		assert_true(ids.has(enemy.get_instance_id()))
	assert_eq(eye.boss_ring_positions.size(), 0)
	world._remove_enemy(world.enemies.back())
	world._tick_boss_cast(eye, 0.1)
	assert_eq(world.enemies.size(), CONTENT.max_enemies - 1)


func test_partial_capacity_uses_first_slots_once() -> void:
	var world: NightWorld = _world()
	var eye: ShadowEnemy = _boss(world)
	world._tick_boss_cast(eye, 0.0)
	var points: PackedVector2Array = eye.boss_ring_positions.duplicate()
	for index: int in range(CONTENT.max_enemies - 3):
		assert_not_null(world.spawn_enemy(0))
	world._tick_boss_cast(eye, 1.0)
	assert_eq(world.enemies.size(), CONTENT.max_enemies)
	assert_eq(world.enemies[-2].position, points[0])
	assert_eq(world.enemies[-1].position, points[1])
	assert_eq(world._enemy_pool.in_use_count(), world.enemies.size())
	world._remove_enemy(world.enemies.back())
	world._tick_boss_cast(eye, 0.1)
	assert_eq(world.enemies.size(), CONTENT.max_enemies - 1)


func test_nonzero_slots_reset_on_release_reuse_stop_and_start() -> void:
	var world: NightWorld = _world()
	world.hero.position = Vector2(128, 192)
	var eye: ShadowEnemy = _boss(world)
	world._begin_boss_cast(eye)
	assert_gt(eye.boss_ring_positions.size(), 0)
	world._remove_enemy(eye)
	assert_eq(eye.boss_ring_positions.size(), 0)
	assert_eq(eye.boss_ring_kinds.size(), 0)
	var witch: ShadowEnemy = _boss(world, 7)
	assert_eq(witch, eye)
	assert_eq(witch.boss_ring_positions.size(), 0)
	world._begin_boss_cast(witch)
	assert_gt(witch.boss_ring_positions.size(), 0)
	world.stop()
	assert_eq(witch.boss_ring_positions.size(), 0)
	assert_eq(witch.boss_ring_kinds.size(), 0)
	var next: NightSession = NightSession.new()
	next.setup(CONTENT, "ah_ying", {}, 8822)
	world.start(next)
	assert_eq(world.enemies.size(), 0)
	assert_eq(world._enemy_pool.in_use_count(), 0)


func test_nonzero_witch_eye_witch_pool_reuse_clears_all_cast_fields() -> void:
	var world: NightWorld = _world("res://game/night/night_world.tscn", "crystal")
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
	var world: NightWorld = _world("res://game/night/night_world.tscn", "crystal")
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
	var world: NightWorld = _world("res://game/night/night_world.tscn", "crystal")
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
