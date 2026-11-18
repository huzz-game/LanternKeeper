class_name VillageBuildingCard
extends Button
## 萤乡局外建筑卡片：展示微缩建筑插画、等级进度、单级词条与星砂消耗（无状态视图）。

signal building_activated(building_id: String, was_selected: bool)
signal building_focused(building_id: String)

var building_id: String = ""
var _is_selected: bool = false

@onready var _selected_glow: Control = $SelectedGlow
@onready var _art: TextureRect = %Art
@onready var _name_label: Label = %NameLabel
@onready var _rank_label: Label = %RankLabel
@onready var _effect_label: Label = %EffectLabel
@onready var _cost_label: Label = %CostLabel


func present(data: Dictionary, art_texture: Texture2D, selected: bool) -> void:
	building_id = str(data.get("id", ""))
	_is_selected = selected
	if _selected_glow != null:
		_selected_glow.visible = selected
	if _art != null and art_texture != null:
		_art.texture = art_texture
	var bname: String = str(data.get("name", ""))
	var rank: int = int(data.get("rank", 0))
	var max_rank: int = int(data.get("max", 10))
	var cost: int = int(data.get("cost", 20))
	var maxed: bool = rank >= max_rank
	var desc: String = str(data.get("description", ""))
	if _name_label != null:
		_name_label.text = bname
	if _rank_label != null:
		_rank_label.text = "%d/%d" % [rank, max_rank]
	if _effect_label != null:
		_effect_label.text = desc
	if _cost_label != null:
		_cost_label.text = "已满" if maxed else "✦ %d" % cost
	tooltip_text = "%s (%d/%d)：%s" % [bname, rank, max_rank, desc]
	accessibility_name = "%s %d/%d" % [bname, rank, max_rank]


func set_selected(selected: bool) -> void:
	_is_selected = selected
	if _selected_glow != null:
		_selected_glow.visible = selected


func is_card_selected() -> bool:
	return _is_selected


func _on_pressed() -> void:
	building_activated.emit(building_id, _is_selected)


func _on_focus_entered() -> void:
	if not building_id.is_empty():
		building_focused.emit(building_id)
