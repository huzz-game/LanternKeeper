extends "res://tests/test_case.gd"
## 验证开发试玩左侧垂直 Debug 面板与子步进倍速模式：1x~3x 倍速、即时升级、掉落觉醒箱、指定刷 N 只怪、直获任意技能/满级觉醒。


func test_substepped_speed_mode_scales_combat_without_mutating_engine_time_scale() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(3101)
	app.world.set_physics_process(false)
	assert_almost_eq(app.world.time_scale, 1.0)
	assert_almost_eq(Engine.time_scale, 1.0)

	# Cycle 1x -> 1.5x -> 2x -> 3x -> 1x
	app._on_debug_command_requested("speed_cycle", {})
	assert_almost_eq(app.world.time_scale, 1.5)
	assert_eq(app.ui.debug_dock._speed_button.text, "倍速 1.5x")
	app._on_debug_command_requested("speed_cycle", {})
	assert_almost_eq(app.world.time_scale, 2.0)
	assert_eq(app.ui.debug_dock._speed_button.text, "倍速 2x")
	app._on_debug_command_requested("speed_cycle", {})
	assert_almost_eq(app.world.time_scale, 3.0)
	assert_eq(app.ui.debug_dock._speed_button.text, "倍速 3x")
	assert_almost_eq(Engine.time_scale, 1.0, 0.001,
		"Engine.time_scale stays 1.0 so audio/UI never distort")

	# Sub-stepped 3x advances elapsed time 3x faster than 1x
	var elapsed_before: float = app.session.elapsed
	app.world._physics_process(0.1)
	assert_almost_eq(app.session.elapsed - elapsed_before, 0.3, 0.01)

	app._on_debug_command_requested("speed_cycle", {})
	assert_almost_eq(app.world.time_scale, 1.0)
	app.world.stop()


func test_debug_dock_level_up_chest_spawn_enemies_and_grant_any_skill() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(3102)
	app.world.set_physics_process(false)

	# 1. Collapse / expand toggle works cleanly
	assert_true(app.ui.debug_dock._body.visible)
	app.ui.debug_dock.toggle_collapsed()
	assert_false(app.ui.debug_dock._body.visible)
	app.ui.debug_dock.toggle_collapsed()
	assert_true(app.ui.debug_dock._body.visible)

	# 2. Drop CatalystChest on demand
	assert_eq(app.world.catalysts.size(), 0)
	app._on_debug_command_requested("spawn_chest", {})
	assert_eq(app.world.catalysts.size(), 1, "Debug button drops CatalystChest in front of hero")

	# 3. Spawn N specific enemies (e.g. 7 bats)
	app._on_debug_command_requested("spawn_enemies", {"enemy_index": 1, "count": 7})
	var bat_count: int = 0
	for enemy: ShadowEnemy in app.world.enemies:
		if str(enemy.data.id) == "bat":
			bat_count += 1
	assert_eq(bat_count, 7, "Debug spawner creates exact requested count of selected enemy")

	# 4. Grant any skill / passive, max to Lv.5, then awaken, and replace slot 4 when full
	app._on_debug_command_requested("grant_skill", {"kind": "signature", "id": "sig_ying"})
	assert_eq(app.session.signature_rank, 2)
	app._on_debug_command_requested("max_skill", {"kind": "signature", "id": "sig_ying"})
	assert_eq(app.session.signature_rank, 5)
	assert_false(app.session.signature_awakened)
	app._on_debug_command_requested("max_skill", {"kind": "signature", "id": "sig_ying"})
	assert_true(app.session.signature_awakened, "Second max click awakens Lv.5 signature")

	for aid: String in ["beacon", "orbit", "star", "prism"]:
		app._on_debug_command_requested("grant_skill", {"kind": "art", "id": aid})
	assert_eq(app.session.arts.size(), 4)
	app._on_debug_command_requested("max_skill", {"kind": "art", "id": "pulse"})
	assert_true(app.session.arts.has("pulse"), "Granting a 5th active skill replaces slot 4 cleanly")
	assert_eq(app.session.arts["pulse"], 5)
	app._on_debug_command_requested("max_skill", {"kind": "art", "id": "pulse"})
	assert_true(app.session.awakened.has("pulse"))

	app._on_debug_command_requested("max_skill", {"kind": "wick", "id": "bottle"})
	assert_eq(app.session.rank("bottle"), 5)

	# 5. Instant level up opens upgrade screen
	var level_before: int = app.session.level
	app._on_debug_command_requested("level_up", {})
	assert_eq(app.session.level, level_before + 1)
	assert_eq(app.page, "upgrade")
	assert_true(get_tree().paused)
	app._on_command_requested("skip", "")
	assert_eq(app.page, "hud")
	app.world.stop()


