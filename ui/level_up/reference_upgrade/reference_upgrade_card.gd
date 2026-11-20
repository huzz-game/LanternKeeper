extends Button
## A real focused button over authored card art; shows Swarm-style NEW seal vs Lv.A→B deltas.

const ICONS: Script = preload("res://core/utils/night_icons.gd")
const AMBER: Texture2D = preload("res://ui/level_up/reference_upgrade/art/amber.tres")
const GOLD: Texture2D = preload("res://ui/level_up/reference_upgrade/art/gold.tres")
const JADE: Texture2D = preload("res://ui/level_up/reference_upgrade/art/jade.tres")

var suppress_hover_sfx: bool = false
var _was_highlighted: bool = false

@onready var _frame: TextureRect = $Frame
@onready var _focus_material: ShaderMaterial = $Frame.material as ShaderMaterial
@onready var _icon: TextureRect = $Icon
@onready var _name: Label = $Name
@onready var _level: ReferenceUpgradeRank = $Details/Level
@onready var _rank_step: Label = $Details/RankStep
@onready var _description: Label = $Details/Description
@onready var _recipe: Label = $Details/Recipe
@onready var _effect: ReferenceUpgradeEffect = $Details/Effect
@onready var _recipe_badge: HBoxContainer = $Details/RecipeBadge
@onready var _recipe_icon: TextureRect = $Details/RecipeBadge/Icon
@onready var _recipe_status: Label = $Details/RecipeBadge/Status
@onready var _badge: Label = $Badge
@onready var _new_badge: PanelContainer = $NewBadge
@onready var _new_badge_label: Label = $NewBadge/Label
@onready var _top_tags: HBoxContainer = $TopTags
@onready var _tag_one: TextureRect = $TopTags/TagOne
@onready var _tag_two: TextureRect = $TopTags/TagTwo


func present(data: Dictionary) -> void:
	var kind: String = str(data.get("kind", "art"))
	var awakened: bool = kind in ["awaken", "sig_awaken"]
	var is_sig: bool = kind == "signature"
	var effect: Dictionary = data.get("effect", {}) \
		if data.get("effect") is Dictionary else {}
	var is_new: bool = bool(data.get("is_new", false)) or bool(effect.get("acquired", false))
	_frame.texture = GOLD if awakened else JADE if kind in ["wick", "trait"] else AMBER
	_badge.visible = awakened
	_new_badge.visible = (is_new or is_sig) and not awakened
	if _new_badge.visible:
		_new_badge_label.text = "主灯" if is_sig \
			else ("新灯芯" if kind == "wick" else ("新特质" if kind == "trait" \
				else ("新技能" if kind == "art" else "新")))
	_name.text = str(data.get("name", data.get("heading", "未知升级")))
	var short_desc: String = str(data.get("short_desc", "")).strip_edges()
	var full_desc: String = str(data.get("description", data.get("body", ""))).strip_edges()
	var shown_desc: String = short_desc if not short_desc.is_empty() else full_desc
	_description.text = shown_desc
	_description.visible = not shown_desc.is_empty()
	_recipe.text = str(data.get("recipe", ""))
	_recipe.visible = false
	var rank: int = int(data.get("level", 0))
	var level_caption: String = "觉醒" if awakened else ("新获得" if is_new else (
		"本命等级 %d" % rank if is_sig else ("等级 %d" % rank if rank > 0 else "强化")))
	var marked_rank: int = 5 if awakened else clampi(rank, 0, 5)
	_level.present(marked_rank)
	_level.visible = kind in ["art", "awaken", "signature", "sig_awaken"]
	_rank_step.visible = not is_new and not awakened and rank >= 2 and kind in ["wick", "trait"]
	if _rank_step.visible:
		_rank_step.text = "Lv.%d → Lv.%d" % [rank - 1, rank]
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
	suppress_hover_sfx = true
	_update_highlight()
	suppress_hover_sfx = false


func _update_highlight() -> void:
	var highlighted: bool = not disabled and (has_focus() or is_hovered())
	_focus_material.set_shader_parameter("focus_amount", 1.0 if highlighted else 0.0)
	if highlighted and not _was_highlighted and not suppress_hover_sfx and is_visible_in_tree():
		AudioManager.play_sfx(&"ui_hover", 0.05)
	_was_highlighted = highlighted
