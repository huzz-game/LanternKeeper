class_name RunSummaryModal
extends Control
## 暂停与结算统一弹窗（Scene-First 单场景驱动四种状态：暂停 / 胜利结算 / 战败结算 / 可复活与存档异常）。
## 左栏提供「角色属性 | 本夜战报」双页签一键互切；右栏 1+4 构筑与满宽零留白灯芯特质网格完全共用；
## 仅顶部标题横幅、第 4 张 KPI 卡与底部按钮栏随模式切换。

signal action_requested(action: String)
signal command_requested(action: String, value: String)
signal detail_requested(data: Dictionary)

const DATA: Script = preload("res://ui/run_end/reference_result/result_data.gd")
const DAMAGE_ROW_SCENE: PackedScene = preload(
	"res://ui/run_end/reference_result/damage_bar_row.tscn")
const STAT_ROW_SCENE: PackedScene = preload("res://ui/pause/pause_stat_row.tscn")
const EQUIP_SLOT_SCENE: PackedScene = preload(
	"res://ui/common/equipment_slot/equipment_slot.tscn")
const VICTORY_TITLE: ShaderMaterial = preload(
	"res://ui/run_end/reference_result/title_victory_material.tres")
const DEFEAT_TITLE: ShaderMaterial = preload(
	"res://ui/run_end/reference_result/title_defeat_material.tres")

const STAT_GLYPHS: Dictionary[String, String] = {
	"max_hp": "♥",
	"attack": "✦",
	"defense": "🛡",
	"crit_chance": "✺",
	"crit_damage": "✴",
	"haste": "⚡",
	"projectile_count": "❖",
	"pierce": "➤",
	"dodge": "≋",
	"hp_regen": "✚",
	"lifesteal": "◈",
	"max_shield": "⬡",
	"move_speed": "»",
	"skill_area": "◎",
	"light_radius": "☼",
	"pickup_radius": "◌",
	"xp_gain": "▲",
	"luck": "☘",
}

const DEFAULT_VALUES: Dictionary[String, String] = {
	"crit_chance": "5%",
	"crit_damage": "150%",
	"haste": "+0%",
	"projectile_count": "+0",
	"pierce": "+0",
	"dodge": "0%",
	"hp_regen": "0.0/秒",
	"lifesteal": "0.0",
	"max_shield": "0",
	"skill_area": "100%",
	"pickup_radius": "100%",
	"xp_gain": "100%",
	"luck": "0",
}

var _data: Dictionary = {}
var _has_data: bool = false
var _is_pause_mode: bool = false
var _active_left_tab: String = "report"

@onready var _dim: ColorRect = $Dim
@onready var _pause_header: HBoxContainer = %PauseHeader
@onready var _close_button: Button = %Close
@onready var _title_plate: Label = %TitlePlate
@onready var _title: Label = %Title
@onready var _time: Label = %TimeValue
@onready var _kills: Label = %KillsValue
@onready var _damage: Label = %DamageValue
@onready var _kpi_reward_row: HBoxContainer = %KpiRewardRow
@onready var _reward: Label = %RewardValue
@onready var _kpi_health_row: HBoxContainer = %KpiHealthRow
@onready var _health_value: Label = %HealthValue
@onready var _level_caption: Label = %LevelCaption
@onready var _left_header_title: Label = %LeftHeaderTitle
@onready var _build_header_title: Label = %BuildHeaderTitle
@onready var _tab_stats: Button = %TabStats
@onready var _tab_report: Button = %TabReport
@onready var _stats_pane: ScrollContainer = %StatsPane
@onready var _stat_list: GridContainer = %StatList
@onready var _report_pane: VBoxContainer = %ReportPane
@onready var _taken: Label = %TakenValue
@onready var _healed: Label = %HealedValue
@onready var _shield: Label = %ShieldValue
@onready var _damage_list: VBoxContainer = %DamageList
@onready var _damage_empty: Label = %DamageEmpty
@onready var _sig_slot: Button = %SigSlot
@onready var _arts: Array[Button] = [%ArtOne, %ArtTwo, %ArtThree, %ArtFour]
@onready var _passive_grid: GridContainer = %PassiveGrid
@onready var _passive_empty: Label = %PassiveEmpty
@onready var _detail: RichTextLabel = %Detail
@onready var _status: RichTextLabel = %Status
@onready var _pause_actions: HBoxContainer = %PauseActions
@onready var _end_button: Button = %EndButton
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _result_actions: HBoxContainer = %Actions
@onready var _revive: Button = %Revive
@onready var _retry: Button = %Retry
@onready var _return: Button = %Return
@onready var _discard: Button = %Discard
@onready var _retry_caption: Label = %RetryCaption


func _ready() -> void:
	if _has_data:
		if _is_pause_mode:
			fill_pause(_data)
		else:
			fill(_data)
	else:
		fill({})


func _unhandled_input(event: InputEvent) -> void:
	if not _is_pause_mode and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


