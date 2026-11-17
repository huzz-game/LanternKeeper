extends "res://tests/test_case.gd"
## Identical source is installed in baseline and candidate verification projects.

const Probe: Script = preload("res://tests/support/enemy_uniform_probe.gd")

var _probe: Probe


func after_each() -> void:
	if _probe != null:
		_probe.cleanup()


func test_real_uniforms_settings_pool_and_world_contract() -> void:
	_probe = Probe.new()
	_probe.prepare(self)
	if not assert_true(_probe.errors.is_empty(), str(_probe.errors)):
		return
	await wait_frames(2)
	for index: int in range(Probe.STEPS.size()):
		_probe.step(index)
		assert_true(_probe.errors.is_empty(), Probe.STEPS[index] + ": " + str(_probe.errors))
		# Flush pool deferred lifecycle, without advancing controlled simulation.
		await wait_frames(2)
	assert_gt(_probe.trace.size(), Probe.STEPS.size(), "same-frame checkpoints recorded")


func test_real_mist_death_spawns_four_reset_children_and_reuses_same_node() -> void:
	_probe = Probe.new()
	_probe.prepare(self)
	await wait_frames(2)
	var mist: ShadowEnemy = _probe.first
	mist.setup(_probe._entry("mist"), Vector2(-120.0, 40.0), 1.0)
	mist.tick(0.3, mist.position, true, false)
	mist.hit(1.0, mist.position - Vector2.RIGHT)
	mist.tick(0.0, mist.position, true, false)
	assert_almost_eq(float(mist.sprite.get_instance_shader_parameter(&"edge_light")), 1.0)
	assert_gt(float(mist.sprite.get_instance_shader_parameter(&"flash_amount")), 0.0)
	var count: int = _probe.world.enemies.size()
	var kills: int = _probe.world.session.kills
	var frame: int = Engine.get_process_frames()
	_probe.world.deal_damage(mist, mist.maximum_hp * 10.0)
	assert_eq(Engine.get_process_frames(), frame)
	assert_eq(_probe.world.session.kills, kills + 1)
	assert_eq(_probe.world.enemies.size(), count - 1 + 4)
	assert_true(_probe.world.enemies.has(mist), "Dead mist node is reused by a child")
	assert_eq(str(mist.data.id), "round")
	for child: ShadowEnemy in _probe.world.enemies:
		if child == _probe.second:
			continue
		assert_eq(str(child.data.id), "round")
		assert_true(child.alive and child.visible)
		assert_eq(float(child.sprite.get_instance_shader_parameter(&"edge_light")), 0.0)
		assert_eq(float(child.sprite.get_instance_shader_parameter(&"flash_amount")), 0.0)
	await wait_frames(2)
	assert_eq(mist.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_true(mist.alive and mist.visible)


func test_bat_light_entry_and_boss_animation_still_advance() -> void:
	_probe = Probe.new()
	_probe.prepare(self)
	var enemy: ShadowEnemy = _probe.first
	enemy.setup(_probe._entry("bat"), Vector2(-120.0, 40.0), 1.0)
	enemy.tick(0.3, enemy.position, false, false)
	enemy.tick(0.1, enemy.position, true, false)
	assert_almost_eq(enemy.root_left, 0.5)
	assert_almost_eq(float(enemy.sprite.get_instance_shader_parameter(&"edge_light")), 0.5)
	enemy.tick(0.1, enemy.position, true, false)
	assert_almost_eq(enemy.root_left, 0.4)
	for id: String in ["eye", "witch"]:
		enemy.setup(_probe._entry(id), Vector2(-120.0, 40.0), 1.0)
		enemy.behavior_left = 4.0
		enemy.tick(0.0, enemy.position, false, false)
		assert_eq(enemy.animator._animation, &"blink" if id == "eye" else &"cast")
		assert_true(enemy.animator._locked)


func test_failed_placement_release_then_reuse_resets_real_uniforms() -> void:
	_probe = Probe.new()
	_probe.prepare(self)
	await wait_frames(2)
	_probe.world._remove_enemy(_probe.first)
	var enemy: ShadowEnemy = _probe.world._enemy_pool.acquire() as ShadowEnemy
	enemy.setup(_probe._entry("round"), Vector2.ZERO, 1.0)
	enemy.tick(0.3, enemy.position, true, false)
	# Fixture-only geometry covers every relocation candidate with real scenery overlaps.
	# setup on reuse restores the production footprint; content/balance data stay untouched.
	enemy.mover.set_radius(4096.0)
	assert_false(_probe.world._place_enemy(enemy, Vector2.ZERO))
	_probe.world._enemy_pool.release(enemy)
	assert_false(enemy.visible)
	var reused: ShadowEnemy = _probe.world._enemy_pool.acquire() as ShadowEnemy
	assert_eq(reused, enemy)
	reused.setup(_probe._entry("round"), Vector2(-120.0, 40.0), 1.0)
	assert_lt((reused.mover.footprint.shape as CircleShape2D).radius, 23.0)
	assert_eq(float(reused.sprite.get_instance_shader_parameter(&"edge_light")), 0.0)
	assert_eq(float(reused.sprite.get_instance_shader_parameter(&"flash_amount")), 0.0)
	await wait_frames(2)
	assert_eq(reused.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_true(reused.visible and reused.alive)
