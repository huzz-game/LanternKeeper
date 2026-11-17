extends Button
## A real focused button over authored card art; no gameplay state is mutated here.

const ICONS: Script = preload("res://core/utils/night_icons.gd")
const BLUE: Texture2D = preload("res://ui/level_up/reference_upgrade/art/blue.tres")
const GOLD: Texture2D = preload("res://ui/level_up/reference_upgrade/art/gold.tres")
const PURPLE: Texture2D = preload("res://ui/level_up/reference_upgrade/art/purple.tres")

@onready var _frame: TextureRect = $Frame
@onready var _focus_material: ShaderMaterial = $Frame.material as ShaderMaterial
@onready var _icon: TextureRect = $Icon
@onready var _name: Label = $Name
@onready var _level: ReferenceUpgradeRank = $Details/Level
@onready var _description: Label = $Details/Description
@onready var _recipe: Label = $Details/Recipe
@onready var _effect: ReferenceUpgradeEffect = $Details/Effect
@onready var _recipe_badge: HBoxContainer = $Details/RecipeBadge
@onready var _recipe_icon: TextureRect = $Details/RecipeBadge/Icon
@onready var _recipe_status: Label = $Details/RecipeBadge/Status
@onready var _badge: Label = $Badge


func present(data: Dictionary) -> void:
	var kind: String = str(data.get("kind", "art"))
	var awakened: bool = kind == "awaken"
	_frame.texture = GOLD if awakened else PURPLE if kind == "wick" else BLUE
	_badge.visible = awakened
	_name.text = str(data.get("name", data.get("heading", "未知升级")))
	_description.text = str(data.get("description", data.get("body", "")))
	_recipe.text = str(data.get("recipe", ""))
	_recipe.visible = false
	var rank: int = int(data.get("level", 0))
	var level_caption: String = "觉醒" if awakened else "等级 %d" % rank \
		if rank > 0 else "新获得"
	var marked_rank: int = 5 if awakened else clampi(rank, 0, 5)
	_level.present(marked_rank)
	_level.visible = kind in ["art", "wick", "awaken"]
	var supplied_icon: Texture2D = data.get("icon_texture", null) as Texture2D
	_icon.texture = supplied_icon if supplied_icon != null else ICONS.texture_for(
		str(data.get("art_id", data.get("id", ""))))
	var effect: Dictionary = data.get("effect", {})
	_effect.present(effect, _icon.texture, level_caption, kind in ["lens", "restore"])
	var recipe: Dictionary = data.get("recipe_data", {})
	_recipe_badge.visible = not recipe.is_empty()
	_recipe_icon.texture = ICONS.texture_for(str(recipe.get("id", "")))
	_recipe_status.text = "✓" if bool(recipe.get("owned", false)) else ""
	_recipe_badge.tooltip_text = _recipe.text + "；觉醒还需灯术达到五级"
	disabled = not bool(data.get("available", true))
	tooltip_text = "%s · %s\n%s\n%s" \
		% [_name.text, level_caption, _description.text, _recipe.text]
	tooltip_text += "\n" + _effect.accessibility_name + "\n" + str(effect.get("scope", ""))
	accessibility_name = _name.text + " · " + level_caption
	accessibility_description = tooltip_text
	_update_highlight()


func _update_highlight() -> void:
	var highlighted: bool = not disabled and (has_focus() or is_hovered())
	_focus_material.set_shader_parameter("focus_amount", 1.0 if highlighted else 0.0)
