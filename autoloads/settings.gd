extends Node
## 用户设置持久化（ConfigFile -> user://settings.cfg）：涵盖音量、震屏强度、飘字开关、光敏保护、全屏与虚拟摇杆。

const SETTINGS_PATH: String = "user://settings.cfg"
const REBIND_ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right", &"flare", &"ultimate", &"pause"
]
const ACTION_LABELS: Dictionary[StringName, String] = {
	&"move_up": "向上移动", &"move_down": "向下移动", &"move_left": "向左移动",
	&"move_right": "向右移动", &"flare": "主动灯术", &"ultimate": "大招", &"pause": "暂停"
}

var master_volume: float = 0.85
var sfx_volume: float = 0.85
var music_volume: float = 0.70
var screen_shake_scale: float = 1.0
var show_damage_numbers: bool = true
var reduce_flashing: bool = false
var fullscreen: bool = false
var always_show_touch_controls: bool = false
var first_night_guidance: bool = true
var keyboard_bindings: Dictionary[StringName, int] = {}
var _default_keys: Dictionary[StringName, Array] = {}


func _ready() -> void:
	load_settings()
	apply_all()


func load_settings(path: String = SETTINGS_PATH) -> void:
	_capture_default_keys()
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(path)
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
	first_night_guidance = bool(cfg.get_value("gameplay", "first_night_guidance", true))
	_load_keyboard_bindings(cfg)


func save_settings(path: String = SETTINGS_PATH) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("gameplay", "screen_shake_scale", screen_shake_scale)
	cfg.set_value("gameplay", "show_damage_numbers", show_damage_numbers)
	cfg.set_value("gameplay", "reduce_flashing", reduce_flashing)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("input", "always_show_touch_controls", always_show_touch_controls)
	cfg.set_value("gameplay", "first_night_guidance", first_night_guidance)
	for action: StringName in keyboard_bindings:
		cfg.set_value("keyboard", str(action), keyboard_bindings[action])
	return cfg.save(path) == OK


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


func set_first_night_guidance(enabled: bool) -> bool:
	var previous: bool = first_night_guidance
	first_night_guidance = enabled
	if save_settings():
		return true
	first_night_guidance = previous
	return false


## Only keyboard events are replaced; analog sticks and controller buttons survive.
## Returns a player-facing error, or an empty string on success.
func rebind_key(action: StringName, code: int, persist: bool = true) -> String:
	_capture_default_keys()
	if not REBIND_ACTIONS.has(action) or not _valid_key(code):
		return "请选择普通按键，Esc 用于取消。"
	var conflict: StringName = key_conflict(action, code)
	if not conflict.is_empty():
		return "此键已用于「%s」，请先修改该操作。" % ACTION_LABELS[conflict]
	var previous: Array[InputEvent] = InputMap.action_get_events(action)
	var old_bindings: Dictionary[StringName, int] = keyboard_bindings.duplicate()
	keyboard_bindings[action] = code
	_replace_keyboard(action, [code])
	if persist and not save_settings():
		keyboard_bindings = old_bindings
		_erase_keyboard(action)
		for event: InputEvent in previous:
			if event is InputEventKey:
				InputMap.action_add_event(action, event)
		return "按键未保存，请检查磁盘空间与权限。"
	return ""


func key_conflict(action: StringName, code: int) -> StringName:
	for other: StringName in REBIND_ACTIONS:
		if other == action:
			continue
		for event: InputEvent in InputMap.action_get_events(other):
			if event is InputEventKey:
				var key: InputEventKey = event as InputEventKey
				if int(key.physical_keycode) == code or int(key.keycode) == code:
					return other
	return &""


func key_label(action: StringName) -> String:
	var names: PackedStringArray = PackedStringArray()
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key: InputEventKey = event as InputEventKey
			var code: int = key.physical_keycode if key.physical_keycode else key.keycode
			names.append(OS.get_keycode_string(code as Key))
	return " / ".join(names)


func reset_keyboard(persist: bool = true) -> bool:
	_capture_default_keys()
	var previous: Dictionary[StringName, int] = keyboard_bindings.duplicate()
	keyboard_bindings.clear()
	if persist and not save_settings():
		keyboard_bindings = previous
		return false
	for action: StringName in REBIND_ACTIONS:
		_replace_keyboard(action, _default_keys[action])
	return true


func _capture_default_keys() -> void:
	if not _default_keys.is_empty():
		return
	for action: StringName in REBIND_ACTIONS:
		var keys: Array[int] = []
		var config: Dictionary = ProjectSettings.get_setting("input/" + str(action), {})
		var events: Array = config.get("events", [])
		for event: InputEvent in events:
			if event is InputEventKey:
				var key: InputEventKey = event as InputEventKey
				keys.append(key.physical_keycode if key.physical_keycode else key.keycode)
		_default_keys[action] = keys


func _load_keyboard_bindings(cfg: ConfigFile) -> void:
	var candidates: Dictionary[StringName, int] = {}
	for action: StringName in REBIND_ACTIONS:
		if not cfg.has_section_key("keyboard", str(action)):
			continue
		var value: Variant = cfg.get_value("keyboard", str(action))
		if not value is int or not _valid_key(int(value)):
			reset_keyboard(false)
			return
		candidates[action] = int(value)
	var used: Dictionary[int, StringName] = {}
	for action: StringName in REBIND_ACTIONS:
		var keys: Array = [candidates[action]] if candidates.has(action) else _default_keys[action]
		for code: int in keys:
			if used.has(code):
				reset_keyboard(false)
				return
			used[code] = action
	reset_keyboard(false)
	keyboard_bindings = candidates
	for action: StringName in candidates:
		_replace_keyboard(action, [candidates[action]])


func _valid_key(code: int) -> bool:
	if code in [KEY_ESCAPE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]:
		return false
	return (code >= KEY_SPACE and code <= KEY_ASCIITILDE) \
		or (code >= KEY_TAB and code <= KEY_F35) \
		or (code >= KEY_KP_MULTIPLY and code <= KEY_KP_9)


func _erase_keyboard(action: StringName) -> void:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)


func _replace_keyboard(action: StringName, codes: Array) -> void:
	Input.action_release(action)
	_erase_keyboard(action)
	for code: int in codes:
		var event: InputEventKey = InputEventKey.new()
		event.device = InputEvent.DEVICE_ID_KEYBOARD
		event.physical_keycode = code as Key
		InputMap.action_add_event(action, event)


func _apply_bus_volume(bus_name: StringName, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))
