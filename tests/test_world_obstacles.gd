extends "res://tests/test_case.gd"
## Exercise actual physics bodies, swept movement, spawn clearance and pooled pursuit.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func test_rock_blocks_four_sides_and_fast_motion_keeps_foot_anchor() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/world_obstacles.tscn") as Node2D
	var hero: LanternHero = fixture.get_node("Hero") as LanternHero
	await get_tree().physics_frame
	for origin: Vector2 in [Vector2(-200, -20), Vector2(200, -20),
		Vector2(0, -200), Vector2(0, 200)]:
		hero.position = origin
		var goal: Vector2 = Vector2(0, -20)
		hero.move_in_world(origin.direction_to(goal) * 250.0)
		assert_true(hero.position.distance_to(goal) > 25.0, "Cannot tunnel through rock")
		assert_true((hero.position - goal).dot(origin - goal) > 0.0, "Stays on entry side")
		assert_true(hero.mover.position.length() < 0.001, "Collider remains at the feet")


func test_thin_wall_stops_dash_and_diagonal_movement_slides() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/world_obstacles.tscn") as Node2D
	var hero: LanternHero = fixture.get_node("Hero") as LanternHero
	await get_tree().physics_frame
	hero.position = Vector2(-500, 0)
	hero.move_in_world(Vector2(900, 0))
	assert_true(hero.position.x < -410.0, "A one-frame 900px dash stops at a 4px wall")
	hero.position = Vector2(-500, -50)
	hero.move_in_world(Vector2(150, 110))
	assert_true(hero.position.x < -410.0)
	assert_true(hero.position.y > 50.0, "Tangential displacement survives collision")


func test_tree_trunk_blocks_but_canopy_is_walkable() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/world_obstacles.tscn") as Node2D
	var hero: LanternHero = fixture.get_node("Hero") as LanternHero
	await get_tree().physics_frame
	hero.position = Vector2(300, -15)
	hero.move_in_world(Vector2(200, 0))
	assert_true(hero.position.x < 365.0, "Solid trunk")
	hero.position = Vector2(300, -110)
	hero.move_in_world(Vector2(200, 0))
	assert_almost_eq(hero.position.x, 500.0, 0.1, "Can walk behind canopy")


func test_enemy_goes_around_rock_and_reuse_clears_steering() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/world_obstacles.tscn") as Node2D
	var enemy: ShadowEnemy = fixture.get_node("Enemy") as ShadowEnemy
	await get_tree().physics_frame
	var finishes: Array[Vector2] = []
	for repetition: int in range(2):
		enemy.setup(CONTENT.enemies[0], Vector2(0, 130), 1.0)
		for step: int in range(1200):
			var previous: Vector2 = enemy.position
			enemy.tick(1.0 / 60.0, Vector2(0, -180), true, false)
			assert_true(enemy.position.distance_to(previous) < 3.0, "No teleport workaround")
			if enemy.position.distance_to(Vector2(0, -180)) < 8.0:
				break
		assert_true(enemy.position.distance_to(Vector2(0, -180)) < 8.0,
			"A stationary target behind the rock remains reachable")
		finishes.append(enemy.position)
		enemy.on_pool_released()
		assert_eq(enemy._avoidance_direction, Vector2.ZERO)
	assert_true(finishes[0].distance_to(finishes[1]) < 0.01, "Deterministic pooled pursuit")
	var origins: Array[Vector2] = [Vector2(0, -180), Vector2(-200, -20), Vector2(200, -20)]
	var targets: Array[Vector2] = [Vector2(0, 130), Vector2(200, -20), Vector2(-200, -20)]
	for side: int in range(origins.size()):
		enemy.setup(CONTENT.enemies[0], origins[side], 1.0)
		for step: int in range(1200):
			enemy.tick(1.0 / 60.0, targets[side], true, false)
			if enemy.position.distance_to(targets[side]) < 8.0:
				break
		assert_true(enemy.position.distance_to(targets[side]) < 8.0,
			"Pursuit must also pass the other three sides")


