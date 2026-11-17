extends Control
## 圣所祭坛局外商店：使用永久灵魂火种升级 4 项永久天赋或激活去广告赞助包。

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"

@onready var _embers_label: Label = %EmbersLabel
@onready var _talent_button_1: Button = %TalentButton1
@onready var _talent_button_2: Button = %TalentButton2
@onready var _talent_button_3: Button = %TalentButton3
@onready var _talent_button_4: Button = %TalentButton4
@onready var _remove_ads_button: Button = %RemoveAdsButton


func _ready() -> void:
	_refresh_ui()
	_talent_button_1.grab_focus()


func _refresh_ui() -> void:
	_embers_label.text = "当前可用灵魂火种: %d" % GameState.total_soul_embers
	var buttons: Array[Button] = [
		_talent_button_1,
		_talent_button_2,
		_talent_button_3,
		_talent_button_4,
	]
	for i in range(buttons.size()):
		var btn: Button = buttons[i]
		if i >= GameState.META_TALENTS.size():
			btn.visible = false
			continue
		var talent: MetaTalentData = GameState.META_TALENTS[i]
		var rank: int = GameState.get_meta_talent_rank(talent.id)
		if rank >= talent.max_rank:
			btn.text = "【%s Lv.%d/%d】 %s (已满级)" % [
				talent.title,
				rank,
				talent.max_rank,
				talent.description,
			]
			btn.disabled = true
		else:
			var cost: int = talent.get_cost_for_rank(rank)
			btn.text = "【%s Lv.%d/%d】 %s  [消耗 %d 火种]" % [
				talent.title,
				rank,
				talent.max_rank,
				talent.description,
				cost,
			]
			btn.disabled = (GameState.total_soul_embers < cost)
	if GameState.ads_removed:
		_remove_ads_button.text = "守夜赞助包已激活 (永久免广告)"
		_remove_ads_button.disabled = true
	else:
		_remove_ads_button.text = "守夜赞助包：永久免除激励广告并获赠 +50 灵魂火种"
		_remove_ads_button.disabled = false


func _buy_index(index: int) -> void:
	if index < 0 or index >= GameState.META_TALENTS.size():
		return
	var talent: MetaTalentData = GameState.META_TALENTS[index]
	if GameState.buy_meta_talent(talent):
		AudioManager.play_sfx(&"level_up", 0.0)
		_refresh_ui()


func _on_talent_1_pressed() -> void:
	_buy_index(0)


func _on_talent_2_pressed() -> void:
	_buy_index(1)


func _on_talent_3_pressed() -> void:
	_buy_index(2)


func _on_talent_4_pressed() -> void:
	_buy_index(3)


func _on_remove_ads_button_pressed() -> void:
	if GameState.ads_removed:
		return
	GameState.ads_removed = true
	GameState.grant_bonus_meta_embers(50)
	AudioManager.play_sfx(&"level_up", 0.0)
	_refresh_ui()


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
