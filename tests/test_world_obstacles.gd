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
