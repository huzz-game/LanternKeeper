extends "res://tests/test_case.gd"
## New requirements for the separate repair overlay. Original baseline stays immutable.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const CAPTURE: String = "res://tools/tests/boss_warning_candidate/warning_capture_world.tscn"


func _world(scene_path: String = "res://game/night/night_world.tscn") -> NightWorld:
	var world: NightWorld = add_scene(scene_path) as NightWorld
	world.set_physics_process(false)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 8821)
	model.depth = 8
	world.start(model)
	return world


func _boss(world: NightWorld, kind: int = 6) -> ShadowEnemy:
	var enemy: ShadowEnemy = world.spawn_enemy(kind, true)
	assert_not_null(enemy)
	enemy.hp = enemy.maximum_hp * 0.2
	enemy.behavior_left = 0.0
	return enemy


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
