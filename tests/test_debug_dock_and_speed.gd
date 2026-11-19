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
