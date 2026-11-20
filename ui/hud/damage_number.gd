class_name DamageNumber
extends Node2D
## 局内伤害飘字节点：对象池零分配复用，区分暗处/光照/暴击色彩、横向微散射与弹性缩放。

const LIFETIME_SEC: float = 0.52
const RISE_SPEED: float = 54.0

var _pool: ObjectPool = null
var _elapsed: float = 0.0
var _active: bool = false
var _peak_scale: float = 1.15
var _drift_x: float = 0.0

@onready var _value_label: Label = $ValueLabel


func _ready() -> void:
	set_process(false)


func setup(
		world_pos: Vector2,
		damage: int,
		is_lit: bool,
		is_overdrive: bool = false,
		pool: ObjectPool = null,
		jitter_x: float = 0.0
) -> void:
	_pool = pool
	global_position = world_pos + Vector2(jitter_x, -22.0)
	_drift_x = jitter_x * 1.4
	_elapsed = 0.0
	_active = true
	var is_heavy: bool = is_overdrive or damage >= 45
	_peak_scale = 1.52 if is_overdrive else (1.34 if is_heavy else (1.16 if is_lit else 1.0))
	scale = Vector2.ONE * (_peak_scale * 0.72)
	modulate.a = 1.0
	if _value_label != null:
		_value_label.text = "%d!" % damage if is_overdrive else str(damage)
		if is_overdrive:
			_value_label.modulate = Color(1.0, 0.52, 0.18, 1.0)
		elif is_heavy:
			_value_label.modulate = Color(1.0, 0.76, 0.28, 1.0)
		elif is_lit:
			_value_label.modulate = Color(1.0, 0.95, 0.74, 1.0)
		else:
			_value_label.modulate = Color(0.74, 0.80, 0.94, 0.94)
	set_process(true)


func setup_tag(
		world_pos: Vector2,
		tag_text: String,
		tint: Color,
		pool: ObjectPool = null,
		jitter_x: float = 0.0
) -> void:
	_pool = pool
	global_position = world_pos + Vector2(jitter_x, -26.0)
	_drift_x = jitter_x * 1.1
	_elapsed = 0.0
	_active = true
	_peak_scale = 1.05
	scale = Vector2.ONE * 0.78
	modulate.a = 1.0
	if _value_label != null:
		_value_label.text = tag_text
		_value_label.modulate = tint
	set_process(true)


func _process(delta: float) -> void:
	if not _active:
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
	_elapsed += real_dt
	var progress: float = clampf(_elapsed / LIFETIME_SEC, 0.0, 1.0)
	global_position.y -= RISE_SPEED * (1.0 - progress * 0.55) * real_dt
	global_position.x += _drift_x * (1.0 - progress) * real_dt
	if _elapsed < 0.08:
		var pop_t: float = _elapsed / 0.08
		scale = Vector2.ONE * lerpf(_peak_scale * 0.72, _peak_scale, pop_t)
	else:
		var settle_t: float = clampf((_elapsed - 0.08) / 0.14, 0.0, 1.0)
		scale = Vector2.ONE * lerpf(_peak_scale, 1.0, settle_t)
	if _elapsed >= LIFETIME_SEC * 0.58:
		var fade_t: float = clampf(
			(_elapsed - LIFETIME_SEC * 0.58) / (LIFETIME_SEC * 0.42),
			0.0,
			1.0
		)
		modulate.a = 1.0 - fade_t
	if _elapsed >= LIFETIME_SEC:
		_finish()


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	_active = false
	set_process(false)


func _finish() -> void:
	_active = false
	set_process(false)
	if _pool != null and is_instance_valid(_pool):
		_pool.release(self)
		return
	queue_free()
