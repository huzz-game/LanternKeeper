class_name RichTooltipPanel
extends Control
## 统一胡桃木黄铜边框的富内容 Hover 容器：支持图标、流派徽章、进度条、双列数值与自定义子节点。

@onready var _backdrop: NinePatchRect = $Backdrop
@onready var _content: VBoxContainer = $Margin/Content
@onready var _icon: TextureRect = $Margin/Content/Header/Icon
@onready var _title: Label = $Margin/Content/Header/Title
@onready var _tag_one: TextureRect = $Margin/Content/Header/TagOne
@onready var _tag_two: TextureRect = $Margin/Content/Header/TagTwo
@onready var _meter_row: HBoxContainer = $Margin/Content/MeterRow
@onready var _meter_label: Label = $Margin/Content/MeterRow/MeterLabel
@onready var _meter_bar: ProgressBar = $Margin/Content/MeterRow/MeterBar
@onready var _meter_value: Label = $Margin/Content/MeterRow/MeterValue
@onready var _row_one: HBoxContainer = $Margin/Content/RowOne
@onready var _row_one_key: Label = $Margin/Content/RowOne/Key
@onready var _row_one_val: Label = $Margin/Content/RowOne/Value
@onready var _row_two: HBoxContainer = $Margin/Content/RowTwo
@onready var _row_two_key: Label = $Margin/Content/RowTwo/Key
@onready var _row_two_val: Label = $Margin/Content/RowTwo/Value
@onready var _custom_slot: VBoxContainer = $Margin/Content/CustomSlot


func present_card(anchor_rect: Rect2, data: Dictionary) -> void:
	_clear_custom()
	var tex: Texture2D = data.get("icon", null) as Texture2D
	_icon.texture = tex
	_icon.visible = tex != null
	_title.text = str(data.get("title", ""))
	var raw_tags: Variant = data.get("tags", [])
	var t1: Texture2D = null
	var t2: Texture2D = null
	if raw_tags is Array:
		var arr: Array = raw_tags as Array
		if arr.size() > 0:
			t1 = NightIcons.tag_texture(str(arr[0]))
		if arr.size() > 1:
			t2 = NightIcons.tag_texture(str(arr[1]))
	_tag_one.texture = t1
	_tag_one.visible = t1 != null
	_tag_two.texture = t2
	_tag_two.visible = t2 != null
	var has_meter: bool = data.has("meter_ratio")
	_meter_row.visible = has_meter
	if has_meter:
		_meter_label.text = str(data.get("meter_label", ""))
		_meter_bar.value = clampf(float(data.get("meter_ratio", 0.0)), 0.0, 1.0) * 100.0
		_meter_value.text = str(data.get("meter_text", ""))
	var r1: Dictionary = data.get("row1", {}) if data.get("row1") is Dictionary else {}
	_row_one.visible = not r1.is_empty()
	if _row_one.visible:
		_row_one_key.text = str(r1.get("key", ""))
		_row_one_val.text = str(r1.get("value", ""))
	var r2: Dictionary = data.get("row2", {}) if data.get("row2") is Dictionary else {}
	_row_two.visible = not r2.is_empty()
	if _row_two.visible:
		_row_two_key.text = str(r2.get("key", ""))
		_row_two_val.text = str(r2.get("value", ""))
	visible = true
	_place_near(anchor_rect)


func present_custom(anchor_rect: Rect2, title_text: String, icon_tex: Texture2D,
		widget: Control) -> void:
	_clear_custom()
	_icon.texture = icon_tex
	_icon.visible = icon_tex != null
	_title.text = title_text
	_tag_one.visible = false
	_tag_two.visible = false
	_meter_row.visible = false
	_row_one.visible = false
	_row_two.visible = false
	if widget != null:
		_custom_slot.add_child(widget)
		_custom_slot.visible = true
	visible = true
	_place_near(anchor_rect)


func dismiss() -> void:
	visible = false


func _clear_custom() -> void:
	_custom_slot.visible = false
	for child: Node in _custom_slot.get_children():
		child.queue_free()


func _place_near(anchor_rect: Rect2) -> void:
	var panel_size: Vector2 = custom_minimum_size
	if _content != null:
		panel_size.y = maxf(panel_size.y, _content.get_combined_minimum_size().y + 49.0)
	size = panel_size
	var target_x: float = clampf(anchor_rect.get_center().x - panel_size.x * 0.5,
		16.0, 1280.0 - panel_size.x - 16.0)
	var above_y: float = anchor_rect.position.y - panel_size.y - 8.0
	var below_y: float = anchor_rect.end.y + 8.0
	position = Vector2(target_x, above_y if above_y >= 12.0 else minf(below_y, 708.0 - panel_size.y))
	if _backdrop != null:
		_backdrop.pivot_offset = panel_size * 0.5
		_backdrop.scale = Vector2(1.0, -1.0 if above_y < 12.0 else 1.0)
