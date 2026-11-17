class_name DamageNumber
extends Node2D
## 局内伤害飘字节点：支持对象池零分配复用，按暗处减伤/光照易伤/燃灯暴击区分色彩与弹跳缩放。

const LIFETIME_SEC: float = 0.48
const RISE_SPEED: float = 42.0

var _pool: ObjectPool = null
var _elapsed: float = 0.0
var _active: bool = false
var _peak_scale: float = 1.15

@onready var _value_label: Label = $ValueLabel


func _ready() -> void:
	set_process(false)


func setup(
		world_pos: Vector2,
		damage: int,
		is_lit: bool,
		is_overdrive: bool = false,
		pool: ObjectPool = null
) -> void:
	_pool = pool
	global_position = world_pos + Vector2(0.0, -14.0)
	_elapsed = 0.0
	_active = true
	var is_heavy: bool = is_overdrive or damage >= 25
	_peak_scale = 1.32 if is_heavy else (1.16 if is_lit else 1.0)
	scale = Vector2.ONE * _peak_scale
	modulate.a = 1.0
	if _value_label != null:
		_value_label.text = "-%d!" % damage if is_heavy else "-%d" % damage
		if is_heavy:
			_value_label.modulate = Color(1.0, 0.50, 0.20, 1.0)
		elif is_lit:
			_value_label.modulate = Color(1.0, 0.90, 0.40, 1.0)
		else:
			_value_label.modulate = Color(0.68, 0.76, 0.90, 0.92)
	set_process(true)


func _process(delta: float) -> void:
	if not _active:
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
	_elapsed += real_dt
	global_position.y -= RISE_SPEED * real_dt
	var settle_t: float = clampf(_elapsed / 0.14, 0.0, 1.0)
	scale = Vector2.ONE * lerpf(_peak_scale, 1.0, settle_t)
	if _elapsed >= LIFETIME_SEC * 0.55:
		var fade_t: float = clampf(
			(_elapsed - LIFETIME_SEC * 0.55) / (LIFETIME_SEC * 0.45),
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
