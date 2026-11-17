extends Node
## 应用控制器：场景内静态信号由 tscn 连接，UI 不直接写模型。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")

var session: NightSession
var page: String = "menu"
var selected_hero: String = "ah_ying"
var selected_map: String = "meadow"
var selected_depth: int = 1
var long_night: bool = false
var _choices: Array[Dictionary] = []
var _settings_origin: String = "menu"
var _last_victory: bool = false
var _hud_left: float = 0.0

@onready var world: NightWorld = $NightWorld
@onready var ui: NightShell = $UI/NightShell


func _ready() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	world.stop()
	_refresh_profile()
	ui.show_page("menu")
	AudioManager.play_bgm(&"flowers")
	if not NightProfile.last_error.is_empty():
		ui.status.text = NightProfile.last_error


func _exit_tree() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and page == "hud":
		_pause()


func _process(delta: float) -> void:
	if session == null:
		return
	_hud_left -= delta
	if _hud_left > 0.0:
		return
	_hud_left = 0.1
	var minutes: int = floori(session.elapsed / 60.0)
	var seconds: int = int(session.elapsed) % 60
	var build: String = _build_description()
	ui.update_hud({"health": session.health, "max_health": session.max_health(),
		"fuel": session.fuel, "max_fuel": session.max_fuel(), "xp": session.xp,
		"xp_required": NightSession.xp_required(session.level), "dawn": session.dawn,
		"stats": "Lv.%d     花开 %d%%     %02d:%02d     净化 %d" \
			% [session.level, roundi(world.field.ratio() * 100), minutes, seconds, session.kills],
		"build": build, "skill": "%s  %s" % [str(session.character.active),
			"Space / X" if world.active_left <= 0.0 else "%.1fs" % world.active_left],
		"skill_ready": page == "hud" and world.active_left <= 0.0 and session.fuel >= 20.0,
		"ultimate": "%s  %s" % [str(session.character.ultimate),
			"Q / Y" if session.charge >= CONTENT.ultimate_charge \
			else "%d%%" % roundi(session.charge / CONTENT.ultimate_charge * 100)],
		"ultimate_ready": page == "hud" and session.charge >= CONTENT.ultimate_charge,
		"boss_hp": world.boss_hp, "boss_max": world.boss_max, "boss_name": world.boss_name})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if page == "hud":
			_pause()
		elif page == "pause":
			_resume()
		elif page == "settings":
			_on_command_requested("settings_back", "")
		elif page in ["prepare", "shop", "codex"]:
			_show_menu()
		get_viewport().set_input_as_handled()
	elif page == "hud" and event.is_action_pressed(&"flare"):
		world.use_active()
		get_viewport().set_input_as_handled()
	elif page == "hud" and event.is_action_pressed(&"ultimate"):
		world.use_ultimate()
		get_viewport().set_input_as_handled()


func _on_command_requested(action: String, value: String) -> void:
	match action:
		"prepare":
			_show_prepare()
		"menu":
			_show_menu()
		"hero":
			if NightProfile.unlocked.has(value) or NightProfile.unlock_character(value):
				selected_hero = value
			else:
				ui.post_notice("击败夜魇获得灯芯碎片，解锁更多灯灵")
			_show_prepare()
		"map":
			if NightProfile.wins > 0:
				selected_map = "crystal" if selected_map == "meadow" else "meadow"
				selected_depth = 1
			else:
				ui.post_notice("迎来一次黎明后，晶石洞开放")
			_show_prepare()
		"depth":
			selected_depth = selected_depth % int(NightProfile.depths.get(selected_map, 1)) + 1
			_show_prepare()
		"mode":
			long_night = not long_night
			_show_prepare()
		"start":
			start_run()
		"shop":
			_show_shop()
		"buy":
			if NightProfile.buy_building(value):
				AudioManager.play_sfx(&"level_up", 0.0)
				ui.post_notice("萤乡又亮起了一扇窗")
			_show_shop()
		"codex":
			_show_codex()
		"pause":
			_pause()
		"resume":
			_resume()
		"settings":
			_settings_origin = page
			page = "settings"
			ui.fill_settings({"master": Settings.master_volume, "music": Settings.music_volume,
				"effects": Settings.sfx_volume, "shake": Settings.screen_shake_scale,
				"flash": Settings.reduce_flashing, "fullscreen": Settings.fullscreen})
			ui.show_page("settings", _settings_origin == "pause")
		"settings_back":
			if _settings_origin == "pause":
				_pause()
			else:
				_show_menu()
		"master":
			Settings.set_master_volume(float(value))
		"music":
			Settings.set_music_volume(float(value))
		"effects":
			Settings.set_sfx_volume(float(value))
		"shake":
			Settings.set_screen_shake_scale(float(value))
		"flash":
			Settings.set_reduce_flashing(value == "1")
		"fullscreen":
			Settings.set_fullscreen(value == "1")
		"active":
			world.use_active()
		"ultimate":
			world.use_ultimate()
		"upgrade":
			var index: int = int(value)
			if page == "upgrade" and index >= 0 and index < _choices.size():
				session.apply_choice(_choices[index])
				AudioManager.play_sfx(&"level_up", 0.0)
				_continue_after_choice()
		"reroll":
			if page == "upgrade" and session.rerolls > 0:
				session.rerolls -= 1
				_on_choices_requested()
		"skip":
			if page == "upgrade":
				session.pending_levels = maxi(0, session.pending_levels - 1)
				session.fuel = minf(session.max_fuel(), session.fuel + 10.0)
				_continue_after_choice()
		"revive":
			if page == "result" and world.revive():
				_resume()
		"return", "retry":
			if page == "result":
				NightProfile.settle(session, _last_victory)
				if action == "retry":
					start_run()
				else:
					_show_menu()
		"abandon":
			if session != null:
				_show_result(false, false)
		"photo":
			_save_flower_map()
		"quit":
			NightProfile.save_profile()
			get_tree().quit()
	_refresh_profile()