func test_spawn_relocation_avoids_scenery_and_radius_is_instance_local() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var session: NightSession = NightSession.new()
	session.setup(CONTENT, "ah_ying", {}, 1117)
	world.start(session)
	await get_tree().physics_frame
	var enemy: ShadowEnemy = world.spawn_enemy(0)
	assert_not_null(enemy)
	assert_false(enemy.mover.is_clear_at(world.to_global(Vector2(-360, -60))))
	assert_true(world._place_enemy(enemy, Vector2(-360, -60)))
	assert_true(enemy.mover.is_clear_at(enemy.global_position))
	var second: ShadowEnemy = world.spawn_enemy(0)
	var original_radius: float = (second.mover.footprint.shape as CircleShape2D).radius
	enemy.mover.set_radius(22.0)
	assert_almost_eq((second.mover.footprint.shape as CircleShape2D).radius, original_radius)
	assert_true(world.y_sort_enabled)
	assert_true((world.get_node("MeadowScenery") as Node2D).y_sort_enabled)
	assert_true((world.get_node("EnemyPool") as Node2D).y_sort_enabled)
	world._enemy_pool.release(enemy)
	await get_tree().physics_frame
	var reused: ShadowEnemy = world._enemy_pool.acquire() as ShadowEnemy
	reused.setup(CONTENT.enemies[0], Vector2(-360, 40), 1.0)
	reused.tick(1.0, Vector2(-360, -180), true, false)
	assert_true(reused.position.y > -35.0, "Same-frame pool reuse must collide immediately")


func test_large_boss_reaches_player_sized_edge_targets_from_four_sides() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/world_obstacles.tscn") as Node2D
	var enemy: ShadowEnemy = fixture.get_node("Enemy") as ShadowEnemy
	var hero: LanternHero = fixture.get_node("Hero") as LanternHero
	await get_tree().physics_frame
	var origins: Array[Vector2] = [Vector2(0, -220), Vector2(0, 180),
		Vector2(-220, -20), Vector2(220, -20)]
	var targets: Array[Vector2] = [Vector2(0, 12), Vector2(0, -71),
		Vector2(98, -6), Vector2(-97, -28)]
	for side: int in range(origins.size()):
		enemy.setup(CONTENT.enemies[7], origins[side], 1.0)
		assert_almost_eq((enemy.mover.footprint.shape as CircleShape2D).radius, 22.0)
		assert_true(hero.mover.is_clear_at(targets[side]), "Player footprint fits by the rock")
		assert_false(enemy.mover.is_clear_at(targets[side]), "Boss cannot occupy player center")
		var trace: Dictionary = _pursue(enemy, targets[side], 2400)
		_assert_pursuit(trace, 50.0, 500.0, "large boss side " + str(side))


func test_distant_second_wall_does_not_hold_first_wall_tangent() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/separated_obstacles.tscn") as Node2D
	var enemy: ShadowEnemy = fixture.get_node("Enemy") as ShadowEnemy
	await get_tree().physics_frame
	enemy.setup(CONTENT.enemies[7], Vector2(0, -180), 1.0)
	var trace: Dictionary = _pursue(enemy, Vector2(0, 650), 3000)
	_assert_pursuit(trace, 50.0, 750.0, "two separated walls")
	assert_true(float(trace.first_midpoint_x) >= 0.0 and float(trace.first_midpoint_x) < 180.0,
		"A distant wall must not postpone turning toward the space between walls")
	assert_true(float(trace.max_abs_x) < 260.0, "Avoid local walls without a map-wide detour")


func test_large_boss_thin_wall_and_pool_reuse_preserve_motion_limits() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/world_obstacles.tscn") as Node2D
	var enemy: ShadowEnemy = fixture.get_node("Enemy") as ShadowEnemy
	await get_tree().physics_frame
	var finishes: Array[Vector2] = []
	for repetition: int in range(2):
		enemy.setup(CONTENT.enemies[7], Vector2(-500, 0), 1.0)
		assert_eq(enemy._avoidance_sign, 0.0, "Same-frame setup resets the chosen side")
		var trace: Dictionary = _pursue(enemy, Vector2(-300, 0), 1500)
		_assert_pursuit(trace, 50.0, 650.0, "thin wall pool cycle " + str(repetition))
		finishes.append(enemy.position)
		enemy.on_pool_released()
		assert_eq(enemy._avoidance_direction, Vector2.ZERO)
		assert_almost_eq(enemy._avoidance_sign, 0.0)
		assert_almost_eq(enemy._avoidance_probe_left, 0.0)
	assert_almost_eq(finishes[0], finishes[1], 0.001, "Pool reuse is deterministic")


