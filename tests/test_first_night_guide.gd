extends "res://tests/test_case.gd"
## First-night guidance follows actual achievements without changing game rules.

const GUIDE: GDScript = preload("res://core/data/first_night_guide.gd")


func test_stages_require_real_metrics_and_complete_once() -> void:
	var guide: RefCounted = GUIDE.new()
	watch_signals(guide)
	assert_false(guide.start().is_empty())
	assert_eq(guide.stage, GUIDE.Stage.MOVE_AND_BLOOM)
	guide.update(3.0, {"flowers_opened": 20})
	assert_eq(guide.stage, GUIDE.Stage.MOVE_AND_BLOOM)
	guide.update(0.1, {"distance_moved": 10.0})
	assert_eq(guide.stage, GUIDE.Stage.COLLECT_AND_LEVEL)
	guide.update(3.0, {"level": 1, "loops": 0})
	assert_eq(guide.stage, GUIDE.Stage.COLLECT_AND_LEVEL)
	guide.update(0.1, {"level": 2})
	assert_eq(guide.stage, GUIDE.Stage.CLOSE_LOOP)
	guide.update(3.0, {"loops": 0})
	assert_eq(guide.stage, GUIDE.Stage.CLOSE_LOOP)
	guide.update(0.1, {"loops": 1})
	assert_eq(guide.stage, GUIDE.Stage.LOOP_SUCCEEDED)
	guide.update(2.9, {})
	assert_eq(guide.stage, GUIDE.Stage.LOOP_SUCCEEDED)
	guide.update(0.2, {})
	assert_eq(guide.stage, GUIDE.Stage.USE_ACTIVE)
	guide.update(3.0, {"active_uses": 1})
	assert_eq(guide.stage, GUIDE.Stage.COMPLETED)
	assert_false(guide.is_active())
	assert_signal_emit_count(guide, "guide_completed", 1)
	assert_eq(guide.update(120.0, {"active_uses": 5}), "")
	guide.skip()
	assert_signal_emit_count(guide, "guide_completed", 1)
	assert_signal_not_emitted(guide, "guide_skipped")


func test_skip_and_disabled_mode_are_quiet_and_do_not_complete() -> void:
	var guide: RefCounted = GUIDE.new()
	watch_signals(guide)
	assert_eq(guide.start(false), "")
	assert_eq(guide.update(100.0, _all_metrics()), "")
	guide.skip()
	assert_signal_not_emitted(guide, "notice_posted")
	assert_signal_not_emitted(guide, "guide_completed")
	assert_signal_not_emitted(guide, "guide_skipped")
	guide.start()
	guide.skip()
	guide.skip()
	assert_eq(guide.stage, GUIDE.Stage.SKIPPED)
	assert_eq(guide.update(100.0, _all_metrics()), "")
	assert_signal_emit_count(guide, "guide_skipped", 1)
	assert_signal_not_emitted(guide, "guide_completed")


func test_reminders_are_bounded_and_pause_does_not_advance_time() -> void:
	var guide: RefCounted = GUIDE.new()
	watch_signals(guide)
	guide.start()
	assert_eq(guide.update(60.0, {"running": false}), "")
	assert_signal_emit_count(guide, "notice_posted", 1)
	assert_eq(guide.update(17.0, {}), "")
	assert_false(guide.update(1.0, {}).is_empty())
	for index: int in range(100):
		assert_eq(guide.update(60.0, {}), "")
	assert_signal_emit_count(guide, "notice_posted", 2)
	assert_eq(guide.stage, GUIDE.Stage.MOVE_AND_BLOOM)
	assert_signal_not_emitted(guide, "guide_completed")


func test_earlier_active_cast_does_not_skip_final_practice() -> void:
	var guide: RefCounted = GUIDE.new()
	guide.start()
	var metrics: Dictionary = _all_metrics()
	for index: int in range(4):
		guide.update(3.0, metrics)
	assert_eq(guide.stage, GUIDE.Stage.USE_ACTIVE)
	guide.update(3.0, metrics)
	assert_eq(guide.stage, GUIDE.Stage.USE_ACTIVE)
	metrics.active_uses = 2
	assert_false(guide.update(0.1, metrics).is_empty())
	assert_eq(guide.stage, GUIDE.Stage.COMPLETED)
	guide.start()
	guide.update(3.0, {})
	assert_eq(guide.stage, GUIDE.Stage.MOVE_AND_BLOOM)
	assert_true(guide.is_active())


func test_large_updates_keep_each_step_visible_and_do_not_mutate_metrics() -> void:
	var guide: RefCounted = GUIDE.new()
	guide.start()
	var metrics: Dictionary = _all_metrics()
	var before: Dictionary = metrics.duplicate(true)
	guide.update(1000.0, metrics)
	assert_eq(guide.stage, GUIDE.Stage.COLLECT_AND_LEVEL)
	assert_eq(guide.update(0.0, metrics), "")
	assert_eq(guide.stage, GUIDE.Stage.COLLECT_AND_LEVEL)
	assert_eq(metrics, before)
	guide.update(1000.0, {"running": false, "level": 2})
	assert_eq(guide.stage, GUIDE.Stage.COLLECT_AND_LEVEL)


func _all_metrics() -> Dictionary:
	return {"distance_moved": 100.0, "flowers_opened": 30,
		"level": 2, "loops": 1, "active_uses": 1}
