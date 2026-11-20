extends Node
## 应用控制器：场景内静态信号由 tscn 连接，UI 不直接写模型。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const FIRST_NIGHT_GUIDE: Script = preload("res://core/data/first_night_guide.gd")
const DEBUG_SPEED_STEPS: Array[float] = [1.0, 1.5, 2.0, 3.0]

@export var pause_on_focus_loss: bool = true

var session: NightSession
var page: String = "menu"
var selected_hero: String = "ah_ying"
var selected_map: String = "meadow"
var selected_depth: int = 1
var long_night: bool = false
var _choices: Array[Dictionary] = []
var _settings_origin: String = "menu"
var _settings_opener: Control
var _bindings_opener: Control
var _page_openers: Dictionary[String, Control] = {}
var _pause_opener: Control
var _last_victory: bool = false
var _result_can_revive: bool = false
var _hud_left: float = 0.0
var _guide: RefCounted = FIRST_NIGHT_GUIDE.new()
var _guide_last_position: Vector2 = Vector2.ZERO
var _guide_distance: float = 0.0
var _guide_active_uses: int = 0
var _quitting: bool = false
var _auto_accept_quit_before: bool = true
var _debug_speed_index: int = 0

@onready var world: NightWorld = $NightWorld
@onready var ui: NightShell = $UI/NightShell
@onready var input_settings: Control = $UI/InputSettings


func _ready() -> void:
	_auto_accept_quit_before = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	world.stop()
	_guide.guide_completed.connect(_on_guide_completed)
	_refresh_profile()
	ui.show_page("menu")
	AudioManager.play_bgm(&"menu")
	if not NightProfile.last_error.is_empty():
		ui.status.text = NightProfile.last_error


func _exit_tree() -> void:
	get_tree().auto_accept_quit = _auto_accept_quit_before
	get_tree().paused = false
	Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and page == "hud" and pause_on_focus_loss:
		_pause()


func _process(delta: float) -> void:
	if session == null:
		return
	_update_guide(delta)
	if page == "hud" and world.running:
		ui.update_threat_indicators(world.threat_indicators(), delta)
	_hud_left -= delta
	if _hud_left > 0.0:
		return
	_hud_left = 0.08
	_push_hud()


func _push_hud() -> void:
	if session == null:
		return
	var minutes: int = floori(session.elapsed / 60.0)
	var seconds: int = int(session.elapsed) % 60
	var elapsed_text: String = "%02d:%02d" % [minutes, seconds]
	var build: String = _build_description()
	var hero_id: String = str(session.character.id)
	var full_active_cd: float = CONTENT.active_cooldowns[hero_id] * session.cooldown_multiplier()
	ui.update_hud({
		"character_id": hero_id,
		"hurt_vignette": world.hurt_vignette,
		"shield_vignette": world.shield_vignette,
		"health": session.health,
		"max_health": session.max_health(),
		"shield": world.total_shield(),
		"radius": world.effective_radius(),
		"level": session.level,
		"bloom_ratio": session.dawn,
		"elapsed_text": elapsed_text,
		"active_left": world.active_left,
		"active_cooldown": full_active_cd,
		"active_name": str(session.character.active),
		"active_cost": session.energy_bar_cost(),
		"ultimate_name": str(session.character.ultimate),
		"charge_fraction": session.energy_ratio(),
		"energy_bars": session.energy_bars(),
		"fuel": session.fuel,
		"max_fuel": session.max_fuel(),
		"xp": session.xp,
		"xp_required": NightSession.xp_required(session.level),
		"dawn": session.dawn,
		"stats": "Lv.%d     黎明 %d%%     %s     净化 %d" \
			% [session.level, roundi(session.dawn * 100.0), elapsed_text, session.kills],
		"build": build,
		"arts": session.arts,
		"awakened": session.awakened,
		"weapon_cd_left": world.cooldowns,
		"weapon_cd_max": world.cooldown_durations,
		"passive_state": world.passive_hud_state(),
		"synergy_tags": session.active_synergy_tags(),
		"art_tooltips": _build_art_tooltips(),
		"skill": "%s  %s" % [str(session.character.active),
			Settings.key_label(&"flare") + " / X" if world.active_left <= 0.0 \
			else "%.1fs" % world.active_left],
		"skill_ready": page == "hud" and world.active_left <= 0.0 \
			and session.can_use_active(),
		"ultimate": "%s  %s" % [str(session.character.ultimate),
			Settings.key_label(&"ultimate") + " / Y" if session.is_ultimate_ready() \
			else "%d%%" % roundi(session.energy_ratio() * 100.0)],
		"ultimate_ready": page == "hud" and session.is_ultimate_ready(),
		"boss_hp": world.boss_hp,
		"boss_max": world.boss_max,
		"boss_name": world.boss_name,
		"dawn_wash": world.dawn_wash_alpha(),
	})
	if OS.is_debug_build() and ui.debug_dock != null:
		ui.debug_dock.set_slot_names(_debug_slot_names())


