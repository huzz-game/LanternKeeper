extends "res://tests/test_case.gd"
## 验证移动变换精简、受光提示按需重绘与单次伤害光域求值在边界情形下的行为等价性。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func test_enemy_entry_indicator_redraw_clears_after_fade_and_pool_reset() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var session: NightSession = NightSession.new()
	session.setup(CONTENT, "ah_ying", {}, 1117)
	world.start(session)
	var enemy: ShadowEnemy = world.spawn_enemy(0)
	if not assert_not_null(enemy):
		return
	assert_almost_eq(enemy._entry_left, 0.0, 0.0001)
	enemy.tick(0.1, Vector2.ZERO, false, false)
	assert_almost_eq(enemy._entry_left, 0.0, 0.0001)

	# Entering light triggers 0.55s exclamation indicator, then decays cleanly to 0.0.
	enemy.tick(0.05, Vector2.ZERO, true, false)
	assert_almost_eq(enemy._entry_left, 0.55, 0.0001)
	for _i: int in range(12):
		enemy.tick(0.05, Vector2.ZERO, true, false)
	assert_almost_eq(enemy._entry_left, 0.0, 0.0001)


func test_deal_damage_preserves_shield_short_circuit_and_same_batch_elite_kill_radius() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var session: NightSession = NightSession.new()
	session.setup(CONTENT, "ah_ying", {}, 1117)
	world.start(session)

	var ordinary: ShadowEnemy = world.spawn_enemy(0, true)
	var shield: ShadowEnemy = world.spawn_enemy(8, true)
	var elite: ShadowEnemy = world.spawn_enemy(5, true)
	ordinary.position = Vector2(90.0, 0.0)
	shield.position = Vector2(500.0, 0.0)
	elite.position = Vector2(50.0, 0.0)
	ordinary.hp = 1000.0
	shield.hp = 1000.0
	elite.hp = 10.0

	# Elite within 120px compresses radius to 200 * 0.6 = 120 (inner circle = 60).
	# Ordinary at 90px is in outer circle while elite is alive, but inner circle once elite dies!
	assert_almost_eq(world.effective_radius(), 120.0, 0.01)
	world.deal_damage(shield, 50.0)
	assert_almost_eq(shield.hp, 1000.0, 0.001, "Far shield enemy must ignore outer hits")

	# area_damage iterates backwards: elite (index 2) is hit & killed BEFORE ordinary (index 0)!
	world.area_damage(Vector2.ZERO, 200.0, 20.0)
	assert_false(elite.alive)
	assert_almost_eq(world.effective_radius(), 200.0, 0.01)
	# Ordinary at 90px <= 200 * 0.5 (100px) must immediately receive the 1.25x inner-circle multiplier!
	assert_almost_eq(ordinary.hp, 1000.0 - 25.0, 0.01)
