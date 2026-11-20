class_name NightAbilitySlot
extends PanelContainer
## 战斗 HUD 四格主动灯术槽：采用右上角 SVG 罗马数字盾牌角标（I~V）与觉醒星冠金框，紧凑贴合 10% 高度底栏。

signal hover_changed(hovered: bool, slot: Control, item_id: String)

var current_id: String = ""
var current_rank: int = 0
var current_awakened: bool = false
var cooldown_ratio: float = 0.0

@onready var icon: TextureRect = $VBox/Icon
@onready var _sweep: ColorRect = $VBox/Icon/Sweep
@onready var _cd_text: Label = $VBox/Icon/CooldownText
@onready var _awakened_glow: Panel = $VBox/AwakenedGlow
@onready var _rank_crest: TextureRect = $VBox/RankCrest
@onready var _awakened_crest: TextureRect = $VBox/AwakenedCrest


func present(id: String, rank: int, awakened: bool, _cd_left: float = 0.0,
		_cd_max: float = 0.0) -> void:
	current_id = id
	current_rank = rank
	current_awakened = awakened
	var empty: bool = id.is_empty()
	icon.texture = null if empty else NightIcons.texture_for(id)
	_awakened_glow.visible = not empty and awakened
	_awakened_crest.visible = not empty and awakened
	_rank_crest.visible = not empty and rank > 0 and not awakened
	if _rank_crest.visible:
		_rank_crest.texture = NightIcons.rank_badge_texture(rank)
	var mat: ShaderMaterial = _sweep.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("cooldown_ratio", 0.0)
		mat.set_shader_parameter("pulse_glow", 0.35 if awakened else 0.0)
	_cd_text.visible = false
	visible = true


func _on_mouse_entered() -> void:
	if not current_id.is_empty():
		hover_changed.emit(true, self, current_id)


func _on_mouse_exited() -> void:
	hover_changed.emit(false, self, current_id)
