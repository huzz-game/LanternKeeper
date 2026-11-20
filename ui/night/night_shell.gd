class_name NightShell
extends Control
## 无状态界面：展示控制器传入的数据，按钮仅发出意图，Hover 弹出统一边框富内容浮层。

signal command_requested(action: String, value: String)
signal debug_command_requested(action: String, payload: Dictionary)

const CARD: PackedScene = preload("res://ui/night/night_card.tscn")
const UPGRADE_CARD: PackedScene = preload("res://ui/night/upgrade_card.tscn")

var _pages: Dictionary[String, Control] = {}
var _notice_left: float = 0.0
var _notice_is_danger: bool = false
var _slots: Array[NightAbilitySlot] = []
var _tag_pins: Array[TextureRect] = []
var _active_tags: Array[String] = []
var _last_hud: Dictionary = {}
var _flight_tween: Tween
var _active_page: String = "menu"
var _last_hovered_control: Control = null
var codex: RichTextLabel

@onready var backdrop: TextureRect = $Backdrop
@onready var currency: Label = %Currency
@onready var status: Label = %Status
@onready var shop_view: ReferenceVillage = $Shop
@onready var codex_view: ReferenceCodex = $Book
@onready var health_bar: ProgressBar = %HealthBar
@onready var fuel_bar: ProgressBar = %FuelBar
@onready var xp_bar: ProgressBar = %XPBar
@onready var dawn_bar: ProgressBar = %DawnBar
@onready var stats: Label = %Stats
@onready var build_label: Label = %BuildLabel
@onready var skill_button: Button = %SkillButton
@onready var ultimate_button: Button = %UltimateButton
@onready var boss_bar: ProgressBar = %BossBar
@onready var boss_label: Label = %BossLabel
@onready var notice: Label = %Notice
@onready var notice_neutral_banner: PanelContainer = %NoticeNeutralBanner
@onready var notice_danger_banner: PanelContainer = %NoticeDangerBanner
@onready var notice_danger_label: Label = %NoticeDangerLabel
@onready var run_timer: PanelContainer = %RunTimer
@onready var timer_label: Label = %TimerLabel
@onready var dawn_wash: ColorRect = %DawnWash
@onready var hurt_vignette: ColorRect = %HurtVignette
@onready var pause_view: Control = $Pause
@onready var result_view: Control = $Result
@onready var options_view: Control = $Options
@onready var card_flight: TextureRect = $CardFlight
@onready var dawn_art: TextureRect = %DawnArt
@onready var energy_gauge: CharacterEnergyGauge = %EnergyGauge
@onready var dawn_percent: Label = %DawnPercent
@onready var dawn_hover: Control = %DawnHover
@onready var passive_slot: NightPassiveSlot = %PassiveSlot
@onready var active_key: Label = %ActiveKey
@onready var ultimate_key: Label = %UltimateKey
@onready var active_cooldown: Label = %ActiveCooldown
@onready var touch_controls: Control = $HUD/NightTouchControls
@onready var touch_actions: Node2D = $HUD/ReferenceLayout/TouchActions
@onready var rich_tooltip: RichTooltipPanel = $HUD/ReferenceLayout/RichTooltip
@onready var debug_dock: NightDebugDock = $HUD/DebugDock
@onready var threat_pointers_root: Control = $HUD/ThreatPointers

var _threat_pointers: Array[ThreatPointer] = []


func _ready() -> void:
	for child: Node in %BuildSlots.get_children():
		_slots.append(child as NightAbilitySlot)
	for pin: Node in %SynergyPins.get_children():
		_tag_pins.append(pin as TextureRect)
	for ptr: Node in threat_pointers_root.get_children():
		if ptr is ThreatPointer:
			_threat_pointers.append(ptr as ThreatPointer)
	codex = codex_view.get_summary_node()
	_pages = {"menu": $Menu, "prepare": $Prepare, "shop": $Shop,
		"codex": $Book, "settings": $Options, "hud": $HUD,
		"upgrade": $Upgrade, "pause": $Pause, "result": $Result}
	show_page("menu")


