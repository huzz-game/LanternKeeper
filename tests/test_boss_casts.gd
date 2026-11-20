extends "res://tests/test_case.gd"
## Approved one-second warnings and depth-eight phases, without balance shortcuts.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func _world(depth: int = 8) -> NightWorld:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 8821)
	model.depth = depth
	world.start(model)
	return world


func _boss(world: NightWorld, index: int = 6, fraction: float = 0.2) -> ShadowEnemy:
	var enemy: ShadowEnemy = world.spawn_enemy(index, true)
	enemy.position = Vector2(450, 0)
	enemy.hp = enemy.maximum_hp * fraction
	enemy.behavior_left = 0.0
	return enemy


func test_eye_warning_precedes_eclipse_and_mixed_ring_stays_at_locked_center() -> void:
	var world: NightWorld = _world()
	var enemy: ShadowEnemy = _boss(world)
	watch_signals(world)
	world._tick_enemies(0.0, 200.0)
	assert_eq(enemy.boss_phase, 3)
	assert_almost_eq(enemy.boss_windup_left, 1.0)
	assert_almost_eq(enemy.behavior_left, CONTENT.boss_cycle_seconds)
	assert_true(enemy.animator.library.has_animation(&"blink"), "Preserve the imported blink animation")
	assert_eq(enemy.animator._animation, &"cast", "Boss cast plays dedicated PixelLab cast animation")
	assert_true(enemy.charge_halo.visible, "Boss cast activates clip-free multi-ring charge halo")
	assert_eq(world.enemies.size(), 1)
	world.hero.position = Vector2(400, 400)
	world._tick_boss_cast(enemy, 0.99)
	assert_almost_eq(world.eclipse_left, 0.0)
	assert_eq(world.enemies.size(), 1)
	world._tick_boss_cast(enemy, 0.011)
	assert_almost_eq(world.eclipse_left, 2.0)
	var worms: int = 0
	var rounds: int = 0
	for spawned: ShadowEnemy in world.enemies:
		if spawned == enemy:
			continue
		assert_almost_eq(spawned.position.length(), CONTENT.boss_ring_radius, 0.01)
		worms += 1 if str(spawned.data.id) == "worm" else 0
		rounds += 1 if str(spawned.data.id) == "round" else 0
	assert_eq(worms, 3)
	assert_eq(rounds, 3)
	assert_signal_emit_count(world, "notice_posted", 1)
	world._tick_boss_cast(enemy, 0.1)
	assert_eq(world.enemies.size(), 7, "A completed warning resolves only once")


func test_third_phase_requires_depth_eight_and_strictly_below_quarter_health() -> void:
	var world: NightWorld = _world(7)
	var enemy: ShadowEnemy = _boss(world)
	world._tick_boss_cast(enemy, 0.0)
	assert_eq(enemy.boss_phase, 2)
	world._tick_boss_cast(enemy, 1.0)
	for spawned: ShadowEnemy in world.enemies:
		assert_ne(str(spawned.data.id), "worm")
	world = _world(8)
	enemy = _boss(world, 6, 0.25)
	world._tick_boss_cast(enemy, 0.0)
	assert_eq(enemy.boss_phase, 2)
	world = _world(8)
	enemy = _boss(world, 6, 0.249)
	world._tick_boss_cast(enemy, 0.0)
	assert_eq(enemy.boss_phase, 3)
	world = _world(8)
	enemy = _boss(world, 6, 0.5)
	world._tick_boss_cast(enemy, 0.0)
	assert_eq(enemy.boss_phase, 1)
	world._tick_boss_cast(enemy, 1.0)
	assert_eq(world.enemies.size(), 1)


