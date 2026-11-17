extends Control
## 主菜单场景脚本：展示局外永久灵魂火种与历史战绩，提供出征整备、圣所祭坛、守夜典籍、游戏设置与退出。

const CHAR_SELECT_SCENE: String = "res://ui/menus/character_select/character_select.tscn"
const META_SHOP_SCENE: String = "res://ui/menus/meta_shop/meta_shop.tscn"
const COMPENDIUM_SCENE: String = "res://ui/menus/compendium/compendium_menu.tscn"
const OPTIONS_SCENE: String = "res://ui/menus/options/options_menu.tscn"

@onready var _meta_info_label: Label = %MetaInfoLabel
@onready var _start_button: Button = %StartButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	AudioManager.play_bgm(&"sanctuary")
	AudioManager.set_music_pitch(1.0)
	_refresh_meta_info()
	if OS.has_feature("ios") or OS.has_feature("web"):
		_quit_button.visible = false
	_start_button.grab_focus()


func _refresh_meta_info() -> void:
	var best_sec: int = roundi(GameState.best_survival_time)
	var cur_char: CharacterData = GameState.get_selected_character()
	var char_name: String = cur_char.display_name if cur_char != null else "提灯守夜人"
	_meta_info_label.text = (
		"灵魂火种: %d  |  已守夜: %d 局  |  最佳: %02d:%02d  |  成就: %d/8\n当前出战: %s"
		% [
			GameState.total_soul_embers,
			GameState.runs_played,
			floori(float(best_sec) / 60.0),
			best_sec % 60,
			GameState.unlocked_achievements.size(),
			char_name,
		]
	)


func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file(CHAR_SELECT_SCENE)


func _on_meta_shop_button_pressed() -> void:
	get_tree().change_scene_to_file(META_SHOP_SCENE)


func _on_compendium_button_pressed() -> void:
	get_tree().change_scene_to_file(COMPENDIUM_SCENE)


func _on_options_button_pressed() -> void:
	get_tree().change_scene_to_file(OPTIONS_SCENE)


func _on_quit_button_pressed() -> void:
	get_tree().quit()