func _process(delta: float) -> void:
	touch_actions.visible = touch_controls.is_visible_in_tree()
	_notice_left = maxf(0.0, _notice_left - delta)
	var show_notice: bool = _notice_left > 0.0 and _active_page not in [
		"upgrade", "pause", "result", "settings", "shop", "codex"]
	notice_danger_banner.visible = show_notice and _notice_is_danger
	notice_neutral_banner.visible = show_notice and not _notice_is_danger
	var hovered_ctrl: Control = get_viewport().gui_get_hovered_control()
	if hovered_ctrl != _last_hovered_control:
		_last_hovered_control = hovered_ctrl
		if hovered_ctrl is BaseButton and not (hovered_ctrl as BaseButton).disabled:
			AudioManager.play_sfx(&"ui_hover", 0.05)
		elif hovered_ctrl is HSlider and (hovered_ctrl as HSlider).editable:
			AudioManager.play_sfx(&"ui_hover", 0.05)


func show_page(page: String, keep_world: bool = false) -> void:
	_active_page = page
	if rich_tooltip != null:
		rich_tooltip.dismiss()
	touch_controls.call("set_gameplay_enabled", page == "hud")
	if debug_dock != null:
		debug_dock.visible = (page == "hud") and OS.is_debug_build()
	if run_timer != null:
		run_timer.visible = page == "hud"
	if page in ["upgrade", "pause", "result", "settings", "shop", "codex"]:
		notice_neutral_banner.hide()
		notice_danger_banner.hide()
	if page != "hud":
		dawn_wash.visible = false
		dawn_wash.color.a = 0.0
		update_threat_indicators([], 0.0)
	for key: String in _pages:
		_pages[key].visible = key == page or (
			keep_world and key == "hud" and page != "result")
	backdrop.visible = not keep_world and page not in [
		"hud", "menu", "prepare", "shop", "codex", "settings", "result"]
	currency.visible = backdrop.visible
	status.visible = backdrop.visible
	match page:
		"menu":
			$Menu.call("focus_default")
		"prepare":
			$Prepare.call("focus_default")
		"pause":
			pause_view.call("focus_default")
		"result":
			result_view.call("focus_default")
		"settings":
			options_view.call("focus_default")
		"codex":
			codex_view.focus_default()
		"shop":
			shop_view.focus_default()


func post_notice(text: String, kind: String = "") -> void:
	var clean: String = text.strip_edges()
	if clean.is_empty():
		return
	var is_danger: bool = kind == "danger"
	if kind.is_empty():
		is_danger = _is_danger_notice(clean)
	_notice_is_danger = is_danger
	var prefix: String = "⚠ " if is_danger else "✦ "
	var formatted: String = clean if (clean.begins_with("⚠") or clean.begins_with("✦")) \
		else prefix + clean
	notice.text = formatted
	notice_danger_label.text = formatted
	_notice_left = 4.6 if is_danger else 4.2
	var can_show: bool = _active_page not in [
		"upgrade", "pause", "result", "settings", "shop", "codex"]
	notice_danger_banner.visible = can_show and is_danger
	notice_neutral_banner.visible = can_show and not is_danger


func _is_danger_notice(text: String) -> bool:
	for token: String in ["夜魇", "暗潮", "暗夜加深", "凝视", "迷雾", "裂隙", "坍缩",
			"降临", "现身", "狂潮", "首领", "精英"]:
		if text.contains(token) and not text.contains("伏诛") and not text.contains("遗落"):
			return true
	return false


func present_profile(stardust: int, shards: int) -> void:
	currency.text = "✦ %d 星砂     ◇ %d 灯芯碎片" % [stardust, shards]
	$Menu.call("present_profile", stardust, shards)


func present_prepare(data: Dictionary) -> void:
	$Prepare.call("fill", data)


func present_shop(data: Dictionary) -> void:
	shop_view.fill(data)


func present_codex(data: Dictionary) -> void:
	codex_view.fill(data)


func present_choices(cards: Array[Dictionary], rerolls: int,
		build_state: Dictionary = {}) -> void:
	$Upgrade.call("fill", cards, rerolls, build_state)


