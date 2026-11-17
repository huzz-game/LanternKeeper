extends "res://tests/test_case.gd"
## The render mask must follow public growth edits, delayed growth and field resets.


func _field(width: int = 4) -> BloomField:
	var field: BloomField = add_scene("res://game/bloom/bloom_field.tscn") as BloomField
	field.set_process(false)
	field.grid_width = width
	field.reset()
	return field


func _assert_mask_matches_growth(field: BloomField) -> void:
	assert_eq(field._mask.get_format(), Image.FORMAT_RF)
	assert_eq(field._mask.get_data(), field.visual_growth.to_byte_array())


func test_direct_growth_edits_sync_even_before_delayed_growth_is_due() -> void:
	var field: BloomField = _field()
	field.bloom_due.fill(100.0)
	field.visual_growth[1] = 0.37
	field.visual_growth[14] = 1.0
	field.tick(0.0)
	_assert_mask_matches_growth(field)
	assert_eq(field.flower_count, 0)
	assert_eq(field._clock, 0.0)
	field.visual_growth[1] = 0.0
	field.tick(0.0)
	_assert_mask_matches_growth(field)
	field.tick(0.0)
	_assert_mask_matches_growth(field)


func test_replaced_growth_array_and_resized_reset_keep_mask_in_sync() -> void:
	var field: BloomField = _field()
	var replacement: PackedFloat32Array = PackedFloat32Array()
	replacement.resize(16)
	for index: int in range(replacement.size()):
		replacement[index] = float(index) / 15.0
	field.visual_growth = replacement
	field.tick(0.0)
	_assert_mask_matches_growth(field)
	field.cave = true
	field.grid_width = 7
	field.reset()
	_assert_mask_matches_growth(field)
	assert_eq(field._mask.get_width(), 7)
	field.visual_growth[48] = 0.63
	field.tick(0.0)
	_assert_mask_matches_growth(field)
	field.cave = false
	field.reset()
	_assert_mask_matches_growth(field)


func test_growth_and_decay_flush_exact_float_mask_values() -> void:
	var field: BloomField = _field()
	field.progress[5] = 0.65
	field.freshness[5] = 0.0
	field.bloom_due[5] = 0.35
	for step: int in range(50):
		field.tick(0.1)
		_assert_mask_matches_growth(field)
		if step < 3:
			assert_eq(field.visual_growth[5], 0.0)
	assert_lt(field.progress[5], 0.65)
	assert_gt(field.progress[5], 0.0)
