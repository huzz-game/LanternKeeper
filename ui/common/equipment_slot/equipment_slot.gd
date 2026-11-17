extends Button
## Shared presentation-only item identity, rank and focus detail contract.

signal detail_requested(data: Dictionary)

var _data: Dictionary = {"id": "firefly", "name": "萤弹", "kind": "art", "rank": 3,
	"description": "追踪最近影团，逐级增加萤弹", "recipe_id": "bottle", "recipe_name": "聚萤瓶"}
var _hovered: bool = false

@onready var _item_icon: TextureRect = $Visual/Icon
@onready var _empty: Label = $Visual/Empty
@onready var _rank: Label = $Visual/WickRank
@onready var _points: Label = $Points
@onready var _awakened: Label = $Visual/Awakened
@onready var _highlight: Panel = $Visual/Highlight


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
	_item_icon.texture = NightIcons.texture_for(id) if not empty else null
	_item_icon.visible = _item_icon.texture != null
	_empty.visible = empty or _item_icon.texture == null
	_empty.text = "—" if empty else "?"
	_points.visible = kind == "art"
	_points.text = "●".repeat(rank) + "○".repeat(5 - rank)
	_rank.visible = kind == "wick" and not empty
	_rank.text = str(rank)
	_awakened.visible = bool(_data.get("awakened", false)) and not empty
	var name_text: String = str(_data.get("name", id))
	if empty:
		name_text = "空灯术槽" if kind == "art" else "空灯芯槽"
	tooltip_text = name_text + (" · 等级 %d" % rank if not empty else "")
	tooltip_text += "\n" + str(_data.get("description", "升级时选择新物品以填入此槽"))
	if bool(_data.get("awakened", false)):
		tooltip_text += "\n已觉醒"
	if not str(_data.get("recipe_name", "")).is_empty():
		tooltip_text += "\n觉醒搭配 · " + str(_data.recipe_name)
	accessibility_name = name_text
	accessibility_description = tooltip_text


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