func fill_pause(data: Dictionary) -> void:
	_is_pause_mode = true
	_data = DATA.snapshot(data)
	_has_data = true
	if not is_node_ready():
		return
	_dim.visible = true
	_pause_header.visible = true
	_title_plate.visible = false
	_kpi_reward_row.visible = false
	_kpi_health_row.visible = true
	_build_header_title.text = "当前构筑"

	_time.text = str(data.get("elapsed_text", _data.time_text))
	_kills.text = str(_data.kills_text)
	_damage.text = str(_data.damage_text)
	var hp_now: int = roundi(float(data.get("health", 100.0)))
	var hp_max: int = maxi(1, roundi(float(data.get("max_health", 100.0))))
	var lv: int = maxi(1, int(data.get("level", 1)))
	_health_value.text = "%d / %d" % [hp_now, hp_max]
	_level_caption.text = "生命值 · Lv.%d" % lv

	_apply_shared_body(data)
	_set_left_tab("stats")

	_status.visible = false
	_status.text = ""
	_pause_actions.visible = true
	_result_actions.visible = false


func fill(data: Dictionary) -> void:
	_is_pause_mode = false
	_data = DATA.snapshot(data)
	_has_data = true
	if not is_node_ready():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var had_focus: bool = focused != null and is_ancestor_of(focused)

	_dim.visible = true
	_pause_header.visible = false
	_title_plate.visible = true
	_kpi_reward_row.visible = true
	_kpi_health_row.visible = false
	_build_header_title.text = "本局构筑"

	var is_victory: bool = bool(_data.get("victory", false))
	_title.text = str(_data.title)
	_title.material = VICTORY_TITLE if is_victory else DEFEAT_TITLE
	_title_plate.theme_type_variation = &"VictoryTitle" if is_victory else &"DefeatTitle"

	_time.text = str(_data.time_text)
	_kills.text = str(_data.kills_text)
	_damage.text = str(_data.damage_text)
	_reward.text = str(_data.reward_text)

	_apply_shared_body(data)
	_set_left_tab("report")

	var can_revive: bool = bool(_data.get("can_revive", false))
	var saved: bool = bool(_data.get("saved", false))
	_pause_actions.visible = false
	_result_actions.visible = true
	_revive.visible = can_revive
	_discard.visible = bool(_data.show_discard)
	_retry.theme_type_variation = &"Button" if can_revive else &"PrimaryButton"
	_retry_caption.theme_type_variation = &"WoodCaption" if can_revive else &"PrimaryCaption"

	# 遵循 UI 信息克制规范：正常已保存状态不显示冗余的“本局奖励已保存”文案。
	_status.tooltip_text = str(_data.get("save_error", ""))
	if can_revive:
		_status.visible = true
		_status.text = "[center][img=22x22]" \
			+ "res://ui/run_end/reference_result/art/footer_clock.tres[/img]  " \
			+ "结束本局后领取奖励    |    本局可复活一次[/center]"
	elif saved:
		_status.visible = false
		_status.text = ""
	else:
		_status.visible = true
		_status.text = "[center][img=22x22]" \
			+ "res://ui/run_end/reference_result/art/footer_warning.tres[/img]  " \
			+ "本局奖励尚未保存    |    返回或重试时再次保存"
		var error_text: String = str(_data.get("save_error", ""))
		if not error_text.is_empty():
			_status.text += "\n[font_size=12]" + error_text.replace("[", "[lb]") + "[/font_size]"
		_status.text += "[/center]"

	focused = get_viewport().gui_get_focus_owner()
	if had_focus and (focused == null or not focused.is_visible_in_tree()):
		focus_default()


func focus_default() -> void:
	if _is_pause_mode:
		_resume_button.grab_focus()
	elif _revive.visible:
		_revive.grab_focus()
	else:
		_retry.grab_focus()


func get_action_control(action: String) -> Button:
	match action:
		"resume":
			return _resume_button
		"settings":
			return _settings_button
		"abandon":
			return _end_button
		"close":
			return _close_button
		"revive":
			return _revive
		"retry":
			return _retry
		"return":
			return _return
		"discard_unsaved":
			return _discard
	return null


func set_photo_status(_message: String, _detail_text: String = "") -> void:
	pass


func snapshot() -> Image:
	return null


func get_result_data() -> Dictionary:
	return _data.duplicate(true)


func _apply_shared_body(raw_data: Dictionary) -> void:
	_taken.text = str(_data.taken_text)
	_healed.text = str(_data.healed_text)
	_shield.text = str(_data.shield_text)
	_populate_attributes(raw_data.get("attributes", []) as Array
		if raw_data.get("attributes") is Array else [])
	_populate_damage_breakdown(_data.damage_breakdown as Array)

	_sig_slot.call("present", _data.signature)
	for index: int in range(_arts.size()):
		_arts[index].call("present", _data.arts[index])
	_populate_passives(_data.wicks as Array, _data.traits as Array)
	_detail.text = "悬停或选中灯术、灯芯与特质查看详情"


func _set_left_tab(tab_id: String) -> void:
	_active_left_tab = tab_id
	var is_stats: bool = tab_id == "stats"
	_stats_pane.visible = is_stats
	_report_pane.visible = not is_stats
	_left_header_title.text = "角色属性" if is_stats else "本夜战报"
	_tab_stats.button_pressed = is_stats
	_tab_report.button_pressed = not is_stats