func _on_page_command_requested(action: String, value: String) -> void:
	command_requested.emit(action, value)


func _on_debug_command(action: String, payload: Dictionary) -> void:
	debug_command_requested.emit(action, payload)


func populate(container: Container, cards: Array[Dictionary], action: String) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()
	for entry: Dictionary in cards:
		var scene: PackedScene = UPGRADE_CARD if action == "upgrade" else CARD
		var card: NightCard = scene.instantiate() as NightCard
		container.add_child(card)
		card.setup(str(entry.id), str(entry.heading), str(entry.body), bool(entry.get("enabled", true)))
		card.set_art(str(entry.get("art_id", "")))
		card.selected.connect(_on_card_selected.bind(action, card))
		if action == "upgrade":
			card.reveal(float(card.get_index()) * 0.08)
	if action == "upgrade" and container.get_child_count() > 0:
		(container.get_child(0) as Control).grab_focus()


func update_threat_indicators(markers: Array[Dictionary], delta: float) -> void:
	if _threat_pointers.is_empty():
		return
	if _active_page != "hud" or markers.is_empty():
		for ptr: ThreatPointer in _threat_pointers:
			ptr.dismiss()
		return
	var vp_size: Vector2 = size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	var pad_x: float = 54.0
	var pad_top: float = 112.0
	var pad_bottom: float = 118.0
	var box_center: Vector2 = Vector2(vp_size.x * 0.5, (pad_top + vp_size.y - pad_bottom) * 0.5)
	var half_x: float = maxf(60.0, vp_size.x * 0.5 - pad_x)
	var half_y: float = maxf(60.0, (vp_size.y - pad_top - pad_bottom) * 0.5)
	var shown: int = mini(markers.size(), _threat_pointers.size())
	for idx: int in range(_threat_pointers.size()):
		var ptr: ThreatPointer = _threat_pointers[idx]
		if idx >= shown:
			ptr.dismiss()
			continue
		var marker: Dictionary = markers[idx]
		var target_pos: Vector2 = marker.get("screen_pos", box_center)
		var dir: Vector2 = target_pos - box_center
		if dir.length_squared() < 1.0:
			dir = marker.get("world_offset", Vector2.RIGHT)
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		dir = dir.normalized()
		var tx: float = half_x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
		var ty: float = half_y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
		var edge_pos: Vector2 = box_center + dir * minf(tx, ty)
		ptr.present(marker, edge_pos, dir.angle(), delta)


