extends "res://tests/test_case.gd"

const DATA: Script = preload("res://ui/run_end/reference_result/result_data.gd")


func test_real_statistics_and_save_states() -> void:
	var result: Dictionary = DATA.snapshot({"elapsed": 390.0, "bloom_ratio": 0.713,
		"kills": 512, "reward": 32, "victory": true, "saved": true})
	assert_eq(result.time_text, "06:30")
	assert_eq(result.bloom_text, "71%")
	assert_eq(result.kills_text, "512")
	assert_eq(result.reward_text, "32")
	assert_eq(result.save_status, "已存档")
	assert_false(result.show_discard)
	result = DATA.snapshot({"saved": false, "save_error": "磁盘只读",
		"can_discard_unsaved": true})
	assert_eq(result.save_status, "尚未保存：磁盘只读")
	assert_true(result.show_discard)
	result = DATA.snapshot({"can_revive": true, "can_discard_unsaved": true})
	assert_eq(result.save_status, "结束本局后领取")
	assert_false(result.show_discard)


func test_equipment_keeps_identity_and_recipe_without_mutating_source() -> void:
	var source: Dictionary = {"arts": [{"id": "firefly", "rank": 5,
		"awakened": true, "recipe_id": "bottle", "recipe_name": "聚萤瓶",
		"recipe_description": "配方真实说明"}], "wicks": [{"id": "bottle", "rank": 3}]}
	var before: Dictionary = source.duplicate(true)
	var result: Dictionary = DATA.snapshot(source)
	assert_eq(result.arts.size(), 4)
	assert_eq(result.wicks.size(), 4)
	assert_eq(result.arts[0].id, "firefly")
	assert_eq(result.arts[0].recipe_id, "bottle")
	assert_eq(result.arts[0].recipe_description, "配方真实说明")
	assert_true(result.arts[0].awakened)
	assert_eq(result.wicks[0].kind, "wick")
	assert_eq(result.arts[1].id, "")
	result.arts[0].rank = 1
	assert_eq(source, before)


func test_progress_requires_real_complete_finite_snapshot() -> void:
	var cells: PackedFloat32Array = PackedFloat32Array([0.0, 0.3, 1.0, 0.8])
	var source: Dictionary = {"progress": cells}
	assert_true(DATA.has_valid_progress(source, 4))
	assert_false(DATA.has_valid_progress(source, 4096))
	assert_false(DATA.has_valid_progress({}, 4096))
	assert_false(DATA.has_valid_progress({"progress": [0.0, 0.3, 1.0, 0.8]}, 4))
	var result: Dictionary = DATA.snapshot(source)
	result.progress[0] = 1.0
	assert_eq(source.progress[0], 0.0)
	assert_false(DATA.has_valid_progress({"progress": PackedFloat32Array([NAN])}, 1))
	assert_false(DATA.has_valid_progress({"progress": PackedFloat32Array([1.1])}, 1))
	assert_false(DATA.has_valid_progress({"progress": PackedFloat32Array()}, 0))
