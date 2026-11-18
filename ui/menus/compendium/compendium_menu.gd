extends Control
## 守夜图鉴与成就界面：提供【超武合成配方】、【暗影魔物生态】与【守夜里程碑成就】三栏查阅。

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"

const ACHIEVEMENT_ENTRIES: Array[Dictionary] = [
	{"id": &"ach_first_watch", "title": "初燃提灯 (+10 火种)", "desc": "完成首次守夜出征"},
	{"id": &"ach_slayer_100", "title": "暗影猎手 (+15 火种)", "desc": "生涯累计击杀 100 只暗影魔物"},
	{"id": &"ach_brazier_keeper", "title": "巡火司灯 (+15 火种)", "desc": "生涯累计点燃 5 座战场守夜圣火盆"},
	{"id": &"ach_first_evolution", "title": "超武觉醒 (+20 火种)", "desc": "在局内完成任意一把武器的超武进化"},
	{"id": &"ach_colossus_bane", "title": "巨像陨落 (+25 火种)", "desc": "击败首领【暮光巨像】或【永夜大主教】"},
	{"id": &"ach_dawn_victor", "title": "黎明守望者 (+30 火种)", "desc": "首次成功撑到黎明降临取得守夜胜利"},
	{"id": &"ach_abyss_conqueror", "title": "深渊破晓 (+40 火种)", "desc": "在【深渊回廊】地图取得守夜胜利"},
	{"id": &"ach_nightmare_master", "title": "极夜主宰 (+50 火种)", "desc": "在【危级 II · 永夜危境】或更高危级通关"},
]

var _current_tab: int = 0

@onready var _stats_label: Label = %StatsLabel
@onready var _content_label: Label = %ContentLabel
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_show_tab(0)
	_back_button.grab_focus()


func _show_tab(tab_idx: int) -> void:
	_current_tab = tab_idx
	_stats_label.text = (
		"生涯统计 — 累计击杀: %d  |  点燃圣火盆: %d  |  击败首领: %d  |  超武觉醒: %d  |  已解锁成就: %d/8"
		% [
			GameState.total_kills_all_time,
			GameState.braziers_lit_all_time,
			GameState.bosses_defeated_all_time,
			GameState.evolutions_unlocked_all_time,
			GameState.unlocked_achievements.size(),
		]
	)
	if tab_idx == 0:
		_content_label.text = (
			"【超武合成配方（主武器升至 Lv.4 + 持有对应 1 级被动即可自动合成）】\n\n"
			+ "1. 提灯光弹 (Lv.4) + 炽焰核心  ⇒  ★【曜阳圣裁】\n"
			+ "   效果：射程随光圈扩张，发射高伤扇形贯穿圣光弹幕。\n\n"
			+ "2. 余烬环刃 (Lv.4) + 扩光灯芯  ⇒  ★【日冕火轮】\n"
			+ "   效果：环绕火刃增至满编 4 枚，轨道半径锁定为 0.56×当前光圈半径，高速切割。\n\n"
			+ "3. 净火圣环 (Lv.4) + 精炼灯油  ⇒  ★【破晓极光】\n"
			+ "   效果：周期引爆整座光圈，单次命中 ≥3 名敌人恢复生命，每次脉冲额外返还 +4 灯油。\n\n"
			+ "4. 圣银回旋十字 (Lv.4) + 精钢矢  ⇒  ★【审判天轮】\n"
			+ "   效果：向四方同时投出巨型圣银十字，飞至 1.18×光圈外缘后高速折返贯穿。"
		)
	elif tab_idx == 1:
		_content_label.text = (
			"【暗影生态与战场交互图鉴（光圈外敌人减伤 50%，光圈内承受 125%~160% 易伤）】\n\n"
			+ "• 腐化史莱姆：基础暗影魔物，成群结队逼近提灯。\n"
			+ "• 影翼蝙蝠：处于黑暗中移速激增 1.35x，踏入光圈后被强光压制减速。\n"
			+ "• 噬光幽魂：接触守夜人时直接吸取 6.0 点灯油，迅速压缩视野。\n"
			+ "• 深渊传令官：中后期精英，兼具暗处加速 (1.25x) 与蚀光吸油 (5.0)。\n"
			+ "• 首领 · 暮光巨像：周期性发动 2.4x 移速蓄力冲锋，击败掉落【圣物宝箱】。\n"
			+ "• 终局首领 · 永夜大主教：每 5 秒释放永夜黑雾，抽取 360m 内玩家 9.0 点灯油。\n"
			+ "• 战场机关 · 守夜圣火盆：分布于战场四角，触碰点燃恢复 +22 灯油/+8 生命并震爆清场。"
		)
	else:
		var lines: Array[String] = ["【守夜里程碑成就（达成时自动发放永久灵魂火种奖励）】\n"]
		for entry in ACHIEVEMENT_ENTRIES:
			var aid: StringName = entry["id"] as StringName
			var unlocked: bool = GameState.is_achievement_unlocked(aid)
			var mark: String = "✅ [已达成]" if unlocked else "⬜ [未达成]"
			lines.append("%s %s — %s" % [mark, str(entry["title"]), str(entry["desc"])])
		_content_label.text = "\n".join(lines)


func _on_recipes_tab_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	_show_tab(0)


func _on_bestiary_tab_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	_show_tab(1)


func _on_achievements_tab_pressed() -> void:
	AudioManager.play_sfx(&"ui_click")
	_show_tab(2)


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
