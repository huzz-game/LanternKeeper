class_name ResultDamageRow
extends PanelContainer
## 结算页单条固定高度输出构成行（预制场景实例化，不缩小字号）。

@onready var _icon: TextureRect = $Row/IconFrame/Icon
@onready var _name_label: Label = $Row/Name
@onready var _bar: ProgressBar = $Row/Bar
@onready var _amount_label: Label = $Row/Amount
@onready var _percent_label: Label = $Row/Percent


func setup(icon_tex: Texture2D, source_name: String, damage: float,
		ratio: float, fill_ratio: float) -> void:
	if not is_node_ready():
		await ready
	_icon.texture = icon_tex
	_name_label.text = source_name
	_bar.max_value = 100.0
	_bar.value = clampf(fill_ratio * 100.0, 2.0, 100.0)
	_amount_label.text = format_damage(damage)
	_percent_label.text = "%d%%" % clampi(roundi(ratio * 100.0), 0, 100)


static func format_damage(value: float) -> String:
	if value >= 1000000.0:
		return "%.1fM" % (value / 1000000.0)
	if value >= 10000.0:
		return "%.1fK" % (value / 1000.0)
	if value >= 1000.0:
		return "%.1fK" % (value / 1000.0)
	return "%d" % roundi(maxf(0.0, value))