func start_run(seed_override: int = 0) -> void:
	get_tree().paused = false
	session = NightSession.new()
	var seed_value: int = seed_override if seed_override != 0 else Time.get_ticks_usec()
	session.setup(CONTENT, selected_hero, NightProfile.buildings, seed_value)
	session.map_id = selected_map
	session.depth = selected_depth
	session.long_night = long_night
	page = "hud"
	ui.show_page("hud", true)
	world.start(session)
	_hud_left = 0.0


func _show_menu() -> void:
	get_tree().paused = false
	world.stop()
	page = "menu"
	ui.show_page("menu")
	_refresh_profile()


func _refresh_profile() -> void:
	ui.currency.text = "✦ %d 星砂     ◇ %d 灯芯碎片" % [NightProfile.stardust, NightProfile.shards]
	ui.status.text = "灯守 · v0.5.0  |  WASD / 手柄移动 · Space 灯术 · Q 大招" \
		if NightProfile.last_error.is_empty() else NightProfile.last_error


func _show_prepare() -> void:
	page = "prepare"
	var cards: Array[Dictionary] = []
	for entry: Dictionary in CONTENT.characters:
		var owned: bool = NightProfile.unlocked.has(str(entry.id))
		var label: String = str(entry.name) + ("  ✓" if str(entry.id) == selected_hero else "")
		cards.append({"id": entry.id, "heading": label, "body": str(entry.subtitle) + "\n" \
			+ (str(entry.passive) if owned else "解锁  ◇ %d" % int(entry.cost))})
	ui.populate(ui.hero_cards, cards, "hero")
	var character: Dictionary = CONTENT.find_entry(CONTENT.characters, selected_hero)
	ui.character_detail.text = "%s · %s\nSpace  %s     Q  %s" \
		% [str(character.name), str(character.passive), str(character.active), str(character.ultimate)]
	ui.map_button.text = ("萤火草坡" if selected_map == "meadow" else "晶石洞") + "  ↔"
	ui.depth_button.text = "夜深 %d  ↻" % selected_depth
	ui.mode_button.text = "长夜  ↔" if long_night else "标准夜  ↔"
	ui.show_page("prepare")


func _show_shop() -> void:
	page = "shop"
	var cards: Array[Dictionary] = []
	for entry: Dictionary in CONTENT.buildings:
		var rank: int = int(NightProfile.buildings.get(str(entry.id), 0))
		var cost: int = NightProfile.building_cost(entry)
		var maxed: bool = rank >= int(entry.max)
		cards.append({"id": entry.id, "heading": "%s  %d/%d" % [entry.name, rank, entry.max],
			"body": str(entry.description) + "\n" + ("已点亮" if maxed else "✦ %d" % cost),
			"enabled": not maxed and NightProfile.stardust >= cost and not NightProfile.read_only})
	ui.populate(ui.shop_cards, cards, "buy")
	ui.show_page("shop")


func _show_codex() -> void:
	page = "codex"
	var text: String = "[color=#ffd27a]星座[/color]\n黎明 %d 次 · 圈光 %d 次 · 花海纪录 %d%%\n\n" \
		% [NightProfile.wins, NightProfile.total_loops, roundi(NightProfile.best_bloom * 100)]
	for art: Dictionary in CONTENT.arts:
		if NightProfile.discoveries.has(str(art.id)):
			text += "[color=#ffd27a]%s %s[/color]  %s\n" % [art.icon, art.name, art.description]
			if NightProfile.discoveries.has(str(art.id) + "_awaken"):
				var wick: Dictionary = CONTENT.find_entry(CONTENT.wicks, str(art.wick))
				text += "    %s + %s → %s\n" % [art.name, wick.name, art.awaken]
		else:
			text += "◇  尚未发现\n"
	text += "\n[color=#ffd27a]旅途提示[/color]\n光照开花，花地回复灯火。"
	text += "\n让光迹闭合成圈，圈内开花并净化影团。"
	text += "\n灯术满五级，持有对应灯芯，下次升级就有机会觉醒。"
	text += "\n夜魇出现时黎明暂停；圈住夜魇，净化伤害提升。"
	ui.codex.text = text
	ui.show_page("codex")


