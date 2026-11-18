class_name NightPassiveSlot
extends Control
## 底部左侧圆形主槽：展示角色专属【本命灯技】等级/觉醒态，并同步承载天生被动充能/重构光环。

signal hover_changed(hovered: bool, slot: Control)

var state_data: Dictionary = {}

@onready var icon: TextureRect = $Icon
@onready var _sweep: ColorRect = $Sweep
@onready var _cd_text: Label = $CooldownText
@onready var _sig_rank: Label = $SigRank


func present(data: Dictionary) -> void:
	state_data = data.duplicate(true)
	var hero_id: String = str(data.get("hero_id", "ah_ying"))
	icon.texture = NightIcons.hero_passive_texture(hero_id)
	var cd_left: float = float(data.get("cd_left", 0.0))
	var cd_max: float = float(data.get("cd_max", 0.0))
	var cd_ratio: float = clampf(cd_left / cd_max, 0.0, 1.0) if cd_max > 0.05 else 0.0
	var charge_ratio: float = clampf(float(data.get("charge_ratio", 0.0)), 0.0, 1.0)
	var sig_awk: bool = bool(data.get("sig_awakened", false))
	var sig_lvl: int = int(data.get("sig_rank", 1))
	var pulse: bool = bool(data.get("pulse", false)) \
		or bool(data.get("shield_active", false)) or sig_awk
	var mat: ShaderMaterial = _sweep.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("cooldown_ratio", cd_ratio if cd_left > 0.04 else 0.0)
		mat.set_shader_parameter("charge_ratio", charge_ratio)
		mat.set_shader_parameter("pulse_glow", 0.75 if pulse else 0.0)
	_cd_text.visible = cd_left >= 0.1
	if _cd_text.visible:
		_cd_text.text = "%.1f" % cd_left
	if _sig_rank != null:
		_sig_rank.visible = data.has("sig_rank")
		_sig_rank.text = "✦觉" if sig_awk else ("Lv.%d" % maxi(1, sig_lvl))


func _on_mouse_entered() -> void:
	hover_changed.emit(true, self)


func _on_mouse_exited() -> void:
	hover_changed.emit(false, self)
