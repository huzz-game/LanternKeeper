class_name PauseStatRow
extends PanelContainer
## 暂停页单条固定高度属性行（预制场景实例化，不缩放字号）。

@onready var _glyph: Label = $Row/Glyph
@onready var _name_label: Label = $Row/Name
@onready var _value_label: Label = $Row/Value
@onready var _boosted_value_label: Label = $Row/BoostedValue


func setup(icon_glyph: String, stat_name: String, stat_value: String,
		boosted: bool = false, is_header: bool = false) -> void:
	if not is_node_ready():
		await ready
	if is_header:
		_glyph.visible = false
		_name_label.text = "— %s —" % stat_name
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_value_label.visible = false
		_boosted_value_label.visible = false
		modulate = Color(0.95, 0.82, 0.56, 0.88)
		return
	modulate = Color.WHITE
	_glyph.visible = true
	_glyph.text = icon_glyph
	_name_label.text = stat_name
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_value_label.text = stat_value
	_boosted_value_label.text = stat_value
	_value_label.visible = not boosted
	_boosted_value_label.visible = boosted