func test_debug_dock_individual_skill_slot_disable_buttons_and_masks() -> void:
	var app: Node = add_scene("res://game/night/lantern_keeper.tscn")
	app.start_run(3103)
	app.world.set_physics_process(false)
	var dock: NightDebugDock = app.ui.debug_dock
	assert_eq(dock._disable_slot_buttons.size(), 5)
	assert_eq(dock._disable_slot_masks.size(), 5)
	var expected_labels: Array[String] = ["普", "1", "2", "3", "4"]
	for i: int in range(5):
		assert_eq(dock._disable_slot_buttons[i].text, expected_labels[i])
		assert_false(dock._disable_slot_buttons[i].button_pressed)
		assert_false(dock._disable_slot_masks[i].visible)
		assert_false(app.world.is_debug_slot_disabled(i))

	# Grant slot 1 = pulse, slot 2 = orbit; keep slot 0 = signature basic attack (sig_ying)
	app._on_debug_command_requested("grant_skill", {"kind": "art", "id": "pulse"})
	app._on_debug_command_requested("grant_skill", {"kind": "art", "id": "orbit"})
	app.world.fire(app.world.hero.position, Vector2.RIGHT, 10.0, 300.0, "firefly")
	app.world._fire_enemy_shot(app.world.hero.position + Vector2(300.0, 0.0), Vector2.LEFT, 5.0, 120.0)
	var enemy: ShadowEnemy = app.world.spawn_enemy(0, true)
	assert_not_null(enemy)
	enemy.hp = 500.0
	enemy.maximum_hp = 500.0
	var orbit_r: float = app.world._orbit_radius(app.world.effective_radius())
	enemy.position = app.world.hero.position + Vector2(orbit_r, 0.0)

	# 1. Click ONLY "普" (slot 0) -> disables basic attack, shows mask only on slot 0, clears sig shots,
	#    keeps enemy shot intact, and leaves slot 1/2 active.
	dock._disable_slot_buttons[0].pressed.emit()
	assert_true(app.world.is_debug_slot_disabled(0))
	assert_true(dock._disable_slot_buttons[0].button_pressed)
	assert_true(dock._disable_slot_masks[0].visible, "Slot 0 mask shows when disabled")
	assert_false(dock._disable_slot_masks[1].visible, "Slot 1 mask remains hidden")
	assert_false(dock._disable_slot_masks[2].visible, "Slot 2 mask remains hidden")
	var player_shots_left: int = 0
	var enemy_shots_left: int = 0
	for shot: GlimmerShot in app.world.shots:
		if shot.enemy_shot:
			enemy_shots_left += 1
		else:
			player_shots_left += 1
	assert_eq(player_shots_left, 0, "Disabling slot 0 clears active signature shots")
	assert_eq(enemy_shots_left, 1, "Enemy projectiles remain untouched")

	# Slot 1 (pulse) & slot 2 (orbit) still damage enemy while only slot 0 is disabled
	app.world._sig_cd_left = 0.0
	app.world.cooldowns["pulse"] = 0.0
	for _step: int in range(6):
		enemy.position = app.world.hero.position + Vector2(orbit_r, 0.0)
		app.world._physics_process(0.1)
	assert_true(enemy.hp < 500.0, "Unmasked slots 1 & 2 still deal damage when only 普 is disabled")
	for shot: GlimmerShot in app.world.shots:
		assert_true(shot.enemy_shot, "Disabled slot 0 (普) fires no basic attack shots")

	# 2. Now click "1" and "2" too -> all owned auto slots (普, 1, 2) disabled, zero damage dealt
	dock._disable_slot_buttons[1].pressed.emit()
	dock._disable_slot_buttons[2].pressed.emit()
	assert_true(app.world.is_debug_art_disabled("pulse"))
	assert_true(app.world.is_debug_art_disabled("orbit"))
	assert_true(dock._disable_slot_masks[1].visible)
	assert_true(dock._disable_slot_masks[2].visible)
	assert_false(dock._disable_slot_masks[3].visible)
	assert_false(dock._disable_slot_masks[4].visible)

	enemy.hp = 500.0
	app.world._sig_cd_left = 0.0
	app.world.cooldowns["pulse"] = 0.0
	for _step: int in range(20):
		enemy.position = app.world.hero.position + Vector2(orbit_r, 0.0)
		app.world._physics_process(0.1)
	assert_almost_eq(enemy.hp, 500.0, 0.01,
		"Disabling 普, 1, and 2 prevents all basic attack, pulse, and orbit damage")

	# 3. Click "2" again -> re-enables ONLY orbit (slot 2), hides mask on slot 2 only
	dock._disable_slot_buttons[2].pressed.emit()
	assert_false(app.world.is_debug_art_disabled("orbit"))
	assert_false(dock._disable_slot_masks[2].visible, "Re-enabled slot 2 hides disable mask")
	assert_true(dock._disable_slot_masks[0].visible, "Slot 0 stays disabled")
	assert_true(dock._disable_slot_masks[1].visible, "Slot 1 stays disabled")

	for _step: int in range(15):
		enemy.position = app.world.hero.position + Vector2(orbit_r, 0.0)
		app.world._physics_process(0.1)
	assert_true(enemy.hp < 500.0, "Re-enabling slot 2 immediately restores orbit damage")

	# 4. Toggle all (F4 shortcut) disables all 5 slots, second toggle restores all 5
	app._on_debug_command_requested("toggle_all_skill_slots", {})
	for i: int in range(5):
		assert_true(app.world.is_debug_slot_disabled(i))
		assert_true(dock._disable_slot_masks[i].visible)
	app._on_debug_command_requested("toggle_all_skill_slots", {})
	for i: int in range(5):
		assert_false(app.world.is_debug_slot_disabled(i))
		assert_false(dock._disable_slot_masks[i].visible)
	app.world.stop()
