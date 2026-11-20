extends "res://tests/boss_test_helper.gd"
## Independent timer fix requirements; original inherited worm case is not rewritten.


func _world(scene_path: String = "res://game/night/night_world.tscn",
		map_id: String = "crystal") -> NightWorld:
	return super._world(scene_path, map_id)


func _isolate_crystals(world: NightWorld) -> void:
	for crystal: Node2D in world.crystals:
		crystal.position = Vector2(10000, 10000)
	world.hero.position = Vector2(-700, -700)


func test_timer_crystal_first_two_seconds_then_point_six_without_behavior_reset() -> void:
	var world: NightWorld = _world()
	_isolate_crystals(world)
	world.crystals[0].position = Vector2.ZERO
	world.hero.position = Vector2(-500, 0)
	var enemy: ShadowEnemy = world.spawn_enemy(0)
	enemy.position = Vector2(80, 0)
	enemy.hp = 10000.0
	enemy.root_left = 99.0
	assert_almost_eq(enemy.crystal_probe_left, 2.0)
	world._tick_enemies(1.99, 1000.0)
	assert_almost_eq(enemy.hp, 10000.0)
	world._tick_enemies(0.02, 1000.0)
	assert_lt(enemy.hp, 10000.0)
	assert_lt(enemy.behavior_left, 0.0, "Crystal probe must not reset behavior")
	assert_almost_eq(enemy.crystal_probe_left, 0.6)
	var after_first: float = enemy.hp
	world._tick_enemies(0.59, 1000.0)
	assert_almost_eq(enemy.hp, after_first)
	world._tick_enemies(0.02, 1000.0)
	assert_lt(enemy.hp, after_first)
	assert_almost_eq(enemy.crystal_probe_left, 0.6)


func test_timer_worm_erodes_and_retargets_without_crystal_clock_interference() -> void:
	var world: NightWorld = _world()
	_isolate_crystals(world)
	world.field.reset()
	var first: Vector2 = world.field.center(world.field.world_cell(Vector2(128, 128)))
	var second: Vector2 = first + Vector2(96, 0)
	world.field.illuminate(first, 20.0, 4.0)
	world.field.illuminate(second, 20.0, 4.0)
	var worm: ShadowEnemy = world.spawn_enemy(3)
	worm.position = first
	worm.behavior_left = 0.0
	worm.crystal_probe_left = 0.0
	world._tick_enemies(0.0, 200.0)
	assert_false(world.field.is_flower(first))
	assert_almost_eq(worm.behavior_left, 1.0)
	assert_almost_eq(worm.crystal_probe_left, 0.6)
	world._tick_enemies(1.0, 200.0)
	assert_almost_eq(worm.behavior_left, 0.0)
	assert_almost_eq(worm.crystal_probe_left, 0.6)
	world._tick_enemies(0.0, 200.0)
	assert_eq(worm.destination, second)
	assert_almost_eq(worm.behavior_left, 1.0)
	for tick: int in range(600):
		world._tick_enemies(1.0 / 60.0, 200.0)
		if not world.field.is_flower(second):
			break
	assert_false(world.field.is_flower(second))


func test_timer_scissors_cut_again_at_original_point_seven_interval() -> void:
	var world: NightWorld = _world()
	_isolate_crystals(world)
	var scissors: ShadowEnemy = world.spawn_enemy(9)
	scissors.position = Vector2(144, 144)
	scissors.root_left = 99.0
	scissors.behavior_left = 0.0
	scissors.crystal_probe_left = 0.0
	world.trail.positions = PackedVector2Array([scissors.position])
	world.trail.times = PackedFloat32Array([0.0])
	world._tick_enemies(0.0, 200.0)
	assert_eq(world.trail.positions.size(), 0)
	assert_almost_eq(scissors.behavior_left, 0.7)
	assert_almost_eq(scissors.crystal_probe_left, 0.6)
	world.trail.positions = PackedVector2Array([scissors.position])
	world.trail.times = PackedFloat32Array([0.0])
	world._tick_enemies(0.7, 200.0)
	assert_eq(world.trail.positions.size(), 1)
	assert_almost_eq(scissors.behavior_left, 0.0)
	world._tick_enemies(0.0, 200.0)
	assert_eq(world.trail.positions.size(), 0)
	assert_almost_eq(scissors.behavior_left, 0.7)


func test_timer_pool_release_and_reuse_reset_independent_probe() -> void:
	var world: NightWorld = _world()
	var worm: ShadowEnemy = world.spawn_enemy(3)
	worm.crystal_probe_left = -4.0
	worm.behavior_left = 0.37
	world._remove_enemy(worm)
	assert_almost_eq(worm.crystal_probe_left, 0.0)
	var scissors: ShadowEnemy = world.spawn_enemy(9)
	assert_eq(scissors, worm)
	assert_almost_eq(scissors.crystal_probe_left, 2.0)
	assert_almost_eq(scissors.behavior_left, 0.85)
	world.stop()
	assert_almost_eq(scissors.crystal_probe_left, 0.0)


func test_timer_boss_excluded_from_probe_damage_keeps_root_branch() -> void:
	var world: NightWorld = _world()
	_isolate_crystals(world)
	world.crystals[0].position = Vector2.ZERO
	world.hero.position = Vector2(-500, 0)
	var eye: ShadowEnemy = _boss(world, 6)
	eye.position = Vector2(80, 0)
	eye.behavior_left = 10.0
	eye.crystal_probe_left = 0.0
	eye.root_left = 0.0
	var health: float = eye.hp
	world._tick_enemies(0.0, 1000.0)
	assert_almost_eq(eye.hp, health)
	assert_almost_eq(eye.root_left, 2.0)
	assert_almost_eq(eye.crystal_probe_left, 0.0)
	assert_almost_eq(eye.behavior_left, 10.0)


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
