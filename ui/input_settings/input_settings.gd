extends Control
## Keyboard rebinding overlay. The application owns pause/resume and opening it.

signal closed

var _capturing: StringName = &""
var _buttons: Dictionary[StringName, Button] = {}

@onready var status: Label = %Status
@onready var up_button: Button = %MoveUp
@onready var down_button: Button = %MoveDown
@onready var left_button: Button = %MoveLeft
@onready var right_button: Button = %MoveRight
@onready var flare_button: Button = %Flare
@onready var ultimate_button: Button = %Ultimate
@onready var pause_button: Button = %Pause


func _ready() -> void:
	_buttons = {
		&"move_up": up_button, &"move_down": down_button,
		&"move_left": left_button, &"move_right": right_button,
		&"flare": flare_button, &"ultimate": ultimate_button, &"pause": pause_button
	}
	_refresh()
	if visible:
		up_button.grab_focus()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _capturing.is_empty():
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_on_back_pressed()
		return
	# Swallow both press and release during capture, so the paused game cannot react.
	get_viewport().set_input_as_handled()
	if not event is InputEventKey:
		if event.is_action_pressed("ui_cancel"):
			_cancel_capture()
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
		_cancel_capture()
		return
	if key.alt_pressed or key.ctrl_pressed or key.meta_pressed or key.shift_pressed:
		status.text = "请选择单个按键，不使用组合键。Esc 取消。"
		return
	var code: int = key.physical_keycode if key.physical_keycode else key.keycode
	var error: String = Settings.rebind_key(_capturing, code)
	if not error.is_empty():
		status.text = error
		return
	var action: StringName = _capturing
	_capturing = &""
	_refresh()
	status.text = "已保存：%s → %s" % [Settings.ACTION_LABELS[action], Settings.key_label(action)]
	_buttons[action].grab_focus()


func open() -> void:
	_capturing = &""
	_refresh()
	status.text = "选择要修改的操作，再按一个新按键。"
	show()
	up_button.grab_focus()


func _refresh() -> void:
	for action: StringName in _buttons:
		_buttons[action].text = Settings.key_label(action)


func _on_binding_pressed(action: StringName) -> void:
	_capturing = action
	_refresh()
	_buttons[action].text = "等待按键…"
	status.text = "正在修改「%s」 · Esc 取消" % Settings.ACTION_LABELS[action]


func _cancel_capture() -> void:
	var action: StringName = _capturing
	_capturing = &""
	_refresh()
	status.text = "已取消，原按键保持不变。"
	_buttons[action].grab_focus()


func _on_reset_pressed() -> void:
	_capturing = &""
	if Settings.reset_keyboard():
		status.text = "已恢复默认键盘设置，手柄设置保持不变。"
	else:
		status.text = "恢复失败，请检查磁盘空间与权限。"
	_refresh()


func _on_back_pressed() -> void:
	if not _capturing.is_empty():
		_cancel_capture()
		return
	_capturing = &""
	hide()
	closed.emit()
