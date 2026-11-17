extends Control
## Stateless settings view. The host supplies values and handles every command.

signal command_requested(action: String, value: String)

@onready var _master: Control = %Master
@onready var _music: Control = %Music
@onready var _effects: Control = %Effects
@onready var _shake: Control = %Shake
@onready var _flash: Control = %Flash
@onready var _fullscreen: Control = %Fullscreen
@onready var _guidance: Control = %Guidance


func _ready() -> void:
	if get_tree().current_scene == self:
		fill({
			"master": Settings.master_volume, "music": Settings.music_volume,
			"effects": Settings.sfx_volume, "shake": Settings.screen_shake_scale,
			"flash": Settings.reduce_flashing, "fullscreen": Settings.fullscreen,
			"guidance": Settings.first_night_guidance
		})
		focus_default()


func _unhandled_input(event: InputEvent) -> void:
	# Embedded instances leave layered navigation to the owning controller.
	if get_tree().current_scene != self or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_on_pressed("settings_back")


func fill(data: Dictionary) -> void:
	for row: Control in [_master, _music, _effects, _shake, _flash, _fullscreen, _guidance]:
		row.call("fill", data)


func apply_settings(data: Dictionary) -> void:
	fill(data)


func focus_default() -> void:
	_master.call("focus_default")


func get_action_control(action: String) -> Button:
	match action:
		"key_bindings":
			return %KeyBindings as Button
		"settings_back":
			return %Close as Button
	return null


func _on_command_requested(action: String, value: String) -> void:
	command_requested.emit(action, value)


func _on_pressed(action: String) -> void:
	command_requested.emit(action, "")
