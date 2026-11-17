class_name ReferenceUpgradeEffect
extends PanelContainer
## Formats supplied metrics; all calculations belong to NightUpgradePreview.

@onready var _icon: TextureRect = $Margin/Row/Icon
@onready var _value: Label = $Margin/Row/Value


func present(data: Dictionary, icon: Texture2D, fallback: String,
		show_secondary: bool = false) -> void:
	_icon.texture = icon
	_icon.visible = icon != null
	var primary: Dictionary = data.get("primary", {})
	_value.text = _format_metric(primary, bool(data.get("acquired", false))) \
		if not primary.is_empty() else fallback
	var secondary: Dictionary = data.get("secondary", {})
	var detail: String = _value.text
	if not secondary.is_empty():
		detail += "\n" + _format_metric(secondary, false)
		if show_secondary:
			_value.text = detail
	tooltip_text = str(data.get("scope", ""))
	accessibility_name = detail


func _format_metric(metric: Dictionary, acquired: bool) -> String:
	var precise: bool = str(metric.get("unit", "")) == "秒"
	var after: String = _number(float(metric.get("after", 0.0)), precise)
	var values: String = after if acquired else \
		_number(float(metric.get("before", 0.0)), precise) + "→" + after
	return ("新增 · " if acquired else "") + str(metric.get("label", "")) \
		+ " " + values + str(metric.get("unit", ""))


func _number(value: float, precise: bool) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	if precise and not is_equal_approx(value * 10.0, roundf(value * 10.0)):
		return "%.2f" % value
	return "%.1f" % value
