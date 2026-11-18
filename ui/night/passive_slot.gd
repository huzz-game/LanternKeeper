class_name NightPassiveSlot
extends Control
## 底部居中左侧唯一的角色天生被动格（不可升级，无等级圆点，支持条件 CD 转圈 / 移动充能环 / 触发闪光）。

signal hover_changed(hovered: bool, slot: Control)

var state_data: Dictionary = {}

@onready var icon: TextureRect = $Icon
@onready var _sweep: ColorRect = $Sweep
@onready var _cd_text: Label = $CooldownText


func present(data: Dictionary) -> void:
	state_data = data.duplicate(true)
	var hero_id: String = str(data.get("hero_id", "ah_ying"))
	icon.texture = NightIcons.hero_passive_texture(hero_id)
	var cd_left: float = float(data.get("cd_left", 0.0))
	var cd_max: float = float(data.get("cd_max", 0.0))
	var cd_ratio: float = clampf(cd_left / cd_max, 0.0, 1.0) if cd_max > 0.05 else 0.0
	var charge_ratio: float = clampf(float(data.get("charge_ratio", 0.0)), 0.0, 1.0)
	var pulse: bool = bool(data.get("pulse", false)) or bool(data.get("shield_active", false))
	var mat: ShaderMaterial = _sweep.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("cooldown_ratio", cd_ratio if cd_left > 0.04 else 0.0)
		mat.set_shader_parameter("charge_ratio", charge_ratio)
		mat.set_shader_parameter("pulse_glow", 0.75 if pulse else 0.0)
	_cd_text.visible = cd_left >= 0.1
	if _cd_text.visible:
		_cd_text.text = "%.1f" % cd_left


func _on_mouse_entered() -> void:
	hover_changed.emit(true, self)


func _on_mouse_exited() -> void:
	hover_changed.emit(false, self)