func test_large_boss_reaches_real_1217_and_1219_scenery_positions() -> void:
	var fixture: Node2D = add_scene("res://tests/fixtures/meadow_pursuit.tscn") as Node2D
	var enemy: ShadowEnemy = fixture.get_node("Enemy") as ShadowEnemy
	await get_tree().physics_frame
	# First observed boss positions reconstructed from the archived telemetry reset.
	var origins: Array[Vector2] = [Vector2(535.64514, -226.45425),
		Vector2(703.94989, 757.68585)]
	var targets: Array[Vector2] = [Vector2(349.77252, 301.00372),
		Vector2(463.76624, 249.06219)]
	for index: int in range(origins.size()):
		enemy.setup(CONTENT.enemies[7], origins[index], 1.0)
		var trace: Dictionary = _pursue(enemy, targets[index], 3600)
		_assert_pursuit(trace, 50.0, 990.0, "real meadow seed " + str(1217 + index * 2))


func _pursue(enemy: ShadowEnemy, target: Vector2, steps: int) -> Dictionary:
	# Clearance adds a safety margin; penetration must query the actual footprint.
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = enemy.mover.footprint.shape
	query.collision_mask = enemy.mover.collision_mask
	query.margin = 0.0
	var trace: Dictionary = {"minimum_distance": enemy.position.distance_to(target),
		"max_abs_x": absf(enemy.position.x), "max_extent": 0.0,
		"max_step": 0.0, "speed_limit": float(enemy.data.speed) / 60.0,
		"contact_steps": 0, "maximum_contact_depth": 0.0,
		"collision_margin": enemy.mover.collision_margin, "first_midpoint_x": -1.0}
	trace.max_extent = maxf(absf(enemy.position.x), absf(enemy.position.y))
	for step: int in range(steps):
		var previous: Vector2 = enemy.position
		enemy.tick(1.0 / 60.0, target, true, false)
		trace.minimum_distance = minf(float(trace.minimum_distance),
			enemy.position.distance_to(target))
		trace.max_step = maxf(float(trace.max_step), previous.distance_to(enemy.position))
		trace.max_abs_x = maxf(float(trace.max_abs_x), absf(enemy.position.x))
		trace.max_extent = maxf(float(trace.max_extent),
			maxf(absf(enemy.position.x), absf(enemy.position.y)))
		query.transform = Transform2D(0.0, enemy.global_position)
		if not enemy.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
			trace.contact_steps = int(trace.contact_steps) + 1
			var contacts: PackedVector2Array = (
				enemy.get_world_2d().direct_space_state.collide_shape(query))
			for index: int in range(0, contacts.size(), 2):
				trace.maximum_contact_depth = maxf(float(trace.maximum_contact_depth),
					contacts[index].distance_to(contacts[index + 1]))
		if enemy.position.y >= 150.0 and float(trace.first_midpoint_x) < 0.0:
			trace.first_midpoint_x = absf(enemy.position.x)
	trace["end"] = enemy.position
	return trace


func _assert_pursuit(trace: Dictionary, attack_distance: float, bound: float,
		label: String) -> void:
	print("PURSUIT_TRACE " + label + " " + JSON.stringify(trace))
	assert_lt(float(trace.minimum_distance), attack_distance, label + " can engage")
	assert_lt(float(trace.max_extent), bound, label + " stays within local pursuit bounds")
	assert_true(float(trace.max_step) <= float(trace.speed_limit) + 0.01,
		label + " never teleports or exceeds its authored speed")
	assert_true(float(trace.maximum_contact_depth) <= float(trace.collision_margin),
		label + " never penetrates scenery beyond the existing physics contact margin")
