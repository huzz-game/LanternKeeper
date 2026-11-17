class_name SanctuaryBrazier
extends Area2D
## 战场战术机关【守夜圣火盆】：玩家触碰点燃后恢复 +22 灯油与 +8 生命并震退周围暗影，冷却 35 秒后可再次点燃。

const RECHARGE_SEC: float = 35.0

var _cooldown_left: float = 0.0
var _bob_phase: float = 0.0

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _point_light: PointLight2D = $PointLight2D
@onready var _status_label: Label = $StatusLabel


func _ready() -> void:
	_refresh_visuals()


func _process(delta: float) -> void:
	_bob_phase += delta * 4.0
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
		if _cooldown_left <= 0.0:
			_refresh_visuals()
		elif _status_label != null:
			_status_label.text = "%ds" % ceili(_cooldown_left)
	elif _point_light != null:
		_point_light.energy = 0.85 + 0.15 * sin(_bob_phase)


func is_ready_to_ignite() -> bool:
	return _cooldown_left <= 0.0


func _refresh_visuals() -> void:
	var ready_flag: bool = _cooldown_left <= 0.0
	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.92, 0.68, 1.0) if ready_flag else Color(0.42, 0.45, 0.55, 0.85)
	if _point_light != null:
		_point_light.enabled = ready_flag
	if _status_label != null:
		_status_label.text = "圣火盆 [可点燃]" if ready_flag else "%ds" % ceili(_cooldown_left)
		_status_label.modulate = (
			Color(1.0, 0.88, 0.42, 0.92) if ready_flag else Color(0.60, 0.65, 0.75, 0.70)
		)


func _on_body_entered(body: Node2D) -> void:
	if _cooldown_left > 0.0 or body == null:
		return
	if body.has_method(&"ignite_brazier"):
		body.call(&"ignite_brazier", global_position)
		_cooldown_left = RECHARGE_SEC
		_refresh_visuals()
