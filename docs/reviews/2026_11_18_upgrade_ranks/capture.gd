extends "res://tools/capture_ui_suite.gd"


func _run() -> void:
	var scene: PackedScene = load(str(ProjectSettings.get_setting("application/run/main_scene")))
	_app = scene.instantiate()
	root.add_child(_app)
	_app.pause_on_focus_loss = false
	_app.call("start_run", 1117)
	for frame: int in range(12):
		await physics_frame
	_app.session.pending_levels = 1
	_app.call("_on_choices_requested")
	await _capture("actual_choices", "Actual seeded RNG upgrade choices; not a natural level-up")
	var fixtures: Array[Dictionary] = [
		{"id": "firefly", "name": "萤弹", "kind": "art", "level": 1,
			"description": "追踪最近影团，逐级增加萤弹", "recipe": "觉醒搭配 · 聚萤瓶"},
		{"id": "long_wick", "name": "长明芯", "kind": "wick", "level": 3,
			"description": "受控等级展示", "recipe": ""},
		{"id": "firefly", "name": "萤河", "kind": "awaken", "level": 5,
			"description": "受控觉醒展示", "recipe": ""}]
	_app.ui.present_choices(fixtures, 1)
	await _capture("rank_fixtures", "Controlled rank 1, rank 3 and awakened views; no gameplay grants")
	var file: FileAccess = FileAccess.open(_output + "/manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"captures": _captures}, "\t"))
	file.close()
	await _app.call("_request_quit")
