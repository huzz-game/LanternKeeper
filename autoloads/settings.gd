extends Node
## 用户设置持久化（ConfigFile -> user://settings.cfg）：涵盖音量、震屏强度、飘字开关、光敏保护、全屏与虚拟摇杆。

const SETTINGS_PATH: String = "user://settings.cfg"

var master_volume: float = 0.85
var sfx_volume: float = 0.85
var music_volume: float = 0.70
var screen_shake_scale: float = 1.0
var show_damage_numbers: bool = true
var reduce_flashing: bool = false
var fullscreen: bool = false
var always_show_touch_controls: bool = false


func _ready() -> void:
	load_settings()
	apply_all()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(SETTINGS_PATH)
	if err != OK:
		return
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.70)), 0.0, 1.0)
	screen_shake_scale = clampf(float(cfg.get_value("gameplay", "screen_shake_scale", 1.0)), 0.0, 1.0)
	show_damage_numbers = bool(cfg.get_value("gameplay", "show_damage_numbers", true))
	reduce_flashing = bool(cfg.get_value("gameplay", "reduce_flashing", false))
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	always_show_touch_controls = bool(cfg.get_value("input", "always_show_touch_controls", false))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("gameplay", "screen_shake_scale", screen_shake_scale)
	cfg.set_value("gameplay", "show_damage_numbers", show_damage_numbers)
	cfg.set_value("gameplay", "reduce_flashing", reduce_flashing)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("input", "always_show_touch_controls", always_show_touch_controls)
	cfg.save(SETTINGS_PATH)


func apply_all() -> void:
	_apply_bus_volume(&"Master", master_volume)
	_apply_bus_volume(&"SFX", sfx_volume)
	_apply_bus_volume(&"Music", music_volume)
	if DisplayServer.get_name() != "headless":
		var mode: DisplayServer.WindowMode = (
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		)
		DisplayServer.window_set_mode(mode)


func set_master_volume(val: float) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	_apply_bus_volume(&"Master", master_volume)
	save_settings()


func set_sfx_volume(val: float) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	_apply_bus_volume(&"SFX", sfx_volume)
	save_settings()


func set_music_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	_apply_bus_volume(&"Music", music_volume)
	save_settings()


func set_screen_shake_scale(val: float) -> void:
	screen_shake_scale = clampf(val, 0.0, 1.0)
	save_settings()


func set_show_damage_numbers(enabled: bool) -> void:
	show_damage_numbers = enabled
	save_settings()


func set_reduce_flashing(enabled: bool) -> void:
	reduce_flashing = enabled
	save_settings()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	apply_all()
	save_settings()


func set_always_show_touch_controls(enabled: bool) -> void:
	always_show_touch_controls = enabled
	save_settings()


func _apply_bus_volume(bus_name: StringName, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))