func update_hud(data: Dictionary) -> void:
	_last_hud = data
	health_bar.max_value = float(data.max_health)
	health_bar.value = float(data.health)
	fuel_bar.max_value = float(data.max_fuel)
	fuel_bar.value = float(data.fuel)
	xp_bar.max_value = float(data.xp_required)
	xp_bar.value = float(data.xp)
	var dawn_val: float = clampf(float(data.dawn), 0.0, 1.0)
	dawn_bar.value = dawn_val * 100.0
	stats.text = str(data.stats)
	build_label.text = str(data.build)
	skill_button.disabled = not bool(data.skill_ready)
	ultimate_button.disabled = not bool(data.ultimate_ready)
	boss_bar.visible = float(data.boss_hp) > 0.0
	boss_label.visible = boss_bar.visible
	boss_bar.max_value = maxf(1.0, float(data.boss_max))
	boss_bar.value = float(data.boss_hp)
	boss_label.text = str(data.boss_name)
	var dawn_skin: ShaderMaterial = dawn_art.material as ShaderMaterial
	if dawn_skin != null:
		dawn_skin.set_shader_parameter("dawn", dawn_val)
	var cooldown_left: float = float(data.get("active_left", 0.0))
	var cooldown_total: float = maxf(1.0, float(data.get("active_cooldown", 8.0)))
	var energy_ratio: float = clampf(float(data.fuel) / maxf(1.0, float(data.max_fuel)), 0.0, 1.0)
	var has_one_bar: bool = energy_ratio + 0.002 >= (1.0 / 3.0)
	if energy_gauge != null:
		energy_gauge.set_character(str(data.get("character_id", "ah_ying")))
		energy_gauge.set_values(
			energy_ratio,
			(1.0 - cooldown_left / cooldown_total) if has_one_bar else clampf(energy_ratio * 3.0, 0.0, 0.99),
			energy_ratio
		)
	var hurt_v: float = clampf(float(data.get("hurt_vignette", 0.0)), 0.0, 1.0)
	var sh_v: float = clampf(float(data.get("shield_vignette", 0.0)), 0.0, 1.0)
	if hurt_vignette != null:
		hurt_vignette.visible = (hurt_v > 0.01 or sh_v > 0.01) and _active_page == "hud"
		var h_mat: ShaderMaterial = hurt_vignette.material as ShaderMaterial
		if h_mat != null:
			h_mat.set_shader_parameter(&"hurt_intensity", hurt_v)
			h_mat.set_shader_parameter(&"shield_intensity", sh_v)
	var xp_ratio: float = clampf(float(data.xp) / maxf(1.0, float(data.xp_required)), 0.0, 1.0)
	var hero_lv: int = int(data.get("level", 1))
	timer_label.text = str(data.get("elapsed_text", "00:00"))
	var wash_alpha: float = clampf(float(data.get("dawn_wash", 0.0)), 0.0, 0.96)
	dawn_wash.visible = wash_alpha > 0.005 and _active_page == "hud"
	dawn_wash.color.a = wash_alpha
	dawn_percent.text = "%d%%" % roundi(dawn_val * 100.0)
	active_key.text = Settings.key_label(&"flare").split("/")[0].strip_edges()
	ultimate_key.text = Settings.key_label(&"ultimate").split("/")[0].strip_edges()
	active_cooldown.text = "%.1f" % cooldown_left if cooldown_left > 0.0 else ""
	%PauseButton.tooltip_text = Settings.key_label(&"pause")
	if data.has("passive_state"):
		passive_slot.present(data["passive_state"] as Dictionary)
	passive_slot.set_xp_progress(xp_ratio, hero_lv)
	var arts: Dictionary = data.get("arts", {})
	var awakened: Dictionary = data.get("awakened", {})
	var cd_left_map: Dictionary = data.get("weapon_cd_left", {})
	var cd_max_map: Dictionary = data.get("weapon_cd_max", {})
	var ids: Array = arts.keys()
	for index: int in range(_slots.size()):
		var id: String = str(ids[index]) if index < ids.size() else ""
		_slots[index].present(id, int(arts.get(id, 0)), awakened.has(id),
			float(cd_left_map.get(id, 0.0)), float(cd_max_map.get(id, 0.0)))
	_active_tags.clear()
	var raw_tags: Variant = data.get("synergy_tags", [])
	if raw_tags is Array:
		for item: Variant in raw_tags:
			_active_tags.append(str(item))
	for i: int in range(_tag_pins.size()):
		var has_pin: bool = i < _active_tags.size()
		_tag_pins[i].visible = has_pin
		if has_pin:
			_tag_pins[i].texture = NightIcons.tag_texture(_active_tags[i])


func _on_slot_hover_changed(hovered: bool, slot: Control, item_id: String) -> void:
	if not hovered or _active_page != "hud":
		rich_tooltip.dismiss()
		return
	var details_map: Dictionary = _last_hud.get("art_tooltips", {}) \
		if _last_hud.get("art_tooltips") is Dictionary else {}
	var payload: Dictionary = details_map.get(item_id, {}) \
		if details_map.get(item_id) is Dictionary else {}
	if not payload.is_empty():
		AudioManager.play_sfx(&"ui_hover", 0.05)
		var local_rect: Rect2 = Rect2(slot.global_position - $HUD/ReferenceLayout.global_position,
			slot.size)
		rich_tooltip.present_card(local_rect, payload)


