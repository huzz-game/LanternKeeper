class_name RunCamera
extends Camera2D
## 局内相机：支持受击 Trauma 二次方衰减震屏（使用真实时间推进，不受顿帧影响，受 Settings.screen_shake_scale 控制）。

@export var decay_rate: float = 2.4
@export var max_offset: Vector2 = Vector2(14.0, 10.0)

var _trauma: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	set_process(false)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + maxf(0.0, amount), 0.0, 1.0)
	if _trauma > 0.0:
		set_process(true)


func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
	_trauma = maxf(0.0, _trauma - decay_rate * real_dt)
	_phase += real_dt * 38.0
	var intensity: float = _trauma * _trauma * Settings.screen_shake_scale
	offset = Vector2(
		sin(_phase * 1.7) * max_offset.x * intensity,
		cos(_phase * 2.3) * max_offset.y * intensity
	)
	if _trauma <= 0.001:
		offset = Vector2.ZERO
		set_process(false)
