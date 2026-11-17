extends Button
## A real focused button over authored card art; no gameplay state is mutated here.

const ICONS: Script = preload("res://core/utils/night_icons.gd")
const BLUE: Texture2D = preload("res://ui/level_up/reference_upgrade/art/blue.tres")
const GOLD: Texture2D = preload("res://ui/level_up/reference_upgrade/art/gold.tres")
const PURPLE: Texture2D = preload("res://ui/level_up/reference_upgrade/art/purple.tres")

@onready var _frame: TextureRect = $Frame
@onready var _icon: TextureRect = $Icon
@onready var _name: Label = $Name
@onready var _level: Label = $Details/Level
@onready var _description: Label = $Details/Description
@onready var _recipe: Label = $Details/Recipe
@onready var _badge: Label = $Badge


func present(data: Dictionary) -> void:
	var kind: String = str(data.get("kind", "art"))
	var awakened: bool = kind == "awaken"
	_frame.texture = GOLD if awakened else PURPLE if kind == "wick" else BLUE
	_badge.visible = awakened
	_name.text = str(data.get("name", data.get("heading", "未知升级")))
	_description.text = str(data.get("description", data.get("body", "")))
	_recipe.text = str(data.get("recipe", ""))
	_recipe.visible = not _recipe.text.is_empty()
	var rank: int = int(data.get("level", 0))
	_level.text = "觉醒" if awakened else "等级 %d" % rank if rank > 0 else "新获得"
	var supplied_icon: Texture2D = data.get("icon_texture", null) as Texture2D
	_icon.texture = supplied_icon if supplied_icon != null else ICONS.texture_for(
		str(data.get("art_id", data.get("id", ""))))
	disabled = not bool(data.get("available", true))
	tooltip_text = "%s\n%s\n%s" % [_name.text, _description.text, _recipe.text]
	_update_highlight()


func _update_highlight() -> void:
	var highlighted: bool = not disabled and (has_focus() or is_hovered())
	_frame.modulate = Color(1.12, 1.12, 1.12) if highlighted else Color.WHITE
	$Focus.visible = highlighted