func _on_passive_hover_changed(hovered: bool, slot: Control) -> void:
	if not hovered or _active_page != "hud":
		rich_tooltip.dismiss()
		return
	var pstate: Dictionary = _last_hud.get("passive_state", {}) \
		if _last_hud.get("passive_state") is Dictionary else {}
	if pstate.is_empty():
		return
	AudioManager.play_sfx(&"ui_hover", 0.05)
	var hero_id: String = str(pstate.get("hero_id", "ah_ying"))
	var local_rect: Rect2 = Rect2(slot.global_position - $HUD/ReferenceLayout.global_position,
		slot.size)
	var sig_name: String = str(pstate.get("sig_name", ""))
	var sig_rank: int = int(pstate.get("sig_rank", 1))
	var sig_awk: bool = bool(pstate.get("sig_awakened", false))
	var sig_pwr: float = float(pstate.get("sig_power", 0.0))
	var p_title: String = "%s · %s" % [sig_name, str(pstate.get("name", "角色天赋"))] \
		if not sig_name.is_empty() else str(pstate.get("name", "角色天赋"))
	var sig_row_val: String = "%s · 伤害 %.0f" \
		% ["✦ 已觉醒" if sig_awk else ("Lv.%d/5" % sig_rank), sig_pwr]
	var payload: Dictionary = {
		"icon": NightIcons.hero_passive_texture(hero_id),
		"title": p_title,
		"row1": {"key": "本命灯技", "value": sig_row_val},
		"row2": {"key": "天生天赋", "value": str(pstate.get("summary", ""))},
	}
	if float(pstate.get("charge_ratio", 0.0)) > 0.0:
		payload["meter_label"] = "蓄力"
		payload["meter_ratio"] = float(pstate.get("charge_ratio", 0.0))
		payload["meter_text"] = "%d%%" % roundi(float(pstate.get("charge_ratio", 0.0)) * 100.0)
	elif float(pstate.get("cd_left", 0.0)) > 0.0:
		var ratio: float = 1.0 - float(pstate.get("cd_left", 0.0)) \
			/ maxf(0.1, float(pstate.get("cd_max", 10.0)))
		payload["meter_label"] = "重构"
		payload["meter_ratio"] = ratio
		payload["meter_text"] = "%.1fs" % float(pstate.get("cd_left", 0.0))
	rich_tooltip.present_card(local_rect, payload)


func _on_tag_pin_hover(hovered: bool, pin_index: int) -> void:
	if not hovered or _active_page != "hud" or pin_index < 0 or pin_index >= _active_tags.size():
		rich_tooltip.dismiss()
		return
	AudioManager.play_sfx(&"ui_hover", 0.05)
	var tag: String = _active_tags[pin_index]
	var pin: Control = _tag_pins[pin_index]
	var local_rect: Rect2 = Rect2(pin.global_position - $HUD/ReferenceLayout.global_position,
		pin.size)
	rich_tooltip.present_card(local_rect, {
		"icon": NightIcons.tag_texture(tag),
		"title": "流派印记 · " + NightIcons.tag_label(tag),
		"tags": [tag],
		"row1": {"key": "流派协同", "value": "强化同属性被动与技能构筑倍率"},
	})