func _build_art_tooltips() -> Dictionary:
	var tooltips: Dictionary = {}
	for id: String in session.arts:
		var art: Dictionary = CONTENT.find_entry(CONTENT.arts, id)
		if art.is_empty():
			continue
		var rank: int = session.arts[id]
		var evolved: bool = session.awakened.has(id)
		var power: float = session.weapon_power(art, rank, evolved)
		var cd_val: float = session.weapon_cooldown(art, evolved)
		var title_text: String = str(art.awaken) if evolved else str(art.name)
		var payload: Dictionary = {
			"icon": NightIcons.texture_for(id),
			"title": title_text,
			"tags": art.get("tags", []),
			"meter_label": "等级",
			"meter_ratio": 1.0 if evolved else float(rank) / 5.0,
			"meter_text": "觉醒" if evolved else "%d / 5" % rank,
			"row1": {"key": "伤害", "value": "%.0f" % power},
			"row2": {"key": "冷却", "value": "%.2fs" % cd_val if cd_val < 0.5 else "%.1fs" % cd_val},
		}
		if id == "beacon":
			payload["row2"] = {"key": "定位桩数", "value": "%d 枚成圈" % session.beacon_limit(rank)}
		tooltips[id] = payload
	return tooltips


func _unhandled_input(event: InputEvent) -> void:
	if input_settings.visible:
		return
	if event.is_action_pressed(&"pause") \
		or (page != "hud" and event.is_action_pressed(&"ui_cancel")):
		if page == "hud":
			_pause()
		elif page == "pause":
			_resume()
		elif page == "settings":
			_on_command_requested("settings_back", "")
		elif page in ["prepare", "shop", "codex"]:
			_close_menu_page()
		get_viewport().set_input_as_handled()
	elif page == "hud" and event.is_action_pressed(&"flare"):
		_use_active()
		get_viewport().set_input_as_handled()
	elif page == "hud" and event.is_action_pressed(&"ultimate"):
		world.use_ultimate()
		get_viewport().set_input_as_handled()
	elif OS.is_debug_build() and page == "hud" and event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_F2:
				_on_debug_command_requested("speed_cycle", {})
				get_viewport().set_input_as_handled()
			elif key_ev.keycode == KEY_F3:
				ui.debug_dock.toggle_collapsed()
				get_viewport().set_input_as_handled()
			elif key_ev.keycode == KEY_F4:
				_on_debug_command_requested("toggle_all_skill_slots", {})
				get_viewport().set_input_as_handled()


