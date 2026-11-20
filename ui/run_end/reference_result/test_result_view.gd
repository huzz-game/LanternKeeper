extends "res://tests/test_case.gd"

const SCENE: String = "res://ui/run_end/reference_result/reference_result.tscn"


func test_states_intents_and_no_redundant_saved_text() -> void:
	var view: Control = add_scene(SCENE) as Control
	watch_signals(view)
	view.call("fill", {"saved": true, "victory": true, "elapsed": 65.0,
		"kills": 120, "total_damage": 24500.0, "reward": 48})
	assert_eq((view.get_node("%Title") as Label).text, "黎明降临")
	assert_eq((view.get_node("%TimeValue") as Label).text, "01:05")
	assert_eq((view.get_node("%DamageValue") as Label).text, "24.5K")
	assert_eq((view.get_node("%RewardValue") as Label).text, "+48")
	assert_false((view.get_node("%Revive") as Button).visible)
	assert_false((view.get_node("%Discard") as Button).visible)
	# 信息克制规范：正常保存不显示“本局奖励已保存”冗余文案
	assert_false((view.get_node("%Status") as RichTextLabel).visible)
	assert_eq((view.get_node("%Status") as RichTextLabel).text, "")
	(view.get_node("%Retry") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["retry"])
	view.call("fill", {"can_revive": true, "can_discard_unsaved": true})
	assert_true((view.get_node("%Revive") as Button).visible)
	assert_false((view.get_node("%Discard") as Button).visible)
	assert_true((view.get_node("%Status") as RichTextLabel).visible)
	assert_string_contains((view.get_node("%Status") as RichTextLabel).text, "结束本局后领取")
	(view.get_node("%Revive") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["revive"])
	var error_text: String = "存储空间不足，请清理磁盘后重试。".repeat(12)
	view.call("fill", {"save_error": error_text, "can_discard_unsaved": true})
	assert_true((view.get_node("%Discard") as Button).visible)
	assert_false((view.get_node("%Revive") as Button).visible)
	var status: RichTextLabel = view.get_node("%Status") as RichTextLabel
	assert_true(status.visible)
	assert_string_contains(status.text, error_text)
	assert_true(status.scroll_active)
	(view.get_node("%Discard") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["discard_unsaved"])
	(view.get_node("%Return") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["return"])
	assert_eq(view.call("get_action_control", "return"), view.get_node("%Return"))
	assert_null(view.call("get_action_control", "unknown"))


func test_combat_report_and_build_slots_render_cleanly() -> void:
	var view: Control = add_scene(SCENE) as Control
	var data: Dictionary = {
		"saved": true,
		"victory": true,
		"total_damage": 120000.0,
		"damage_taken": 92.0,
		"total_healed": 310.0,
		"shield_absorbed": 450.0,
		"damage_breakdown": [
			{"id": "sig_ying", "name": "万萤归宗", "damage": 80000.0, "ratio": 0.667},
			{"id": "beacon", "name": "天罗星阵", "damage": 40000.0, "ratio": 0.333},
		],
		"signature": {"id": "sig_ying", "name": "万萤归宗", "rank": 5, "awakened": true},
		"arts": [
			{"id": "firefly", "name": "萤河", "rank": 5, "awakened": true},
			{"id": "beacon", "name": "天罗星阵", "rank": 5, "awakened": true},
		],
		"wicks": [{"id": "split", "name": "分火棱镜", "rank": 4}],
		"traits": [
			{"id": "bottle", "name": "聚萤瓶", "rank": 3},
			{"id": "agile", "name": "疾风羽", "rank": 2},
		],
	}
	view.call("fill", data)
	assert_eq((view.get_node("%TakenValue") as Label).text, "92")
	assert_eq((view.get_node("%HealedValue") as Label).text, "310")
	assert_eq((view.get_node("%ShieldValue") as Label).text, "450")
	assert_false((view.get_node("%DamageEmpty") as Label).visible)
	assert_eq((view.get_node("%DamageList") as VBoxContainer).get_child_count(), 2)
	assert_eq(view.get_node("%SigSlot").call("get_item_data")["id"], "sig_ying")
	assert_eq(view.get_node("%ArtOne").call("get_item_data")["rank"], 5)
	assert_true((view.get_node("%ArtOne/AwakenedCrest") as TextureRect).visible)
	assert_true((view.get_node("%ArtOne/AwakenedGlow") as Panel).visible)
	# 1 acquired wick + 2 acquired traits = 3 real tiles (no empty placeholders!)
	assert_eq((view.get_node("%PassiveGrid") as GridContainer).get_child_count(), 3)
	assert_false((view.get_node("%PassiveEmpty") as Label).visible)


func test_cancel_never_chooses_a_result_flow() -> void:
	var view: Control = add_scene(SCENE) as Control
	view.call("fill", {"can_revive": true, "saved": false})
	watch_signals(view)
	await wait_frames(2)
	send_key(KEY_ESCAPE)
	await wait_frames(2)
	send_key(KEY_ESCAPE, false)
	assert_signal_emit_count(view, "action_requested", 0)
	assert_true(view.visible)
	assert_false(view.call("get_result_data")["saved"])


func test_title_subset_covers_actual_states_and_body_keeps_sans() -> void:
	var view: Control = add_scene(SCENE) as Control
	var title: Label = view.get_node("%Title") as Label
	var title_font: FontVariation = title.get_theme_font("font") as FontVariation
	if not assert_not_null(title_font):
		return
	assert_eq(title_font.base_font.resource_path,
		"res://ui/run_end/reference_result/fonts/result_title_serif.ttf")
	var body_font: Font = (view.get_node("%TimeValue") as Label).get_theme_font("font")
	assert_eq(body_font, load("res://ui/theme/night_font.tres"))
	for data: Dictionary in [{"victory": true, "saved": true}, {"victory": false, "can_revive": true}]:
		view.call("fill", data)
		for index: int in range(title.text.length()):
			assert_true(title_font.base_font.has_char(title.text.unicode_at(index)),
				"Title subset lacks character: " + title.text[index])
