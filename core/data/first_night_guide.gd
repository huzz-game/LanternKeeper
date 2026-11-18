extends RefCounted
## Optional first-night guidance. The controller supplies cumulative run metrics:
## distance_moved, flowers_opened, level, loops, active_uses, and running (bool).
## active_uses counts successful casts, never button presses or held cooldown time.
## Call start() for a new run; update() only advances while running is true.
## Use either returned notice text OR notice_posted, not both, to present a message.
## No save/input/tree access: only the controller persists completed/skipped preference
## in Settings' ConfigFile. Never serialize this model into the permanent profile.

signal stage_changed(stage: int)
signal notice_posted(text: String)
signal guide_completed
signal guide_skipped

enum Stage {
	DISABLED,
	MOVE_AND_BLOOM,
	COLLECT_AND_LEVEL,
	CLOSE_LOOP,
	LOOP_SUCCEEDED,
	USE_ACTIVE,
	COMPLETED,
	SKIPPED,
}

const MIN_NOTICE_SECONDS: float = 3.0
const REMINDER_SECONDS: float = 18.0

var stage: Stage = Stage.DISABLED
var _stage_seconds: float = 0.0
var _reminded: bool = false
var _distance_moved: float = 0.0
var _flowers_opened: int = 0
var _level: int = 1
var _loops: int = 0
var _active_uses: int = 0
var _active_baseline: int = 0


func start(enabled: bool = true) -> String:
	_stage_seconds = 0.0
	_reminded = false
	_distance_moved = 0.0
	_flowers_opened = 0
	_level = 1
	_loops = 0
	_active_uses = 0
	_active_baseline = 0
	return _enter(Stage.MOVE_AND_BLOOM if enabled else Stage.DISABLED)


func update(delta: float, metrics: Dictionary) -> String:
	if not is_active() or not bool(metrics.get("running", true)):
		return ""
	_stage_seconds += maxf(0.0, delta)
	_distance_moved = maxf(_distance_moved, float(metrics.get("distance_moved", 0.0)))
	_flowers_opened = maxi(_flowers_opened, int(metrics.get("flowers_opened", 0)))
	_level = maxi(_level, int(metrics.get("level", 1)))
	_loops = maxi(_loops, int(metrics.get("loops", 0)))
	_active_uses = maxi(_active_uses, int(metrics.get("active_uses", 0)))
	if _stage_seconds >= MIN_NOTICE_SECONDS:
		match stage:
			Stage.MOVE_AND_BLOOM:
				if _distance_moved > 0.0 and _flowers_opened > 0:
					return _enter(Stage.COLLECT_AND_LEVEL)
			Stage.COLLECT_AND_LEVEL:
				if _level >= 2:
					return _enter(Stage.CLOSE_LOOP)
			Stage.CLOSE_LOOP:
				if _loops > 0:
					_active_baseline = _active_uses
					return _enter(Stage.LOOP_SUCCEEDED)
			Stage.LOOP_SUCCEEDED:
				return _enter(Stage.USE_ACTIVE)
			Stage.USE_ACTIVE:
				if _active_uses > _active_baseline:
					var message: String = _enter(Stage.COMPLETED)
					guide_completed.emit()
					return message
	if _stage_seconds >= REMINDER_SECONDS and not _reminded:
		_reminded = true
		return _post(_message(true))
	return ""


func skip() -> void:
	if not is_active():
		return
	_enter(Stage.SKIPPED)
	guide_skipped.emit()


func is_active() -> bool:
	return stage >= Stage.MOVE_AND_BLOOM and stage <= Stage.USE_ACTIVE


func _enter(next_stage: Stage) -> String:
	stage = next_stage
	_stage_seconds = 0.0
	_reminded = false
	stage_changed.emit(stage)
	return _post(_message(false))


func _post(message: String) -> String:
	if not message.is_empty():
		notice_posted.emit(message)
	return message


func _message(reminder: bool) -> String:
	match stage:
		Stage.MOVE_AND_BLOOM:
			return "移动提灯照亮暗夜，自动锁定影团" if not reminder else "在光域内击败影团可掉落萤火"
		Stage.COLLECT_AND_LEVEL:
			return "靠近萤火自动收集，升到 2 级选择强化" if not reminder else "收集萤火与残核提升等级"
		Stage.CLOSE_LOOP:
			return "装备《灯桩结界》可自动投射定位桩连线成圈" if not reminder \
				else "落满定位桩即可自动闭合结界，引爆残核并震碎护盾"
		Stage.LOOP_SUCCEEDED:
			return "结界成圈成功！净化暗影、震碎护盾并回复灯火"
		Stage.USE_ACTIVE:
			return "试试角色主动技，释放后会消耗灯火并进入冷却" if not reminder \
				else "灯火充足且冷却结束时，按下主动技突围"
		Stage.COMPLETED:
			return "你已经掌握守灯要领 · 击败夜魇迎来黎明"
	return ""