func _on_command_requested(action: String, value: String) -> void:
	if action in ["prepare", "menu", "hero", "map", "depth", "mode", "shop", "codex",
			"resume", "settings", "settings_back", "key_bindings", "flash",
			"fullscreen", "guidance", "return", "discard_unsaved", "abandon", "photo"]:
		AudioManager.play_sfx(&"ui_click", 0.03)
	elif action in ["start", "retry", "revive"]:
		AudioManager.play_sfx(&"card_select", 0.02)
	match action:
		"prepare":
			_page_openers["prepare"] = get_viewport().gui_get_focus_owner()
			_show_prepare()
		"menu":
			_close_menu_page()
		"hero":
			if NightProfile.unlocked.has(value) or NightProfile.unlock_character(value):
				selected_hero = value
			else:
				ui.post_notice("击败夜魇获得灯芯碎片，解锁更多灯灵")
			_show_prepare()
		"map":
			var requested_map: String = value
			if requested_map.is_empty():
				requested_map = "crystal" if selected_map == "meadow" else "meadow"
			if requested_map == "meadow" or (requested_map == "crystal" and NightProfile.wins > 0):
				selected_map = requested_map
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
			_page_openers["shop"] = get_viewport().gui_get_focus_owner()
			_show_shop()
		"buy":
			if NightProfile.buy_building(value):
				AudioManager.play_sfx(&"level_up", 0.0)
				ui.post_notice("萤乡又亮起了一扇窗")
			elif not NightProfile.last_error.is_empty():
				ui.post_notice(NightProfile.last_error)
			_show_shop()
		"codex":
			_page_openers["codex"] = get_viewport().gui_get_focus_owner()
			_show_codex()
		"pause":
			_pause()
		"resume":
			_resume()
		"settings":
			_settings_opener = get_viewport().gui_get_focus_owner()
			_settings_origin = page
			page = "settings"
			ui.fill_settings({"master": Settings.master_volume, "music": Settings.music_volume,
				"effects": Settings.sfx_volume, "shake": Settings.screen_shake_scale,
				"flash": Settings.reduce_flashing, "fullscreen": Settings.fullscreen,
				"guidance": Settings.first_night_guidance})
			ui.show_page("settings", _settings_origin == "pause")
		"settings_back":
			if _settings_origin == "pause":
				_pause()
			else:
				_show_menu()
			_restore_focus(_settings_opener)
		"key_bindings":
			if page == "settings":
				_bindings_opener = get_viewport().gui_get_focus_owner()
				input_settings.call("open")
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
		"guidance":
			if Settings.set_first_night_guidance(value == "1"):
				if value != "1":
					_guide.skip()
				elif session != null:
					_start_guide()
		"active":
			_use_active()
		"ultimate":
			world.use_ultimate()
		"upgrade":
			var index: int = int(value)
			if page == "upgrade" and index >= 0 and index < _choices.size():
				var picked_kind: String = str(_choices[index].kind)
				session.apply_choice(_choices[index])
				if picked_kind in ["awaken", "sig_awaken"]:
					world.burst(world.hero.position, 260.0, Color(1.0, 0.85, 0.5))
					world.hero.cast_feedback()
					AudioManager.play_sfx(&"awaken", 0.02)
				else:
					AudioManager.play_sfx(&"card_select", 0.03)
				_continue_after_choice()
		"reroll":
			if page == "upgrade" and session.rerolls > 0:
				session.rerolls -= 1
				AudioManager.play_sfx(&"card_reroll", 0.04)
				_on_choices_requested(true)
		"skip":
			if page == "upgrade":
				AudioManager.play_sfx(&"ui_click", 0.03)
				if session.opening_catalyst:
					session.pending_catalysts = maxi(0, session.pending_catalysts - 1)
					session.opening_catalyst = false
				else:
					session.pending_levels = maxi(0, session.pending_levels - 1)
				session.fuel = minf(session.max_fuel(), session.fuel + 10.0)
				_continue_after_choice()
		"revive":
			if page == "result" and _result_can_revive and world.revive():
				AudioManager.play_bgm(&"boss" if world.boss != null and world.boss.alive \
					else (&"crystal" if selected_map == "crystal" else &"meadow"))
				_resume()
		"return", "retry":
			if page == "result":
				NightProfile.settle(session, _last_victory)
				if not session.settled:
					_result_can_revive = false
					_present_result()
					_refresh_profile()
					return
				if action == "retry":
					start_run()
				else:
					_show_menu()
		"discard_unsaved":
			if page == "result" and not session.settled and not _result_can_revive:
				_show_menu()
				ui.post_notice("已返回萤乡；本局奖励未保存，原有进度未改动。")
		"abandon":
			if session != null:
				_show_result(false, false)
		"photo":
			_save_flower_map()
		"quit":
			_request_quit()
	_refresh_profile()


