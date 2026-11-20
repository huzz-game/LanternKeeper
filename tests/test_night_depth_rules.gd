extends "res://tests/test_case.gd"
## Depth six advances only the worm entry gate; ordinary dawn waves stay intact.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _world(depth: int, elapsed: float, dawn: float = 0.0) -> NightWorld:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 6841)
	model.depth = depth
	model.elapsed = elapsed
	model.dawn = dawn
	world.start(model)
	return world


func _spawn_tick(world: NightWorld) -> void:
	world._spawn_left = 0.0
	world._tick_spawning(0.0)


func test_worm_starts_at_sixty_seconds_only_from_depth_six() -> void:
	var world: NightWorld = _world(6, 59.99)
	_spawn_tick(world)
	var first_wave_size: int = world.enemies.size()
	assert_true(first_wave_size >= CONTENT.wave_min_count and first_wave_size <= CONTENT.wave_max_count)
	for enemy: ShadowEnemy in world.enemies:
		assert_eq(str(enemy.data.id), "round")
	assert_false(world._early_worm_spawned)
	world.session.elapsed = 60.0
	_spawn_tick(world)
	assert_eq(str(world.enemies[first_wave_size].data.id), "worm")
	assert_true(world._early_worm_spawned)
	var second_wave_size: int = world.enemies.size() - first_wave_size
	assert_true(second_wave_size >= CONTENT.wave_min_count and second_wave_size <= CONTENT.wave_max_count,
		"The guaranteed worm replaces a slot inside the wave without adding an extra wave")
	world = _world(5, 90.0)
	for index: int in range(6):
		_spawn_tick(world)
	for enemy: ShadowEnemy in world.enemies:
		assert_eq(str(enemy.data.id), "round")
	assert_false(world._early_worm_spawned)


func test_early_worm_does_not_unlock_other_dawn_gated_enemies() -> void:
	var world: NightWorld = _world(6, 60.0)
	var worm_count: int = 0
	var round_count: int = 0
	for index: int in range(80):
		_spawn_tick(world)
		var id: String = str(world.enemies.back().data.id)
		assert_true(id in ["round", "worm"])
		worm_count += 1 if id == "worm" else 0
		round_count += 1 if id == "round" else 0
	assert_gt(worm_count, 1, "Worms remain in the pool after their guaranteed first slot")
	assert_gt(round_count, 0, "The original enemy candidate remains available")
	world = _world(6, 60.0, 0.2)
	for index: int in range(30):
		_spawn_tick(world)
		assert_true(str(world.enemies.back().data.id) in ["round", "bat", "worm"])


func test_full_pool_retries_guarantee_and_restart_resets_it() -> void:
	var world: NightWorld = _world(10, 60.0)
	for index: int in range(CONTENT.max_enemies):
		world.spawn_enemy(0)
	_spawn_tick(world)
	assert_false(world._early_worm_spawned)
	world._remove_enemy(world.enemies[0])
	_spawn_tick(world)
	assert_eq(str(world.enemies.back().data.id), "worm")
	assert_true(world._early_worm_spawned)
	var next: NightSession = NightSession.new()
	next.setup(CONTENT, "ah_ying", {}, 6841)
	next.depth = 6
	next.elapsed = 60.0
	world.start(next)
	assert_false(world._early_worm_spawned)
	_spawn_tick(world)
	assert_eq(str(world.enemies[0].data.id), "worm")


func test_ordinary_dawn_wave_still_contains_all_five_types() -> void:
	var world: NightWorld = _world(1, 0.0, 0.55)
	world._next_elite = 0.8
	var seen: Dictionary[String, bool] = {}
	for index: int in range(50):
		_spawn_tick(world)
	for enemy: ShadowEnemy in world.enemies:
		seen[str(enemy.data.id)] = true
	for id: String in ["round", "bat", "moth", "worm", "mist"]:
		assert_true(seen.has(id))
	assert_false(world._early_worm_spawned)
