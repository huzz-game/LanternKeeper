extends Control
## 主菜单场景脚本：展示局外永久灵魂火种与历史战绩，提供开局、触屏摇杆预览开关与退出。

const RUN_SCENE: String = "res://game/run.tscn"

@onready var _meta_info_label: Label = %MetaInfoLabel
@onready var _start_button: Button = %StartButton
@onready var _toggle_touch_button: Button = %ToggleTouchButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	get_tree().paused = false
	_refresh_meta_info()
	_refresh_touch_button()
	if OS.has_feature("ios") or OS.has_feature("web"):
		_quit_button.visible = false
	_start_button.grab_focus()


func _refresh_meta_info() -> void:
	var best_sec: int = roundi(GameState.best_survival_time)
	_meta_info_label.text = (
		"灵魂火种: %d  |  已守夜: %d 局  |  最佳存活: %02d:%02d"
		% [
			GameState.total_soul_embers,
			GameState.runs_played,
			floori(float(best_sec) / 60.0),
			best_sec % 60,
		]
	)


func _refresh_touch_button() -> void:
	var state_str: String = "开" if Settings.always_show_touch_controls else "关"
	_toggle_touch_button.text = "触屏摇杆预览: %s" % state_str


func _on_start_button_pressed() -> void:
	var next_seed: int = maxi(1, int(Time.get_ticks_usec() % 2147483647))
	GameState.run_seed = next_seed
	get_tree().change_scene_to_file(RUN_SCENE)


func _on_toggle_touch_button_pressed() -> void:
	Settings.set_always_show_touch_controls(not Settings.always_show_touch_controls)
	_refresh_touch_button()


func _on_quit_button_pressed() -> void:
	get_tree().quit()