func _pause() -> void:
	if session == null:
		return
	world.running = false
	get_tree().paused = true
	page = "pause"
	ui.pause_info.text = "光域 %.0f   亮度 %d%%   光迹 %.1fs\n\n%s\n\n灯芯 %s\n种子 %d" \
		% [session.radius(), roundi(session.brightness() * 100), session.trail_duration(),
			_build_description(), _wick_description(), session.seed_value]
	ui.show_page("pause", true)


func _resume() -> void:
	page = "hud"
	ui.show_page("hud", true)
	get_tree().paused = false
	world.running = true


func _on_choices_requested() -> void:
	get_tree().paused = true
	world.running = false
	page = "upgrade"
	_choices = session.choices()
	var cards: Array[Dictionary] = []
	for index: int in range(_choices.size()):
		var choice: Dictionary = _choices[index]
		var kind: String = str(choice.kind)
		var label: String = str(choice.name)
		var suffix: String = ""
		if kind == "awaken":
			label = str(choice.awaken)
			suffix = "\n✦ 觉醒"
		elif kind == "art" or kind == "wick":
			var rank: int = session.arts.get(str(choice.id), 0) if kind == "art" \
				else session.rank(str(choice.id))
			suffix = "\n" + "◆".repeat(rank + 1) + "◇".repeat(4 - rank)
		cards.append({"id": str(index), "heading": str(choice.icon) + "  " + label + suffix,
			"body": str(choice.description)})
	ui.show_page("upgrade", true)
	ui.populate(ui.upgrade_cards, cards, "upgrade")
	ui.reroll_button.text = "重抽  %d" % session.rerolls
	ui.reroll_button.disabled = session.rerolls <= 0


func _continue_after_choice() -> void:
	if session.pending_levels > 0:
		_on_choices_requested()
	else:
		_resume()


func _on_player_fell() -> void:
	_show_result(false, true)


func _on_dawn_reached() -> void:
	_show_result(true, false)


func _show_result(victory: bool, allow_revive: bool) -> void:
	world.running = false
	get_tree().paused = true
	page = "result"
	_last_victory = victory
	session.max_bloom = maxf(session.max_bloom, world.field.ratio())
	var can_revive: bool = not victory and allow_revive and session.revives < 1
	if not can_revive:
		NightProfile.settle(session, victory)
	ui.result_title.text = "黎 明 降 临" if victory else "灯火暂歇"
	ui.result_info.text = "%s\n\n%02d:%02d    花开 %d%%    净化 %d\n\n✦ %d 星砂%s" \
		% ["今晚的花，记得你的光。" if victory else "村民提着灯，等你回家。",
			floori(session.elapsed / 60.0), int(session.elapsed) % 60,
			roundi(session.max_bloom * 100), session.kills, session.reward(victory),
			" · 结束本局后领取" if can_revive else " · 已存档"]
	ui.revive_button.visible = can_revive
	ui.photo_button.visible = true
	ui.show_page("result", true)
	_refresh_profile()


func _build_description() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: String in session.arts:
		var art: Dictionary = CONTENT.find_entry(CONTENT.arts, id)
		parts.append("%s %s %d" % [art.icon,
			art.awaken if session.awakened.has(id) else art.name, session.arts[id]])
	return "   ".join(parts)


func _wick_description() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: String in session.wicks:
		var wick: Dictionary = CONTENT.find_entry(CONTENT.wicks, id)
		parts.append("%s %d" % [wick.name, session.wicks[id]])
	return " · ".join(parts) if not parts.is_empty() else "尚未获得"


func _save_flower_map() -> void:
	var size: int = world.field.grid_width
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGB8)
	for y: int in range(size):
		for x: int in range(size):
			var bloomed: bool = world.field.progress[y * size + x] >= 1.0
			image.set_pixel(x, y, Color("7ee8c4") if bloomed else Color("1e1b4b"))
	image.resize(768, 768, Image.INTERPOLATE_NEAREST)
	var path: String = "user://flower_map_%d.png" % session.seed_value
	var error: Error = image.save_png(path)
	ui.post_notice("花海图已保存：" + ProjectSettings.globalize_path(path) \
		if error == OK else "花海图保存失败，请检查磁盘权限")
