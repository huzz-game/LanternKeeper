class_name NightAbilitySlot
extends PanelContainer
## Four fixed HUD slots display active weapon build icons & rank pips cleanly without CD sweep masks.

signal hover_changed(hovered: bool, slot: Control, item_id: String)

var current_id: String = ""
var current_rank: int = 0
var current_awakened: bool = false
var cooldown_ratio: float = 0.0

@onready var icon: TextureRect = $VBox/Icon
@onready var ranks: Label = $VBox/Ranks
@onready var _sweep: ColorRect = $VBox/Icon/Sweep
@onready var _cd_text: Label = $VBox/Icon/CooldownText


func present(id: String, rank: int, awakened: bool, _cd_left: float = 0.0,
		_cd_max: float = 0.0) -> void:
	current_id = id
	current_rank = rank
	current_awakened = awakened
	var empty: bool = id.is_empty()
	icon.texture = null if empty else NightIcons.texture_for(id)
	ranks.text = "○".repeat(5) if empty else ("●".repeat(rank) + "○".repeat(5 - rank))
	modulate = Color(1.0, 0.93, 0.72) if awakened else Color.WHITE
	var mat: ShaderMaterial = _sweep.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("cooldown_ratio", 0.0)
		mat.set_shader_parameter("pulse_glow", 0.45 if awakened else 0.0)
	_cd_text.visible = false
	visible = true


func _on_mouse_entered() -> void:
	if not current_id.is_empty():
		hover_changed.emit(true, self, current_id)


func _on_mouse_exited() -> void:
	hover_changed.emit(false, self, current_id)
