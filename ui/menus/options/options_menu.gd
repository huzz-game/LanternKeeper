class_name OptionsMenu
extends Control
## 游戏设置面板：支持作为独立菜单场景打开，或作为暂停菜单内的叠加层打开（process_mode = ALWAYS）。

signal closed

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"

@export var is_overlay: bool = false

var _syncing: bool = false

@onready var _master_slider: HSlider = %MasterSlider
@onready var _master_value_label: Label = %MasterValueLabel
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_value_label: Label = %SfxValueLabel
@onready var _music_slider: HSlider = %MusicSlider
@onready var _music_value_label: Label = %MusicValueLabel
@onready var _shake_slider: HSlider = %ShakeSlider
@onready var _shake_value_label: Label = %ShakeValueLabel
@onready var _damage_number_check: CheckButton = %DamageNumberCheck
@onready var _reduce_flash_check: CheckButton = %ReduceFlashCheck
@onready var _touch_controls_check: CheckButton = %TouchControlsCheck
@onready var _fullscreen_check: CheckButton = %FullscreenCheck
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	refresh_from_settings()
	if OS.has_feature("mobile") or OS.has_feature("web"):
		_fullscreen_check.visible = false
	if visible:
		_back_button.grab_focus()


func open_overlay() -> void:
	refresh_from_settings()
	visible = true
	_back_button.grab_focus()


func refresh_from_settings() -> void:
	_syncing = true
	_master_slider.value = Settings.master_volume
	_sfx_slider.value = Settings.sfx_volume
	_music_slider.value = Settings.music_volume
	_shake_slider.value = Settings.screen_shake_scale
	_damage_number_check.button_pressed = Settings.show_damage_numbers
	_reduce_flash_check.button_pressed = Settings.reduce_flashing
	_touch_controls_check.button_pressed = Settings.always_show_touch_controls
	_fullscreen_check.button_pressed = Settings.fullscreen
	_update_percent_labels()
	_syncing = false


func _update_percent_labels() -> void:
	_master_value_label.text = "%d%%" % roundi(Settings.master_volume * 100.0)
	_sfx_value_label.text = "%d%%" % roundi(Settings.sfx_volume * 100.0)
	_music_value_label.text = "%d%%" % roundi(Settings.music_volume * 100.0)
	_shake_value_label.text = "%d%%" % roundi(Settings.screen_shake_scale * 100.0)


func _on_master_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_master_volume(value)
	_update_percent_labels()


func _on_sfx_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_sfx_volume(value)
	_update_percent_labels()


func _on_music_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_music_volume(value)
	_update_percent_labels()


func _on_shake_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_screen_shake_scale(value)
	_update_percent_labels()


func _on_damage_number_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	Settings.set_show_damage_numbers(toggled_on)


func _on_reduce_flash_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	Settings.set_reduce_flashing(toggled_on)


func _on_touch_controls_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	Settings.set_always_show_touch_controls(toggled_on)


func _on_fullscreen_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	Settings.set_fullscreen(toggled_on)


func _on_back_button_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	if is_overlay:
		visible = false
		closed.emit()
		return
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
