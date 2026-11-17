extends Control
## Approved main-menu composition. Buttons are real controls; this view owns no profile data.

signal command_requested(action: String, value: String)

@onready var _play: Button = $Actions/Play
@onready var _currency: Label = $Currency/Amount


func _ready() -> void:
	focus_default()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		command_requested.emit("quit", "")
		get_viewport().set_input_as_handled()


func focus_default() -> void:
	_play.grab_focus(true)


func present_profile(stardust: int, shards: int = 0) -> void:
	_currency.text = str(maxi(0, stardust))
	_currency.tooltip_text = "星砂 %d · 灯芯碎片 %d" % [stardust, shards]


func _on_pressed(action: String) -> void:
	command_requested.emit(action, "")
