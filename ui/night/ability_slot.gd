class_name NightAbilitySlot
extends PanelContainer
## Four fixed HUD slots display active weapon build data & radial CD sweep; never mutates the run.

signal hover_changed(hovered: bool, slot: Control, item_id: String)

var current_id: String = ""
var current_rank: int = 0
var current_awakened: bool = false

@onready var icon: TextureRect = $VBox/Icon
@onready var ranks: Label = $VBox/Ranks
@onready var _sweep: ColorRect = $VBox/Icon/Sweep
@onready var _cd_text: Label = $VBox/Icon/CooldownText


func present(id: String, rank: int, awakened: bool, cd_left: float = 0.0,
		cd_max: float = 0.0) -> void:
	current_id = id
	current_rank = rank
	current_awakened = awakened
	var empty: bool = id.is_empty()
	icon.texture = null if empty else NightIcons.texture_for(id)
	ranks.text = "○".repeat(5) if empty else ("●".repeat(rank) + "○".repeat(5 - rank))
	modulate = Color(1.0, 0.91, 0.68) if awakened else Color.WHITE
	var ratio: float = clampf(cd_left / cd_max, 0.0, 1.0) if (not empty and cd_max > 0.05) else 0.0
	var mat: ShaderMaterial = _sweep.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("cooldown_ratio", ratio if cd_left > 0.04 else 0.0)
		mat.set_shader_parameter("pulse_glow", 0.55 if awakened else 0.0)
	_cd_text.visible = not empty and cd_left >= 0.15 and cd_max >= 0.45
	if _cd_text.visible:
		_cd_text.text = "%.1f" % cd_left
	visible = true


func _on_mouse_entered() -> void:
	if not current_id.is_empty():
		hover_changed.emit(true, self, current_id)


func _on_mouse_exited() -> void:
	hover_changed.emit(false, self, current_id)
