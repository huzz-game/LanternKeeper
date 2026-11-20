extends Button
## Shared presentation-only item identity, SVG Roman-numeral rank crest, awakened star crown, and focus detail contract.

signal detail_requested(data: Dictionary)

@export var show_native_tooltip: bool = false

var _data: Dictionary = {"id": "firefly", "name": "萤弹", "kind": "art", "rank": 3,
	"description": "追踪最近影团，逐级增加萤弹", "recipe_id": "bottle", "recipe_name": "聚萤瓶"}
var _hovered: bool = false

@onready var _item_icon: TextureRect = $Visual/Icon
@onready var _empty: Label = $Visual/Empty
@onready var _awakened_glow: Panel = $AwakenedGlow
@onready var _highlight: Panel = $Highlight
@onready var _rank_crest: TextureRect = $RankCrest
@onready var _awakened_crest: TextureRect = $AwakenedCrest


func _ready() -> void:
	present(_data)


func present(data: Dictionary) -> void:
	_data = data.duplicate(true)
	if not is_node_ready():
		return
	var id: String = str(_data.get("id", ""))
	var kind: String = str(_data.get("kind", "art"))
	var rank: int = clampi(int(_data.get("rank", 0)), 0, 5)
	var empty: bool = id.is_empty()
	var is_awakened: bool = bool(_data.get("awakened", false)) and not empty

	_item_icon.texture = NightIcons.texture_for(id) if not empty else null
	_item_icon.visible = _item_icon.texture != null
	_empty.visible = empty or _item_icon.texture == null
	_empty.text = "—" if empty else "?"

	_awakened_glow.visible = is_awakened
	_awakened_crest.visible = is_awakened
	_rank_crest.visible = not empty and rank > 0 and not is_awakened
	if _rank_crest.visible:
		_rank_crest.texture = NightIcons.rank_badge_texture(rank)

	var name_text: String = str(_data.get("name", id))
	if empty:
		name_text = "空本命槽" if kind == "signature" else (
			"空灯术槽" if kind == "art" else ("空特质槽" if kind == "trait" else "空灯芯槽"))
	var desc_text: String = name_text + (" · 等级 %d" % rank if not empty else "")
	desc_text += "\n" + str(_data.get("description", "升级时选择新物品以填入此槽"))
	if is_awakened:
		desc_text += "\n已觉醒"
	if not str(_data.get("recipe_name", "")).is_empty():
		desc_text += "\n觉醒搭配 · " + str(_data.recipe_name)
	tooltip_text = desc_text if show_native_tooltip else ""
	accessibility_name = name_text
	accessibility_description = desc_text


func get_item_data() -> Dictionary:
	return _data.duplicate(true)


func _show_detail() -> void:
	_highlight.show()
	detail_requested.emit(_data.duplicate(true))


func _on_mouse_entered() -> void:
	_hovered = true
	_show_detail()


func _on_mouse_exited() -> void:
	_hovered = false
	_highlight.visible = has_focus()


func _on_focus_exited() -> void:
	_highlight.visible = _hovered
