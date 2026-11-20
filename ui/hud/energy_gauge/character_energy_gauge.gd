class_name CharacterEnergyGauge
extends Control
## 通用右下角角色能量槽组件：同源 SDF 零偏移绘制槽框与充能，按角色数据驱动切换不同槽型与配色。

const STYLE_CONFIG: Dictionary[String, Dictionary] = {
	"ah_ying": {
		"style": 0,
		"segments": 3,
		"fill_low": Color(0.92, 0.48, 0.08, 1.0),
		"fill_high": Color(1.0, 0.92, 0.42, 1.0),
		"rim_gold": Color(0.86, 0.68, 0.34, 1.0),
	},
	"hua_ling": {
		"style": 1,
		"segments": 4,
		"fill_low": Color(0.18, 0.72, 0.56, 1.0),
		"fill_high": Color(0.76, 1.0, 0.86, 1.0),
		"rim_gold": Color(0.82, 0.76, 0.46, 1.0),
	},
	"xing_chuan": {
		"style": 2,
		"segments": 3,
		"fill_low": Color(0.22, 0.56, 0.96, 1.0),
		"fill_high": Color(0.78, 0.96, 1.0, 1.0),
		"rim_gold": Color(0.76, 0.82, 0.94, 1.0),
	},
	"tong_hu": {
		"style": 3,
		"segments": 1,
		"fill_low": Color(0.88, 0.28, 0.08, 1.0),
		"fill_high": Color(1.0, 0.82, 0.32, 1.0),
		"rim_gold": Color(0.84, 0.56, 0.32, 1.0),
	},
}

var _character_id: String = ""

@onready var _art: TextureRect = $GaugeArt


func set_character(character_id: String) -> void:
	var cid: String = character_id if STYLE_CONFIG.has(character_id) else "ah_ying"
	if cid == _character_id:
		return
	_character_id = cid
	var cfg: Dictionary = STYLE_CONFIG[cid]
	var mat: ShaderMaterial = _art.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"character_style", int(cfg["style"]))
		mat.set_shader_parameter(&"segment_count", int(cfg["segments"]))
		mat.set_shader_parameter(&"fill_low", cfg["fill_low"] as Color)
		mat.set_shader_parameter(&"fill_high", cfg["fill_high"] as Color)
		mat.set_shader_parameter(&"rim_gold", cfg["rim_gold"] as Color)


func set_values(energy_ratio: float, active_ready: float, ultimate_charge: float) -> void:
	if _character_id.is_empty():
		set_character("ah_ying")
	var mat: ShaderMaterial = _art.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"energy", clampf(energy_ratio, 0.0, 1.0))
		mat.set_shader_parameter(&"active_ready", clampf(active_ready, 0.0, 1.0))
		mat.set_shader_parameter(&"ultimate_charge", clampf(ultimate_charge, 0.0, 1.0))