func _on_debug_command_requested(action: String, payload: Dictionary) -> void:
	if not OS.is_debug_build() or session == null or page != "hud":
		return
	match action:
		"speed_cycle":
			_debug_speed_index = (_debug_speed_index + 1) % DEBUG_SPEED_STEPS.size()
			var scale: float = DEBUG_SPEED_STEPS[_debug_speed_index]
			world.time_scale = scale
			ui.debug_dock.set_speed_scale(scale)
			var label: String = "%.1fx" % scale if not is_equal_approx(scale, roundf(scale)) \
				else "%dx" % roundi(scale)
			ui.post_notice("开发倍速 · " + label)
		"level_up":
			var needed: int = maxi(1, NightSession.xp_required(session.level) - session.xp)
			session.add_xp(needed)
			_hud_left = 0.0
			if session.pending_levels > 0:
				_on_choices_requested()
		"spawn_chest":
			world.spawn_debug_catalyst()
			ui.post_notice("调试 · 已在身前掉落【觉醒契机】宝箱")
		"spawn_enemies":
			var idx: int = int(payload.get("enemy_index", 0))
			var cnt: int = clampi(int(payload.get("count", 5)), 1, 50)
			var spawned: int = world.spawn_debug_enemies(idx, cnt)
			var ename: String = str(CONTENT.enemies[idx].get("name", "影团")) \
				if idx >= 0 and idx < CONTENT.enemies.size() else "影团"
			ui.post_notice("调试 · 已刷出 %d 只 %s" % [spawned, ename])
		"grant_skill", "max_skill":
			_apply_debug_skill_grant(str(payload.get("kind", "")), str(payload.get("id", "")),
				action == "max_skill")
			_hud_left = 0.0
			_push_hud()
		"dawn_jump":
			var step: float = float(payload.get("step", 0.15))
			session.dawn = minf(0.99, session.dawn + step)
			_hud_left = 0.0
			_push_hud()
			ui.post_notice("调试 · 黎明推进至 %d%%" % roundi(session.dawn * 100.0))
		"refill_hero":
			session.health = session.max_health()
			session.fuel = session.max_fuel()
			session.charge = CONTENT.ultimate_charge
			world._invulnerable_left = 1.5
			_hud_left = 0.0
			_push_hud()
			ui.post_notice("调试 · 已恢复满生命、灯火与大招充能")
		"toggle_skill_slot":
			var slot_index: int = clampi(int(payload.get("slot", 0)), 0, 4)
			var next_disabled: bool = not world.is_debug_slot_disabled(slot_index)
			world.set_debug_slot_disabled(slot_index, next_disabled)
			ui.debug_dock.set_slot_disabled(slot_index, next_disabled)
			var slot_names: Array[String] = _debug_slot_names()
			var label_prefix: String = "普攻" if slot_index == 0 else ("%d号位" % slot_index)
			var sname: String = slot_names[slot_index]
			var detail: String = "%s（%s）" % [label_prefix, sname] if sname != "空" else label_prefix
			ui.post_notice(("调试 · 已禁用 " if next_disabled else "调试 · 已恢复 ") + detail)
		"toggle_all_skill_slots":
			var next_all: bool = not world.are_all_debug_skill_slots_disabled()
			world.set_all_debug_slots_disabled(next_all)
			ui.debug_dock.set_disabled_slots(world.debug_disabled_slots)
			ui.post_notice("调试 · 已禁用全部 5 个技能槽（含普攻）" if next_all \
				else "调试 · 已恢复全部 5 个技能槽（含普攻）")


func _debug_slot_names() -> Array[String]:
	var names: Array[String] = ["普攻", "空", "空", "空", "空"]
	if session == null:
		return names
	var sig_entry: Dictionary = session.signature_entry()
	if not sig_entry.is_empty():
		names[0] = str(sig_entry.awaken if session.signature_awakened else sig_entry.name)
	var art_keys: Array = session.arts.keys()
	for i: int in range(mini(4, art_keys.size())):
		var aid: String = str(art_keys[i])
		var art: Dictionary = CONTENT.find_entry(CONTENT.arts, aid)
		if not art.is_empty():
			names[i + 1] = str(art.awaken if session.awakened.has(aid) else art.name)
		else:
			names[i + 1] = aid
	return names


