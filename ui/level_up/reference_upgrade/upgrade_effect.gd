class_name ReferenceUpgradeEffect
extends PanelContainer
## Formats supplied metrics: NEW cards display clean initial stats; UPGRADES display A→B deltas.

@onready var _icon: TextureRect = $Margin/Row/Icon
@onready var _value: Label = $Margin/Row/Value


func present(data: Dictionary, icon: Texture2D, fallback: String,
		show_secondary: bool = false) -> void:
	_icon.texture = icon
	_icon.visible = false
	var acquired: bool = bool(data.get("acquired", false))
	var primary: Dictionary = data.get("primary", {})
	_value.text = _format_metric(primary, acquired) \
		if not primary.is_empty() else fallback
	var secondary: Dictionary = data.get("secondary", {})
	var detail: String = _value.text
	if not secondary.is_empty():
		var sec_before: float = float(secondary.get("before", 0.0))
		var sec_after: float = float(secondary.get("after", 0.0))
		if acquired or not is_equal_approx(sec_before, sec_after):
			detail += "\n" + _format_metric(secondary, acquired)
			if show_secondary:
				_value.text = detail
	tooltip_text = str(data.get("scope", ""))
	accessibility_name = detail


func _format_metric(metric: Dictionary, acquired: bool) -> String:
	var unit: String = str(metric.get("unit", ""))
	var precise: bool = unit == "秒" or unit == "/秒"
	var prefix: String = str(metric.get("prefix", ""))
	var after: String = prefix + _number(float(metric.get("after", 0.0)), precise)
	var before: String = prefix + _number(float(metric.get("before", 0.0)), precise)
	var values: String = after if acquired else (before + "→" + after)
	return str(metric.get("label", "")) + " " + values + unit


func _number(value: float, precise: bool) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	if precise and not is_equal_approx(value * 10.0, roundf(value * 10.0)):
		return "%.2f" % value
	return "%.1f" % value
