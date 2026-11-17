extends "res://tools/tests/boss_coverage_candidate/test_boss_lifecycle_candidate.gd"
## Same original 600-tick case and assertions, with read-only sampled state.


func _world(scene_path: String = "res://tools/tests/worm_diagnostic/diagnostic_world.tscn") \
		-> NightWorld:
	return super._world(scene_path)


func _sample(world: NightWorld, worm: ShadowEnemy, flower: Vector2, step: int) -> void:
	var cell: Vector2i = world.field.world_cell(worm.position)
	var flower_cell: Vector2i = world.field.world_cell(flower)
	var target: Vector2 = worm.destination
	var normal: Vector2 = worm.mover.wall_normal
	print("WORM_DIAGNOSTIC " + JSON.stringify({
		"step": step, "position": [worm.position.x, worm.position.y],
		"target": [target.x, target.y], "flower": [flower.x, flower.y],
		"hero": [world.hero.position.x, world.hero.position.y],
		"cell": [cell.x, cell.y], "flower_cell": [flower_cell.x, flower_cell.y],
		"flower_present": world.field.is_flower(flower),
		"worm_in_flower": world.field.is_flower(worm.position),
		"distance": worm.position.distance_to(flower),
		"position_clear": worm.mover.is_clear_at(world.to_global(worm.position)),
		"flower_clear": worm.mover.is_clear_at(world.to_global(flower)),
		"blocked": worm.mover.blocked, "wall_normal": [normal.x, normal.y],
		"behavior_left": worm.behavior_left, "age": worm.age,
		"physics_frame": Engine.get_physics_frames(),
		"process_frame": Engine.get_process_frames(),
		"field_clock": world.field.get("_clock"),
		"flower_progress": world.field.progress[
			flower_cell.y * world.field.grid_width + flower_cell.x],
		"erode_calls": world.field.get("erode_calls"),
		"erode_arguments": world.field.get("erode_arguments")
	}))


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
	_sample(world, worm, flower, -1)
	world._tick_enemies(0.0, 200.0)
	_sample(world, worm, flower, 0)
	assert_eq(worm.destination, flower)
	var distance_before: float = worm.position.distance_to(flower)
	for tick: int in range(600):
		world._tick_enemies(1.0 / 60.0, 200.0)
		if (tick + 1) % 60 == 0:
			_sample(world, worm, flower, tick + 1)
		if not world.field.is_flower(flower):
			break
	_sample(world, worm, flower, 601)
	assert_lt(worm.position.distance_to(flower), distance_before)
	assert_false(world.field.is_flower(flower))
