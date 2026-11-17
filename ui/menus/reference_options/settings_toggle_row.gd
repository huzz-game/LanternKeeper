extends HBoxContainer
## Boolean settings view row. The host owns persistence and side effects.

signal command_requested(action: String, value: String)

@export var action: String = "flash"

@onready var toggle: CheckButton = $Toggle
@onready var _on_glow: TextureRect = $Toggle/OnGlow
@onready var _on_text: Label = $Toggle/OnText
@onready var _off_text: Label = $Toggle/OffText


func _ready() -> void:
	_refresh_state()
	if get_tree().current_scene == self:
		focus_default()


func fill(data: Dictionary) -> void:
	toggle.set_pressed_no_signal(bool(data.get(action, toggle.button_pressed)))
	_refresh_state()


func focus_default() -> void:
	toggle.grab_focus()


func _on_toggled(enabled: bool) -> void:
	if not is_node_ready():
		return
	_refresh_state()
	command_requested.emit(action, "1" if enabled else "0")


func _refresh_state() -> void:
	toggle.text = ""
	toggle.accessibility_name = "开启" if toggle.button_pressed else "关闭"
	_on_glow.visible = toggle.button_pressed
	_on_text.visible = toggle.button_pressed
	_off_text.visible = not toggle.button_pressed
