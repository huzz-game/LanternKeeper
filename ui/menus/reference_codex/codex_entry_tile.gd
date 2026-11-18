class_name CodexEntryTile
extends Button
## 书屋图鉴左页词条格：展示武器/灯芯/暗影图标、名称与双流派印记徽章（无状态视图）。

signal tile_selected(entry_id: String)

var entry_id: String = ""
var _is_selected: bool = false

@onready var _selected_glow: Control = $SelectedGlow
@onready var _icon: TextureRect = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _tag_1: TextureRect = %Tag1
@onready var _tag_2: TextureRect = %Tag2
@onready var _sub_badge: Label = %SubBadge


func present(
	id: String,
	title: String,
	icon_tex: Texture2D,
	tags: Array[String],
	subtitle: String,
	selected: bool
) -> void:
	entry_id = id
	_is_selected = selected
	if _selected_glow != null:
		_selected_glow.visible = selected
	if _icon != null:
		_icon.texture = icon_tex
	if _name_label != null:
		_name_label.text = title
	if _tag_1 != null:
		_tag_1.visible = tags.size() >= 1
		if tags.size() >= 1:
			_tag_1.texture = NightIcons.tag_texture(tags[0])
	if _tag_2 != null:
		_tag_2.visible = tags.size() >= 2
		if tags.size() >= 2:
			_tag_2.texture = NightIcons.tag_texture(tags[1])
	if _sub_badge != null:
		_sub_badge.visible = tags.is_empty() and not subtitle.is_empty()
		_sub_badge.text = subtitle
	tooltip_text = title if subtitle.is_empty() else "%s · %s" % [title, subtitle]
	accessibility_name = title


func set_selected(selected: bool) -> void:
	_is_selected = selected
	if _selected_glow != null:
		_selected_glow.visible = selected


func _on_pressed() -> void:
	if not entry_id.is_empty():
		AudioManager.play_sfx(&"ui_click", 0.03)
		tile_selected.emit(entry_id)


func _on_focus_entered() -> void:
	if not entry_id.is_empty():
		tile_selected.emit(entry_id)
