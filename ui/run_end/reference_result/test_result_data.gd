extends "res://tests/test_case.gd"

const DATA: Script = preload("res://ui/run_end/reference_result/result_data.gd")


func test_real_statistics_and_save_states() -> void:
	var result: Dictionary = DATA.snapshot({"elapsed": 390.0, "total_damage": 486200.0,
		"kills": 3158, "reward": 269, "damage_taken": 184.0, "total_healed": 640.0,
		"shield_absorbed": 920.0, "victory": true, "saved": true})
	assert_eq(result.time_text, "06:30")
	assert_eq(result.kills_text, "3,158")
	assert_eq(result.damage_text, "486.2K")
	assert_eq(result.reward_text, "+269")
	assert_eq(result.taken_text, "184")
	assert_eq(result.healed_text, "640")
	assert_eq(result.shield_text, "920")
	assert_eq(result.save_status, "已存档")
	assert_false(result.show_discard)
	result = DATA.snapshot({"saved": false, "save_error": "磁盘只读",
		"can_discard_unsaved": true})
	assert_eq(result.save_status, "尚未保存：磁盘只读")
	assert_true(result.show_discard)
	result = DATA.snapshot({"can_revive": true, "can_discard_unsaved": true})
	assert_eq(result.save_status, "结束本局后领取")
	assert_false(result.show_discard)


func test_equipment_keeps_identity_signature_wicks_and_traits_without_mutating_source() -> void:
	var source: Dictionary = {
		"signature": {"id": "sig_ying", "rank": 5, "awakened": true, "name": "万萤归宗"},
		"arts": [{"id": "firefly", "rank": 5, "awakened": true, "recipe_id": "bottle",
			"recipe_name": "聚萤瓶", "recipe_description": "配方真实说明"}],
		"wicks": [{"id": "burn", "rank": 3}],
		"traits": [{"id": "agile", "rank": 2, "name": "疾风羽"}],
	}
	var before: Dictionary = source.duplicate(true)
	var result: Dictionary = DATA.snapshot(source)
	assert_eq(result.signature.id, "sig_ying")
	assert_eq(result.signature.kind, "signature")
	assert_eq(result.arts.size(), 4)
	assert_eq(result.wicks.size(), 1)
	assert_eq(result.traits.size(), 1)
	assert_eq(result.arts[0].id, "firefly")
	assert_eq(result.arts[0].recipe_id, "bottle")
	assert_eq(result.arts[0].recipe_description, "配方真实说明")
	assert_true(result.arts[0].awakened)
	assert_eq(result.wicks[0].kind, "wick")
	assert_eq(result.traits[0].kind, "trait")
	assert_eq(result.arts[1].id, "")
	result.arts[0].rank = 1
	assert_eq(source, before)