func _on_hud_hover(hovered: bool, zone: String) -> void:
	if not hovered or _active_page != "hud" or _last_hud.is_empty():
		rich_tooltip.dismiss()
		return
	AudioManager.play_sfx(&"ui_hover", 0.05)
	var layout_origin: Vector2 = $HUD/ReferenceLayout.global_position
	match zone:
		"dawn":
			var dawn_v: float = clampf(float(_last_hud.get("dawn", 0.0)), 0.0, 1.0)
			var boss_alive: bool = float(_last_hud.get("boss_hp", 0.0)) > 0.0
			var stage_note: String = "击败夜魇推进黎明" if boss_alive \
				else ("80% 夜魇降临" if dawn_v < 0.8 else "即将迎来黎明")
			rich_tooltip.present_card(Rect2(dawn_hover.global_position - layout_origin, dawn_hover.size), {
				"icon": NightIcons.texture_for("star"),
				"title": "黎明进度",
				"meter_label": "天亮",
				"meter_ratio": dawn_v,
				"meter_text": "%d%%" % roundi(dawn_v * 100.0),
				"row1": {"key": "首领节点", "value": stage_note},
				"row2": {"key": "守夜用时", "value": str(_last_hud.get("elapsed_text", "00:00"))},
			})
		"skill":
			var cd_l: float = float(_last_hud.get("active_left", 0.0))
			var cd_t: float = maxf(1.0, float(_last_hud.get("active_cooldown", 8.0)))
			var bars: int = int(_last_hud.get("energy_bars", 0))
			var ready_str: String = "就绪" if (cd_l <= 0.05 and bars >= 1) \
				else ("%.1fs" % cd_l if cd_l > 0.05 else "蓄能中")
			rich_tooltip.present_card(Rect2(skill_button.global_position - layout_origin, skill_button.size), {
				"icon": NightIcons.texture_for("lantern"),
				"title": str(_last_hud.get("active_name", "主动灯术")),
				"meter_label": "状态",
				"meter_ratio": (1.0 - cd_l / cd_t) if bars >= 1 else 0.0,
				"meter_text": ready_str,
				"row1": {"key": "当前蓄能", "value": "%d / 3 格" % bars},
				"row2": {"key": "释放消耗", "value": "1 格能量"},
			})
		"ultimate":
			var chg: float = clampf(float(_last_hud.get("charge_fraction", 0.0)), 0.0, 1.0)
			var bars_u: int = int(_last_hud.get("energy_bars", 0))
			rich_tooltip.present_card(Rect2(ultimate_button.global_position - layout_origin, ultimate_button.size), {
				"icon": NightIcons.texture_for("pulse"),
				"title": str(_last_hud.get("ultimate_name", "终极灯术")),
				"meter_label": "蓄能",
				"meter_ratio": chg,
				"meter_text": "已蓄满" if bars_u >= 3 else "%d / 3 格" % bars_u,
				"row1": {"key": "释放消耗", "value": "全部 3 格能量"},
			})


func fill_settings(data: Dictionary) -> void:
	options_view.call("fill", data)


func present_pause(data: Dictionary) -> void:
	pause_view.call("fill_pause", data)


func pause_action_control(action: String) -> Button:
	return pause_view.call("get_action_control", action) as Button


func present_result(data: Dictionary) -> void:
	result_view.call("fill", data)


func get_result_data() -> Dictionary:
	return result_view.call("get_result_data") as Dictionary


func result_action_control(action: String) -> Button:
	return result_view.call("get_action_control", action) as Button


func settings_action_control(action: String) -> Button:
	return options_view.call("get_action_control", action) as Button


func result_snapshot() -> Image:
	return result_view.call("snapshot") as Image


func present_photo_status(message: String, detail: String = "") -> void:
	result_view.call("set_photo_status", message, detail)


func _on_result_action_requested(action: String) -> void:
	command_requested.emit(action, "")


func _on_pressed(action: String) -> void:
	command_requested.emit(action, "")


func _on_card_selected(id: String, action: String, card: NightCard) -> void:
	if action == "upgrade" and card.icon != null:
		if _flight_tween != null:
			_flight_tween.kill()
		card_flight.texture = card.icon
		card_flight.global_position = card.get_global_rect().get_center() - Vector2(32, 32)
		card_flight.scale = Vector2.ONE
		card_flight.modulate = Color.WHITE
		card_flight.visible = true
		var target: Vector2 = _slots[0].get_global_rect().get_center() - Vector2(32, 32)
		_flight_tween = create_tween().set_ignore_time_scale(true)
		_flight_tween.tween_property(card_flight, "global_position", target, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_flight_tween.parallel().tween_property(card_flight, "scale", Vector2(0.75, 0.75), 0.3)
		_flight_tween.tween_property(card_flight, "modulate:a", 0.0, 0.12)
		_flight_tween.tween_callback(card_flight.hide)
	command_requested.emit(action, id)


func _on_slider_changed(value: float, action: String) -> void:
	command_requested.emit(action, str(value))


func _on_toggled(value: bool, action: String) -> void:
	command_requested.emit(action, "1" if value else "0")