func _apply_debug_skill_grant(kind: String, id: String, to_max: bool) -> void:
	match kind:
		"signature":
			var sig: Dictionary = session.signature_entry()
			if to_max:
				if session.signature_rank < 5:
					session.signature_rank = 5
					ui.post_notice("调试 · 本命【%s】已升满 Lv.5" % str(sig.get("name", "")))
				else:
					session.signature_awakened = true
					world.burst(world.hero.position, 240.0, Color(1.0, 0.86, 0.45))
					AudioManager.play_sfx(&"awaken", 0.02)
					ui.post_notice("调试 · 本命已觉醒【%s】" % str(sig.get("awaken", "")))
			else:
				if session.signature_rank < 5:
					session.signature_rank += 1
					ui.post_notice("调试 · 本命【%s】Lv.%d" % [str(sig.get("name", "")),
						session.signature_rank])
				elif not session.signature_awakened:
					session.signature_awakened = true
					world.burst(world.hero.position, 240.0, Color(1.0, 0.86, 0.45))
					AudioManager.play_sfx(&"awaken", 0.02)
					ui.post_notice("调试 · 本命已觉醒【%s】" % str(sig.get("awaken", "")))
		"art":
			var art: Dictionary = CONTENT.find_entry(CONTENT.arts, id)
			if art.is_empty():
				return
			var replaced: String = ""
			if not session.arts.has(id) and session.arts.size() >= NightSession.MAX_ACTIVE_ARTS:
				var keys: Array = session.arts.keys()
				var drop_id: String = str(keys.back())
				session.arts.erase(drop_id)
				session.awakened.erase(drop_id)
				world.cooldowns.erase(drop_id)
				replaced = "（替换第 4 槽）"
			var cur_r: int = session.arts.get(id, 0)
			if to_max:
				if cur_r < 5:
					session.arts[id] = 5
					ui.post_notice("调试 · 【%s】已升满 Lv.5%s" % [str(art.name), replaced])
				else:
					session.awakened[id] = true
					world.burst(world.hero.position, 240.0, Color(1.0, 0.86, 0.45))
					AudioManager.play_sfx(&"awaken", 0.02)
					ui.post_notice("调试 · 已觉醒【%s】" % str(art.awaken))
			else:
				if cur_r < 5:
					session.arts[id] = cur_r + 1
					ui.post_notice("调试 · 获取【%s】Lv.%d%s" % [str(art.name),
						session.arts[id], replaced])
				elif not session.awakened.has(id):
					session.awakened[id] = true
					world.burst(world.hero.position, 240.0, Color(1.0, 0.86, 0.45))
					AudioManager.play_sfx(&"awaken", 0.02)
					ui.post_notice("调试 · 已觉醒【%s】" % str(art.awaken))
		"wick":
			var wick: Dictionary = CONTENT.find_entry(CONTENT.wicks, id)
			if wick.is_empty():
				return
			var cap: int = session.wick_max_rank(id)
			var cur_w: int = session.rank(id)
			var next_w: int = cap if to_max else mini(cap, cur_w + 1)
			var replaced_w: String = ""
			if session.is_trait_id(id):
				session.traits[id] = next_w
				if id == "bottle":
					session.fuel = minf(session.max_fuel(), session.fuel + 15.0)
			else:
				if not session.wicks.has(id) and session.wicks.size() >= NightSession.MAX_SYNERGY_WICKS:
					var wkeys: Array = session.wicks.keys()
					session.wicks.erase(str(wkeys.back()))
					replaced_w = "（替换末槽）"
				session.wicks[id] = next_w
			if id in ["hearth", "regen"]:
				var prev_hp: float = session.health
				session.health = minf(session.max_health(), session.health + 20.0)
				session.record_heal(session.health - prev_hp)
			ui.post_notice("调试 · %s【%s】Lv.%d%s" % [
				"特质" if session.is_trait_id(id) else "灯芯",
				str(wick.name), next_w, replaced_w])


func _request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	world.stop()
	NightProfile.save_profile()
	var audio_drained: bool = await AudioManager.shutdown()
	if not audio_drained:
		push_warning("Audio output did not drain before the shutdown deadline")
	get_tree().quit()


func start_run(seed_override: int = 0) -> void:
	get_tree().paused = false
	session = NightSession.new()
	var seed_value: int = seed_override if seed_override != 0 else Time.get_ticks_usec()
	session.setup(CONTENT, selected_hero, NightProfile.buildings, seed_value)
	session.map_id = selected_map
	session.depth = selected_depth
	session.long_night = long_night
	page = "hud"
	AudioManager.set_bgm_ducked(false)
	AudioManager.play_bgm(&"crystal" if selected_map == "crystal" else &"meadow")
	ui.show_page("hud", true)
	world.start(session)
	var run_scale: float = DEBUG_SPEED_STEPS[_debug_speed_index] if OS.is_debug_build() else 1.0
	world.time_scale = run_scale
	ui.debug_dock.configure_for_hero(selected_hero)
	ui.debug_dock.set_speed_scale(run_scale)
	ui.debug_dock.set_disabled_slots(world.debug_disabled_slots)
	ui.debug_dock.set_slot_names(_debug_slot_names())
	_start_guide()
	_hud_left = 0.0


