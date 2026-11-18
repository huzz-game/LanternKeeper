extends Button
## A real focused button over authored card art; no gameplay state is mutated here.

const ICONS: Script = preload("res://core/utils/night_icons.gd")
const AMBER: Texture2D = preload("res://ui/level_up/reference_upgrade/art/amber.tres")
const GOLD: Texture2D = preload("res://ui/level_up/reference_upgrade/art/gold.tres")
const JADE: Texture2D = preload("res://ui/level_up/reference_upgrade/art/jade.tres")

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
@onready var _top_tags: HBoxContainer = $TopTags
@onready var _tag_one: TextureRect = $TopTags/TagOne
@onready var _tag_two: TextureRect = $TopTags/TagTwo


func present(data: Dictionary) -> void:
	var kind: String = str(data.get("kind", "art"))
	var awakened: bool = kind == "awaken"
	_frame.texture = GOLD if awakened else JADE if kind == "wick" else AMBER
	_badge.visible = awakened
	_name.text = str(data.get("name", data.get("heading", "未知升级")))
	_description.text = str(data.get("description", data.get("body", "")))
	_description.visible = false
	_recipe.text = str(data.get("recipe", ""))
	_recipe.visible = false
	var rank: int = int(data.get("level", 0))
	var level_caption: String = "觉醒" if awakened else "等级 %d" % rank \
		if rank > 0 else "新获得"
	var marked_rank: int = 5 if awakened else clampi(rank, 0, 5)
	_level.present(marked_rank)
	_level.visible = kind in ["art", "awaken"]
	var supplied_icon: Texture2D = data.get("icon_texture", null) as Texture2D
	_icon.texture = supplied_icon if supplied_icon != null else ICONS.texture_for(
		str(data.get("art_id", data.get("id", ""))))
	var raw_tags: Variant = data.get("tags", [])
	var tag1_tex: Texture2D = null
	var tag2_tex: Texture2D = null
	if raw_tags is Array:
		var arr: Array = raw_tags as Array
		if arr.size() > 0:
			tag1_tex = ICONS.tag_texture(str(arr[0]))
		if arr.size() > 1:
			tag2_tex = ICONS.tag_texture(str(arr[1]))
	_tag_one.texture = tag1_tex
	_tag_one.visible = tag1_tex != null
	_tag_two.texture = tag2_tex
	_tag_two.visible = tag2_tex != null
	_top_tags.visible = (tag1_tex != null or tag2_tex != null) and not awakened
	var effect: Dictionary = data.get("effect", {})
	_effect.present(effect, _icon.texture, level_caption, true)
	var recipe: Dictionary = data.get("recipe_data", {})
	_recipe_badge.visible = not recipe.is_empty() and not _top_tags.visible
	if _recipe_badge.visible:
		_recipe_icon.texture = ICONS.texture_for(str(recipe.get("id", "")))
		_recipe_status.text = "✓" if bool(recipe.get("owned", false)) else ""
		_recipe_badge.tooltip_text = _recipe.text
	disabled = not bool(data.get("available", true))
	tooltip_text = "%s · %s\n%s" % [_name.text, level_caption, _effect.accessibility_name]
	accessibility_name = _name.text + " · " + level_caption
	accessibility_description = tooltip_text
	_update_highlight()


func _update_highlight() -> void:
	var highlighted: bool = not disabled and (has_focus() or is_hovered())
	_focus_material.set_shader_parameter("focus_amount", 1.0 if highlighted else 0.0)
