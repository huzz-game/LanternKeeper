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
	await _capture("actual_choices", "Seeded real choices with actual model-derived metrics")
	_check_cards()
	var model: NightSession = _app.session
	model.arts = {"firefly": 5}
	model.wicks = {"bottle": 1}
	_app.call("_on_choices_requested")
	await _capture("awaken_fixture", "Controlled prerequisite fixture; real guaranteed awaken choice")
	_check_cards()
	var choices: Array[Dictionary] = [
		{"id": "wide", "kind": "lens", "name": "散光镜", "description": "光域扩大，亮度降低"},
		{"id": "focus", "kind": "lens", "name": "聚光镜", "description": "光域缩小，亮度提升"},
		{"id": "heal", "kind": "restore", "name": "暖光", "description": "回复生命与灯火"}]
	_app.session.health = 93.0
	_app.session.fuel = 89.0
	for choice: Dictionary in choices:
		choice.effect = NightUpgradePreview.build(_app.session, choice)
	_app.ui.present_choices(choices, 1)
	await _capture("lens_restore_fixture", "Controlled lens and capped restore view; no grants")
	_check_cards()
	var file: FileAccess = FileAccess.open(_output + "/manifest.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"captures": _captures, "card_bounds_passed": true}, "\t"))
	file.close()
	await _app.call("_request_quit")


func _check_cards() -> void:
	var cards: Control = _app.ui.get_node("Upgrade/Cards") as Control
	for node: Node in cards.get_children():
		var card: Control = node as Control
		if not card.is_visible_in_tree():
			continue
		var effect: Control = card.get_node("Details/Effect") as Control
		var value: Label = effect.get_node("Margin/Row/Value") as Label
		assert(card.get_global_rect().encloses(effect.get_global_rect()))
		assert(effect.get_global_rect().encloses(value.get_global_rect()))
		assert(not card.get_node("Details/Description").visible)