func _show_menu() -> void:
	get_tree().paused = false
	world.stop()
	page = "menu"
	AudioManager.set_bgm_ducked(false)
	AudioManager.play_bgm(&"menu")
	ui.show_page("menu")
	_refresh_profile()


func _refresh_profile() -> void:
	ui.present_profile(NightProfile.stardust, NightProfile.shards)
	ui.status.text = "灯守 · v0.6.0  |  键盘 / 手柄移动 · %s 灯术 · %s 大招" \
		% [Settings.key_label(&"flare"), Settings.key_label(&"ultimate")] \
		if NightProfile.last_error.is_empty() else NightProfile.last_error


func _show_prepare() -> void:
	page = "prepare"
	AudioManager.set_bgm_ducked(false)
	AudioManager.play_bgm(&"village")
	var cards: Array[Dictionary] = []
	for entry: Dictionary in CONTENT.characters:
		var card: Dictionary = entry.duplicate()
		card["owned"] = NightProfile.unlocked.has(str(entry.id))
		card["selected"] = str(entry.id) == selected_hero
		cards.append(card)
	var character: Dictionary = CONTENT.find_entry(CONTENT.characters, selected_hero)
	ui.present_prepare({"heroes": cards, "map_id": selected_map,
		"map_name": "萤火草坡" if selected_map == "meadow" else "晶石洞",
		"crystal_unlocked": NightProfile.wins > 0, "depth": selected_depth,
		"mode": "长夜" if long_night else "标准夜",
		"active": "%s  %s" % [Settings.key_label(&"flare"), str(character.active)],
		"ultimate": "%s  %s" % [Settings.key_label(&"ultimate"), str(character.ultimate)],
		"can_start": NightProfile.unlocked.has(selected_hero)})
	ui.show_page("prepare")


func _show_shop() -> void:
	page = "shop"
	AudioManager.set_bgm_ducked(false)
	AudioManager.play_bgm(&"village")
	var buildings_data: Array[Dictionary] = []
	for entry: Dictionary in CONTENT.buildings:
		var bid: String = str(entry.id)
		var rank: int = int(NightProfile.buildings.get(bid, 0))
		var cost: int = NightProfile.building_cost(entry)
		buildings_data.append({
			"id": bid,
			"name": str(entry.name),
			"description": str(entry.description),
			"rank": rank,
			"max": int(entry.max),
			"cost": cost,
		})
	ui.present_shop({
		"stardust": NightProfile.stardust,
		"shards": NightProfile.shards,
		"read_only": NightProfile.read_only,
		"buildings": buildings_data,
	})
	ui.show_page("shop")


func _show_codex() -> void:
	page = "codex"
	AudioManager.set_bgm_ducked(false)
	AudioManager.play_bgm(&"village")
	var text: String = "[color=#ffd27a]守夜纪事[/color]\n迎来黎明 %d 次 · 结界成圈 %d 次\n\n" \
		% [NightProfile.wins, NightProfile.total_loops]
	for art: Dictionary in CONTENT.arts:
		var discovered: bool = NightProfile.discoveries.has(str(art.id) + "_awaken")
		var tag_names: PackedStringArray = PackedStringArray()
		var raw_tags: Variant = art.get("tags", [])
		if raw_tags is Array:
			for t: Variant in raw_tags:
				tag_names.append(NightIcons.tag_label(str(t)))
		text += "[color=#ffd27a]%s %s[/color]  [%s]  %s\n" \
			% [art.icon, art.name, " · ".join(tag_names), art.description]
		text += "    五级觉醒 → %s  %s\n\n" \
			% [art.awaken, "✦ 已觉醒" if discovered else "待点亮"]
	text += "\n[color=#ffd27a]守夜要诀[/color]\n左上角显示黎明进度（80% 夜魇降临，100% 迎来黎明）。"
	text += "\n《灯桩结界》投射定位桩，落满上限后自动连线成圈，引爆残核并震碎护盾。"
	text += "\n本命灯技或主动灯术升至五级后，拾取阶段首领遗落的【觉醒契机】即可直接觉醒。"
	ui.present_codex({
		"wins": NightProfile.wins,
		"total_loops": NightProfile.total_loops,
		"discoveries": NightProfile.discoveries,
		"summary_text": text,
	})
	ui.show_page("codex")


