extends "res://tests/test_case.gd"

const SCENE: String = "res://ui/level_up/reference_upgrade/reference_upgrade.tscn"


func test_real_data_and_intent_are_bound_to_visible_card_index() -> void:
	var view: Control = add_scene(SCENE) as Control
	var cards: Array[Dictionary] = [
		{"id": "beacon", "name": "灯桩结界", "description": "极简说明", "level": 3,
			"kind": "art", "tags": ["link", "pull"],
			"effect": {"primary": {"label": "威力", "before": 32.0, "after": 54.4},
				"secondary": {"label": "定位桩数", "before": 3.0, "after": 4.0}}},
		{"id": "orbit", "name": "日轮", "description": "真实觉醒", "kind": "awaken",
			"effect": {"primary": {"label": "威力", "before": 31.2, "after": 56.16},
				"secondary": {"label": "间隔", "before": 0.8, "after": 0.12, "unit": "秒"}}},
	]
	view.fill(cards, 2)
	assert_eq(view.get_node("Cards/First/Name").text, "灯桩结界")
	assert_true(view.get_node("Cards/First/Details/Description").visible)
	assert_eq(view.get_node("Cards/First/Details/Description").text, "极简说明")
	assert_false(view.get_node("Cards/First/Details/Recipe").visible)
	assert_false(view.get_node("Cards/First/Details/RecipeBadge").visible)
	assert_true(view.get_node("Cards/First/TopTags").visible)
	assert_eq(view.get_node("Cards/First/TopTags/TagOne").texture, NightIcons.tag_texture("link"))
	assert_eq(view.get_node("Cards/First/TopTags/TagTwo").texture, NightIcons.tag_texture("pull"))
	assert_eq(view.get_node("Cards/First/Details/Effect/Margin/Row/Value").text,
		"威力 32→54.4\n定位桩数 3→4")
	assert_eq(view.get_node("Cards/First/Details/Level").rank, 3)
	assert_eq(view.get_node("Cards/First/Details/Level/Three").texture,
		ReferenceUpgradeRank.FILLED)
	assert_eq(view.get_node("Cards/First/Details/Level/Four").texture,
		ReferenceUpgradeRank.EMPTY)
	assert_string_contains(view.get_node("Cards/First").tooltip_text, "等级 3")
	assert_string_contains(view.get_node("Cards/First").accessibility_name, "等级 3")
	assert_eq(view.get_node("Cards/Second/Details/Level").rank, 5)
	assert_eq(view.get_node("Cards/Second/Details/Level/Five").texture,
		ReferenceUpgradeRank.FILLED)
	assert_eq(view.get_node("Cards/Second/Details/Effect/Margin/Row/Value").text,
		"威力 31.2→56.2\n间隔 0.8→0.12秒")
	assert_not_null(view.get_node("Cards/First/Icon").texture)
	assert_true(view.get_node("Cards/Second/Badge").visible)
	assert_false(view.get_node("Cards/Third").visible)
	assert_true(view.get_node("Cards/First").has_focus())
	assert_eq(view.get_node("Footer/Reroll/Count").text, "2")
	watch_signals(view)
	view.get_node("Cards/Second").pressed.emit()
	view.get_node("Cards/First").pressed.emit()
	assert_signal_emitted_with(view, "command_requested", ["upgrade", "1"])
	assert_signal_emit_count(view, "command_requested", 1)
	view.fill(cards, 2)
	view.get_node("Footer/Reroll").pressed.emit()
	assert_signal_emitted_with(view, "command_requested", ["reroll", ""])
	assert_signal_emit_count(view, "command_requested", 2)


func test_zero_rerolls_skip_hidden_view_and_unavailable_card() -> void:
	var view: Control = add_scene(SCENE) as Control
	var cards: Array[Dictionary] = [{"id": "pull", "name": "引力灯芯", "available": false}]
	view.fill(cards, 0)
	watch_signals(view)
	assert_true(view.get_node("Footer/Reroll").disabled)
	assert_true(view.get_node("Footer/Skip").has_focus())
	view.get_node("Footer/Reroll").pressed.emit()
	view.get_node("Cards/First").pressed.emit()
	assert_signal_emit_count(view, "command_requested", 0)
	view.hide()
	view.get_node("Footer/Skip").pressed.emit()
	assert_signal_emit_count(view, "command_requested", 0)
	view.show()
	view.get_node("Footer/Skip").pressed.emit()
	assert_signal_emitted_with(view, "command_requested", ["skip", ""])
	view.get_node("Footer/Skip").pressed.emit()
	assert_signal_emit_count(view, "command_requested", 1)


func test_fill_does_not_pause_game_or_mutate_payload() -> void:
	var view: Control = add_scene(SCENE) as Control
	var cards: Array[Dictionary] = [{"id": "pull", "name": "引力灯芯",
		"kind": "wick", "tags": ["pull", "link"]}]
	var before: Array[Dictionary] = cards.duplicate(true)
	view.fill(cards, -1)
	assert_eq(cards, before)
	assert_false(get_tree().paused)
	assert_eq(view.process_mode, Node.PROCESS_MODE_ALWAYS)
	assert_eq(view.get_node("Footer/Reroll/Count").text, "0")
	assert_true(view.get_node("Cards/First/Frame").texture.resource_path.ends_with("jade.tres"))
	assert_false(view.get_node("Cards/First/Details/Level").visible,
		"Synergy passive prism cards do not display 5-pip weapon bars")
	var art_cards: Array[Dictionary] = [{"id": "beacon", "name": "灯桩结界", "kind": "art"}]
	view.fill(art_cards, 0)
	assert_true(view.get_node("Cards/First/Frame").texture.resource_path.ends_with("amber.tres"))
	assert_true(view.get_node("Cards/First/Details/Level").visible)
	var restore: Array[Dictionary] = [{"id": "heal", "name": "暖光", "kind": "restore"}]
	view.fill(restore, 0)
	assert_eq(view.get_node("Cards/First/Icon").texture, NightIcons.texture_for("hearth"))
