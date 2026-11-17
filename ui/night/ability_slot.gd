class_name NightAbilitySlot
extends PanelContainer
## Four fixed HUD slots display build data; they never mutate the run.

@onready var icon: TextureRect = $VBox/Icon
@onready var ranks: Label = $VBox/Ranks


func present(id: String, rank: int, awakened: bool) -> void:
	icon.texture = NightIcons.texture_for(id)
	ranks.text = "●".repeat(rank) + "○".repeat(5 - rank)
	tooltip_text = id
	modulate = Color(1.0, 0.89, 0.65) if awakened else Color.WHITE
	visible = true
