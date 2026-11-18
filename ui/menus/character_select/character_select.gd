extends Control
## 出征整备界面：支持 3 名守夜人角色解锁/切换、2 张地图选择与 3 阶守夜危级难度切换。

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"
const RUN_SCENE: String = "res://game/run.tscn"

@onready var _embers_label: Label = %EmbersLabel
@onready var _char_button_1: Button = %CharButton1
@onready var _char_button_2: Button = %CharButton2
@onready var _char_button_3: Button = %CharButton3
@onready var _char_desc_label: Label = %CharDescLabel
@onready var _stage_button_1: Button = %StageButton1
@onready var _stage_button_2: Button = %StageButton2
@onready var _stage_desc_label: Label = %StageDescLabel
@onready var _difficulty_button: Button = %DifficultyButton
@onready var _launch_button: Button = %LaunchButton


func _ready() -> void:
	_refresh_ui()
	_launch_button.grab_focus()


func _refresh_ui() -> void:
	_embers_label.text = "可用灵魂火种: %d" % GameState.total_soul_embers
	var char_buttons: Array[Button] = [_char_button_1, _char_button_2, _char_button_3]
	for i in range(char_buttons.size()):
		var btn: Button = char_buttons[i]
		if i >= GameState.CHARACTERS.size():
			btn.visible = false
			continue
		var ch: CharacterData = GameState.CHARACTERS[i]
		btn.icon = ch.sprite_texture
		var unlocked: bool = GameState.is_character_unlocked(ch.id)
		var is_sel: bool = (GameState.selected_character_id == ch.id)
		if is_sel:
			btn.text = "★ %s [已出战]" % ch.display_name
			btn.disabled = false
		elif unlocked:
			btn.text = "%s [点击切换]" % ch.display_name
			btn.disabled = false
		else:
			btn.text = "🔒 %s [解锁需 %d 灵魂火种]" % [ch.display_name, ch.unlock_cost]
			btn.disabled = (GameState.total_soul_embers < ch.unlock_cost)

	var sel_char: CharacterData = GameState.get_selected_character()
	if sel_char != null:
		_char_desc_label.text = "%s  (生命:%d 移速:%d 光圈:%dm)" % [
			sel_char.description,
			sel_char.max_health,
			roundi(sel_char.move_speed),
			roundi(sel_char.base_light_radius),
		]

	var stage_buttons: Array[Button] = [_stage_button_1, _stage_button_2]
	for i in range(stage_buttons.size()):
		var sbtn: Button = stage_buttons[i]
		if i >= GameState.STAGES.size():
			sbtn.visible = false
			continue
		var stg: StageData = GameState.STAGES[i]
		var s_sel: bool = (GameState.selected_stage_id == stg.id)
		var prefix: String = "★ " if s_sel else ""
		sbtn.text = "%s%s (奖励 %.1fx)" % [prefix, stg.display_name, stg.ember_reward_multiplier]

	var sel_stage: StageData = GameState.get_selected_stage()
	if sel_stage != null:
		_stage_desc_label.text = sel_stage.description
	if _difficulty_button != null:
		_difficulty_button.text = "当前挑战: %s [点击切换]" % GameState.get_difficulty_name()


func _select_or_unlock_character(index: int) -> void:
	if index < 0 or index >= GameState.CHARACTERS.size():
		return
	var ch: CharacterData = GameState.CHARACTERS[index]
	if not GameState.is_character_unlocked(ch.id):
		if not GameState.unlock_character(ch):
			return
		AudioManager.play_sfx(&"level_up", 0.0)
	GameState.selected_character_id = ch.id
	SaveService.save_game()
	_refresh_ui()


func _select_stage(index: int) -> void:
	if index < 0 or index >= GameState.STAGES.size():
		return
	var stg: StageData = GameState.STAGES[index]
	GameState.selected_stage_id = stg.id
	SaveService.save_game()
	_refresh_ui()


func _on_char_1_pressed() -> void:
	_select_or_unlock_character(0)


func _on_char_2_pressed() -> void:
	_select_or_unlock_character(1)


func _on_char_3_pressed() -> void:
	_select_or_unlock_character(2)


func _on_stage_1_pressed() -> void:
	_select_stage(0)


func _on_stage_2_pressed() -> void:
	_select_stage(1)


func _on_difficulty_button_pressed() -> void:
	GameState.selected_difficulty_tier = (GameState.selected_difficulty_tier % 3) + 1
	AudioManager.play_sfx(&"ui_click")
	SaveService.save_game()
	_refresh_ui()


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_launch_button_pressed() -> void:
	var next_seed: int = maxi(1, int(Time.get_ticks_usec() % 2147483647))
	GameState.run_seed = next_seed
	get_tree().change_scene_to_file(RUN_SCENE)
