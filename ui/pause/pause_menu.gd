extends CanvasLayer
## 暂停叠加菜单：process_mode 为 ALWAYS，支持继续、打开内嵌设置面板、重开、返回主菜单。

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"
const RUN_SCENE: String = "res://game/run.tscn"

var _paused_by_self: bool = false

@onready var _resume_button: Button = %ResumeButton
@onready var _options_overlay: OptionsMenu = %OptionsOverlay


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false


func open_pause() -> void:
	if visible:
		return
	visible = true
	if _options_overlay != null:
		_options_overlay.visible = false
	get_tree().paused = true
	_paused_by_self = true
	EventBus.pause_toggled.emit(true)
	_resume_button.grab_focus()


func close_pause() -> void:
	if not visible:
		return
	if _options_overlay != null:
		_options_overlay.visible = false
	visible = false
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false
	EventBus.pause_toggled.emit(false)


func _on_resume_button_pressed() -> void:
	close_pause()


func _on_options_button_pressed() -> void:
	if _options_overlay != null:
		_options_overlay.open_overlay()


func _on_options_overlay_closed() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method(&"refresh_touch_controls"):
		parent_node.call(&"refresh_touch_controls")
	_resume_button.grab_focus()


func _on_restart_button_pressed() -> void:
	close_pause()
	get_tree().change_scene_to_file(RUN_SCENE)


func _on_main_menu_button_pressed() -> void:
	close_pause()
	GameState.is_run_active = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