func test_witch_locks_player_and_nearest_lit_lamp_before_any_erosion() -> void:
	var world: NightWorld = _world()
	var enemy: ShadowEnemy = _boss(world, 7)
	world.lamps[0].lit = true
	world.lamps[0].position = Vector2(0, 300)
	world.lamps[1].lit = true
	world.lamps[1].position = Vector2(0, -700)
	world.field.illuminate(Vector2.ZERO, 200.0, 4.0)
	world.field.illuminate(Vector2(0, 300), 200.0, 4.0)
	var flowers: int = world.field.flower_count
	world._tick_enemies(0.0, 200.0)
	assert_eq(enemy.animator._animation, &"cast")
	assert_true(enemy.boss_has_secondary)
	assert_eq(enemy.boss_secondary_target, Vector2(0, 300))
	world.hero.position = Vector2(650, 650)
	world._tick_boss_cast(enemy, 0.99)
	world._tick_character_effects(0.5)
	assert_eq(world.field.flower_count, flowers)
	assert_almost_eq(world._fog_left, 0.0)
	world._tick_boss_cast(enemy, 0.011)
	assert_almost_eq(world._fog_left, 3.0)
	assert_eq(world._fog_center, Vector2.ZERO)
	assert_eq(world._fog_lamp_center, Vector2(0, 300))
	assert_true(world._fog_has_lamp)
	world._tick_character_effects(1.0)
	assert_false(world.field.is_flower(Vector2.ZERO))
	assert_false(world.field.is_flower(Vector2(0, 300)))
	assert_almost_eq(world.session.health, world.session.max_health())


func test_witch_without_lit_lamp_only_targets_player() -> void:
	var world: NightWorld = _world()
	var enemy: ShadowEnemy = _boss(world, 7)
	world._tick_boss_cast(enemy, 0.0)
	assert_false(enemy.boss_has_secondary)
	world._tick_boss_cast(enemy, 1.0)
	assert_false(world._fog_has_lamp)
	world = _world(7)
	world.lamps[0].lit = true
	enemy = _boss(world, 7)
	world._tick_boss_cast(enemy, 0.0)
	assert_false(enemy.boss_has_secondary)


func test_pause_freezes_warning_and_pool_reuse_cancels_pending_cast() -> void:
	var world: NightWorld = _world()
	var enemy: ShadowEnemy = _boss(world, 7)
	world._tick_boss_cast(enemy, 0.0)
	get_tree().paused = true
	world._physics_process(1.5)
	world._tick_boss_cast(enemy, 1.5)
	get_tree().paused = false
	assert_almost_eq(enemy.boss_windup_left, 1.0)
	assert_almost_eq(world._fog_left, 0.0)
	world._remove_enemy(enemy)
	assert_almost_eq(enemy.boss_windup_left, 0.0)
	assert_false(enemy.boss_has_secondary)
	var reused: ShadowEnemy = world.spawn_enemy(0)
	assert_eq(reused, enemy)
	assert_eq(reused.boss_phase, 1)
	assert_eq(reused.boss_target, Vector2.ZERO)
	world._tick_character_effects(2.0)
	assert_almost_eq(world._fog_left, 0.0)
	world.stop()
	assert_false(world._fog_has_lamp)


func test_boss_death_during_windup_cancels_effect_and_preserves_victory() -> void:
	var world: NightWorld = _world()
	world.session.dawn = 0.8
	world._tick_spawning(0.0)
	var enemy: ShadowEnemy = world.boss
	enemy.behavior_left = 0.0
	world._tick_boss_cast(enemy, 0.0)
	world.deal_damage(enemy, enemy.maximum_hp * 2.0)
	assert_true(world.session.boss_defeated)
	assert_eq(world.session.bosses_defeated, 1)
	assert_almost_eq(enemy.boss_windup_left, 0.0)
	world._tick_boss_cast(enemy, 2.0)
	assert_almost_eq(world.eclipse_left, 0.0)


func test_warning_start_interval_matches_authored_boss_cycle() -> void:
	var world: NightWorld = _world()
	_boss(world, 6, 0.8)
	watch_signals(world)
	world._tick_enemies(0.0, 0.0)
	var pre_steps: int = floori(CONTENT.boss_cycle_seconds * 10.0) - 1
	for index: int in range(pre_steps):
		world._tick_enemies(0.1, 0.0)
	assert_signal_emit_count(world, "notice_posted", 1)
	world._tick_enemies(0.2, 0.0)
	world._tick_enemies(0.0, 0.0)
	assert_signal_emit_count(world, "notice_posted", 2)
