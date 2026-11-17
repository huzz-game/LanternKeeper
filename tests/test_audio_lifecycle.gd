extends "res://tests/test_case.gd"
## Regression for WAV playback references surviving an immediate application quit.


func test_shutdown_stops_all_players_and_refuses_new_playback() -> void:
	var manager: Node = add_scene("res://autoloads/audio_manager.tscn")
	manager.call("play_sfx", &"flare", 0.0)
	manager.call("play_bgm", &"sanctuary")
	var start: int = Time.get_ticks_usec()
	var drained: bool = await manager.call("shutdown")
	assert_true(drained, "An audio mix must finish before normal shutdown")
	assert_lt(float(Time.get_ticks_usec() - start) / 1000000.0, 0.8)
	manager.call("play_sfx", &"hit", 0.0)
	manager.call("play_bgm", &"flowers")
	for child: Node in manager.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null:
			assert_false(player.playing)
			assert_null(player.stream)
	assert_true(bool(manager.get("_shutdown_complete")))


func test_shutdown_is_idempotent_and_clamps_wait_budget() -> void:
	var manager: Node = add_scene("res://autoloads/audio_manager.tscn")
	var start: int = Time.get_ticks_usec()
	var first: bool = await manager.call("shutdown", -100.0)
	assert_lt(float(Time.get_ticks_usec() - start) / 1000000.0, 0.8)
	start = Time.get_ticks_usec()
	var second: bool = await manager.call("shutdown")
	assert_eq(second, first)
	assert_lt(float(Time.get_ticks_usec() - start) / 1000000.0, 0.1)
	assert_true(bool(manager.get("_shutdown_complete")))