func _populate_attributes(items: Array) -> void:
	for child: Node in _stat_list.get_children():
		_stat_list.remove_child(child)
		child.queue_free()
	for raw: Variant in items:
		if not raw is Dictionary:
			continue
		var entry: Dictionary = raw as Dictionary
		var sid: String = str(entry.get("id", ""))
		var sname: String = str(entry.get("name", sid))
		var sval: String = str(entry.get("value", "0"))
		var boosted: bool = DEFAULT_VALUES.has(sid) and sval != DEFAULT_VALUES[sid]
		if sid == "move_speed" and not sval.contains("+0%"):
			boosted = true
		var row: PauseStatRow = STAT_ROW_SCENE.instantiate() as PauseStatRow
		_stat_list.add_child(row)
		row.setup(STAT_GLYPHS.get(sid, "✦"), sname, sval, boosted, false)


func _populate_damage_breakdown(rows: Array) -> void:
	for child: Node in _damage_list.get_children():
		_damage_list.remove_child(child)
		child.queue_free()
	var valid_rows: Array[Dictionary] = []
	var top_damage: float = 1.0
	for raw: Variant in rows:
		if not raw is Dictionary:
			continue
		var entry: Dictionary = raw as Dictionary
		var dmg: float = float(entry.get("damage", 0.0))
		if dmg <= 0.5:
			continue
		valid_rows.append(entry)
		top_damage = maxf(top_damage, dmg)
	_damage_empty.visible = valid_rows.is_empty()
	for entry: Dictionary in valid_rows:
		var row: ResultDamageRow = DAMAGE_ROW_SCENE.instantiate() as ResultDamageRow
		_damage_list.add_child(row)
		var src_id: String = str(entry.get("id", ""))
		var icon_tex: Texture2D = _icon_for_damage_source(src_id)
		var dmg_val: float = float(entry.get("damage", 0.0))
		var share_ratio: float = float(entry.get("ratio", 0.0))
		row.setup(icon_tex, str(entry.get("name", src_id)), dmg_val,
			share_ratio, dmg_val / top_damage)


func _icon_for_damage_source(src_id: String) -> Texture2D:
	match src_id:
		"active":
			return NightIcons.texture_for("lantern")
		"ultimate":
			return NightIcons.texture_for("pulse")
		"ah_ying_spark", "sig_ying":
			return NightIcons.texture_for("sig_ying")
		"core_blast":
			return NightIcons.texture_for("burn")
		"thorns":
			return NightIcons.texture_for("armor")
		"radiant_nova":
			return NightIcons.texture_for("guard")
		_:
			return NightIcons.texture_for(src_id)


func _populate_passives(wicks_raw: Array, traits_raw: Array) -> void:
	for child: Node in _passive_grid.get_children():
		_passive_grid.remove_child(child)
		child.queue_free()
	var items: Array[Dictionary] = []
	for entry: Variant in wicks_raw:
		if entry is Dictionary and not str((entry as Dictionary).get("id", "")).is_empty():
			items.append(entry as Dictionary)
	for entry: Variant in traits_raw:
		if entry is Dictionary and not str((entry as Dictionary).get("id", "")).is_empty():
			items.append(entry as Dictionary)
	_passive_empty.visible = items.is_empty()
	for item: Dictionary in items:
		var slot: Button = EQUIP_SLOT_SCENE.instantiate() as Button
		slot.custom_minimum_size = Vector2(56.0, 56.0)
		_passive_grid.add_child(slot)
		slot.call("present", item)
		slot.detail_requested.connect(_on_detail)


func _on_tab_selected(tab_id: String) -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	_set_left_tab(tab_id)


func _on_action(action: String) -> void:
	if action == "revive" and not _revive.visible:
		return
	if action == "discard_unsaved" and not _discard.visible:
		return
	action_requested.emit(action)
	command_requested.emit(action, "")


func _on_detail(data: Dictionary) -> void:
	var item_id: String = str(data.get("id", ""))
	var kind: String = str(data.get("kind", "art"))
	var item_name: String = str(data.get("name", item_id))
	if item_id.is_empty():
		item_name = "空本命槽" if kind == "signature" else (
			"空灯术槽" if kind == "art" else ("空特质槽" if kind == "trait" else "空灯芯槽"))
		_detail.text = item_name
	else:
		var rank_val: int = int(data.get("rank", 1))
		var roman: String = ["", "I", "II", "III", "IV", "V"][clampi(rank_val, 0, 5)]
		var badge: String = "✦ 已觉醒" if bool(data.get("awakened", false)) else "阶位 " + roman
		var desc: String = str(data.get("description", ""))
		_detail.text = "%s (%s)  %s" % [item_name, badge, desc]
		if not str(data.get("recipe_name", "")).is_empty():
			_detail.text += "  · 觉醒搭配：" + str(data.recipe_name)
	detail_requested.emit(data.duplicate(true))
