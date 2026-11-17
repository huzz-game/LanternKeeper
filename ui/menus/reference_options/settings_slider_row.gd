extends VBoxContainer
## Settings view row: silent data fill and user-intent output only.

signal command_requested(action: String, value: String)

@export var action: String = "master"

@onready var slider: HSlider = $Slider
@onready var percentage: Label = $Heading/Percentage


func _ready() -> void:
	_refresh_percentage()
	if get_tree().current_scene == self:
		focus_default()


func fill(data: Dictionary) -> void:
	slider.set_value_no_signal(clampf(float(data.get(action, slider.value)), 0.0, 1.0))
	_refresh_percentage()


func focus_default() -> void:
	slider.grab_focus()


func _on_value_changed(value: float) -> void:
	if not is_node_ready():
		return
	_refresh_percentage()
	command_requested.emit(action, str(value))


func _refresh_percentage() -> void:
	percentage.text = "%d%%" % roundi(slider.value * 100.0)
