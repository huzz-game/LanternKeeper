class_name NightPassiveSlot
extends Control
## 底部左侧圆形主槽：内置圆形动态波浪经验液面（水位即当前经验进度）+ 角色本命主灯图标与角色等级。

signal hover_changed(hovered: bool, slot: Control)

var state_data: Dictionary = {}
var _xp_ratio: float = 0.0
var _hero_level: int = 1

@onready var _xp_liquid: ColorRect = $XpLiquid
@onready var icon: TextureRect = $Icon
@onready var _sweep: ColorRect = $Sweep
@onready var _cd_text: Label = $CooldownText
@onready var _sig_rank: Label = $SigRank


func set_xp_progress(ratio: float, hero_level: int) -> void:
	_xp_ratio = clampf(ratio, 0.0, 1.0)
	_hero_level = maxi(1, hero_level)
	if _xp_liquid != null:
		var xmat: ShaderMaterial = _xp_liquid.material as ShaderMaterial
		if xmat != null:
			xmat.set_shader_parameter(&"fill_ratio", _xp_ratio)
			xmat.set_shader_parameter(&"pulse", 1.0 if _xp_ratio >= 0.92 else 0.0)
	if _sig_rank != null:
		_sig_rank.visible = true
		_sig_rank.text = "Lv.%d" % _hero_level


func present(data: Dictionary) -> void:
	state_data = data.duplicate(true)
	var hero_id: String = str(data.get("hero_id", "ah_ying"))
	icon.texture = NightIcons.hero_passive_texture(hero_id)
	var cd_left: float = float(data.get("cd_left", 0.0))
	var cd_max: float = float(data.get("cd_max", 0.0))
	var cd_ratio: float = clampf(cd_left / cd_max, 0.0, 1.0) if cd_max > 0.05 else 0.0
	var charge_ratio: float = clampf(float(data.get("charge_ratio", 0.0)), 0.0, 1.0)
	var sig_awk: bool = bool(data.get("sig_awakened", false))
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
		_sig_rank.visible = true
		_sig_rank.text = "Lv.%d" % _hero_level


func _on_mouse_entered() -> void:
	hover_changed.emit(true, self)


func _on_mouse_exited() -> void:
	hover_changed.emit(false, self)