func _equipment_entries(owned: Dictionary, kind: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var catalog: Array[Dictionary] = CONTENT.arts if kind == "art" else CONTENT.wicks
	for id: String in owned:
		var source: Dictionary = CONTENT.find_entry(catalog, id)
		if source.is_empty():
			continue
		var awakened: bool = kind == "art" and session != null and session.awakened.has(id)
		result.append({"id": id, "kind": kind, "rank": int(owned[id]),
			"name": str(source.awaken) if awakened else str(source.name),
			"description": str(source.get("awaken_description", source.description)) \
				if awakened else str(source.description),
			"awakened": awakened, "recipe_id": "", "recipe_name": "", "recipe_description": ""})
	return result


func _shared_modal_payload() -> Dictionary:
	var minutes: int = floori(session.elapsed / 60.0)
	var seconds: int = int(session.elapsed) % 60
	var sig_entry: Dictionary = session.signature_entry()
	var sig_payload: Dictionary = {}
	if not sig_entry.is_empty():
		var sig_awk: bool = session.signature_awakened
		sig_payload = {
			"id": session.signature_id,
			"kind": "signature",
			"rank": session.signature_rank,
			"name": str(sig_entry.awaken) if sig_awk else str(sig_entry.name),
			"description": str(sig_entry.get("awaken_description", sig_entry.description)) \
				if sig_awk else str(sig_entry.description),
			"awakened": sig_awk,
			"recipe_id": "",
			"recipe_name": "",
			"recipe_description": "",
		}
	return {
		"elapsed": session.elapsed,
		"elapsed_text": "%02d:%02d" % [minutes, seconds],
		"bloom_ratio": session.dawn,
		"kills": session.kills,
		"level": session.level,
		"health": session.health,
		"max_health": session.max_health(),
		"total_damage": session.total_damage,
		"damage_taken": session.damage_taken,
		"total_healed": session.total_healed,
		"shield_absorbed": session.shield_absorbed,
		"damage_breakdown": session.damage_breakdown(),
		"attributes": session.attribute_summary(),
		"signature": sig_payload,
		"arts": _equipment_entries(session.arts, "art"),
		"wicks": _equipment_entries(session.wicks, "wick"),
		"traits": _equipment_entries(session.traits, "trait"),
	}


func _pause() -> void:
	if session == null:
		return
	if page == "hud":
		_pause_opener = get_viewport().gui_get_focus_owner()
		AudioManager.play_sfx(&"ui_click", 0.03)
	world.running = false
	get_tree().paused = true
	page = "pause"
	AudioManager.set_bgm_ducked(true)
	ui.present_pause(_shared_modal_payload())
	ui.show_page("pause", true)


func _resume() -> void:
	page = "hud"
	AudioManager.set_bgm_ducked(false)
	ui.show_page("hud", true)
	get_tree().paused = false
	world.running = true
	_restore_focus(_pause_opener)


func _on_choices_requested(from_reroll: bool = false) -> void:
	get_tree().paused = true
	world.running = false
	page = "upgrade"
	AudioManager.set_bgm_ducked(true)
	var is_catalyst: bool = session.pending_catalysts > 0
	if not from_reroll:
		AudioManager.play_sfx(&"awaken" if is_catalyst else &"level_up", 0.02)
	session.opening_catalyst = is_catalyst
	_choices = session.catalyst_choices() if is_catalyst else session.choices()
	var cards: Array[Dictionary] = []
	for index: int in range(_choices.size()):
		var choice: Dictionary = _choices[index]
		var kind: String = str(choice.kind)
		var label: String = str(choice.name)
		var next_rank: int = 0
		if kind in ["awaken", "sig_awaken"]:
			label = str(choice.awaken)
		elif kind == "signature":
			next_rank = session.signature_rank + 1
		elif kind in ["art", "wick", "trait"]:
			var rank: int = session.arts.get(str(choice.id), 0) if kind == "art" \
				else session.rank(str(choice.id))
			next_rank = rank + 1
		cards.append({
			"art_id": str(choice.id),
			"name": label,
			"level": next_rank,
			"description": str(choice.description),
			"short_desc": str(choice.get("short_desc", "")),
			"kind": kind,
			"is_new": bool(choice.get("is_new", false)),
			"tags": choice.get("tags", []),
			"effect": NightUpgradePreview.build(session, choice),
		})
	var passive_state: Dictionary = world.passive_hud_state()
	passive_state["level"] = session.level
	passive_state["xp_ratio"] = clampf(
		float(session.xp) / float(maxi(1, NightSession.xp_required(session.level))), 0.0, 1.0)
	ui.show_page("upgrade", true)
	ui.present_choices(cards, session.rerolls, {
		"catalyst": is_catalyst,
		"passive_state": passive_state,
		"arts": session.arts,
		"awakened": session.awakened,
		"synergy_tags": session.active_synergy_tags(),
	})


func _continue_after_choice() -> void:
	if session.pending_catalysts > 0 or session.pending_levels > 0:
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
	AudioManager.set_bgm_ducked(false)
	AudioManager.play_bgm(&"village" if victory else &"menu")
	if victory:
		AudioManager.play_sfx(&"awaken", 0.0)
	_last_victory = victory
	session.max_bloom = maxf(session.max_bloom, session.dawn)
	_result_can_revive = not victory and allow_revive and session.revives < 1
	if not _result_can_revive:
		NightProfile.settle(session, victory)
	_present_result()
	ui.show_page("result", true)
	_refresh_profile()


func _present_result() -> void:
	var payload: Dictionary = _shared_modal_payload()
	payload["victory"] = _last_victory
	payload["reward"] = session.reward(_last_victory)
	payload["saved"] = session.settled
	payload["can_revive"] = _result_can_revive
	payload["save_error"] = NightProfile.last_error
	payload["can_discard_unsaved"] = not _result_can_revive and not session.settled
	ui.present_result(payload)


func _on_input_settings_closed() -> void:
	_refresh_profile()
	_hud_left = 0.0
	ui.show_page("settings", _settings_origin == "pause")
	_restore_focus(_bindings_opener)


func _restore_focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_visible_in_tree():
		control.grab_focus()


func _close_menu_page() -> void:
	var opener: Control = _page_openers.get(page)
	_show_menu()
	_restore_focus(opener)


func _start_guide() -> void:
	_guide_distance = 0.0
	_guide_active_uses = 0
	_guide_last_position = world.hero.position
	var message: String = _guide.start(Settings.first_night_guidance)
	if not message.is_empty():
		ui.post_notice(message)


func _update_guide(delta: float) -> void:
	if page != "hud" or not world.running or not _guide.is_active():
		return
	_guide_distance += world.hero.position.distance_to(_guide_last_position)
	_guide_last_position = world.hero.position
	var message: String = _guide.update(delta, {"distance_moved": _guide_distance,
		"flowers_opened": session.kills, "level": session.level,
		"loops": session.loops, "active_uses": _guide_active_uses, "running": true})
	if not message.is_empty():
		if _guide.stage == FIRST_NIGHT_GUIDE.Stage.USE_ACTIVE:
			message += " · " + Settings.key_label(&"flare")
		ui.post_notice(message)


func _use_active() -> void:
	var previous: float = world.active_left
	world.use_active()
	if previous <= 0.0 and world.active_left > 0.0:
		_guide_active_uses += 1


func _on_guide_completed() -> void:
	Settings.set_first_night_guidance(false)


func _build_description() -> String:
	var parts: PackedStringArray = PackedStringArray()
	var sig_entry: Dictionary = session.signature_entry()
	if not sig_entry.is_empty():
		parts.append("[主灯] %s %d" % [
			sig_entry.awaken if session.signature_awakened else sig_entry.name,
			session.signature_rank])
	for id: String in session.arts:
		var art: Dictionary = CONTENT.find_entry(CONTENT.arts, id)
		parts.append("%s %s %d" % [art.icon,
			art.awaken if session.awakened.has(id) else art.name, session.arts[id]])
	return "   ".join(parts)


func _wick_description() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: String in session.wicks:
		var wick: Dictionary = CONTENT.find_entry(CONTENT.wicks, id)
		if not wick.is_empty():
			parts.append("%s %d" % [wick.name, session.wicks[id]])
	return " · ".join(parts) if not parts.is_empty() else "尚未获得"


func _save_flower_map() -> void:
	if page != "result" or session == null:
		return
	var image: Image = ui.result_snapshot()
	if image == null:
		ui.present_photo_status("没有可保存的守夜快照")
		return
	var path: String = "user://flower_map_%d.png" % session.seed_value
	var error: Error = image.save_png(path)
	if error == OK:
		ui.present_photo_status("守夜图已保存（悬停查看位置）",
			ProjectSettings.globalize_path(path))
	else:
		ui.present_photo_status("保存失败，请检查磁盘权限")
