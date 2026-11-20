class_name NightPausePanel
extends Control
## 无状态暂停界面（场景优先）：居中标题 + 4 卡片状态栏 + 左可滚 18 属性槽 + 右当前构筑与可滚灯芯特质槽 + 底部一行三按钮。

signal command_requested(action: String, value: String)

const STAT_ROW_SCENE: PackedScene = preload("res://ui/pause/pause_stat_row.tscn")
const EQUIP_SLOT_SCENE: PackedScene = preload("res://ui/common/equipment_slot/equipment_slot.tscn")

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

var _has_data: bool = false

@onready var _time_value: Label = %TimeValue
@onready var _kills_value: Label = %KillsValue
@onready var _level_value: Label = %LevelValue
@onready var _health_value: Label = %HealthValue
@onready var _stat_list: VBoxContainer = %StatList
@onready var _sig_slot: Button = %SigSlot
@onready var _sig_name: Label = %SigName
@onready var _art_slots: Array[Button] = [%ArtOne, %ArtTwo, %ArtThree, %ArtFour]
@onready var _passive_grid: GridContainer = %PassiveGrid
@onready var _build_detail: Label = %BuildDetail
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _end_button: Button = %EndButton
@onready var _close_button: Button = %Close


func _ready() -> void:
	if not _has_data:
		fill(_sample_preview_data())


func fill(data: Dictionary) -> void:
	_has_data = true
	if not is_node_ready():
		return
	_time_value.text = str(data.get("elapsed_text", "00:00"))
	_kills_value.text = str(int(data.get("kills", 0)))
	_level_value.text = "Lv.%d" % maxi(1, int(data.get("level", 1)))
	var hp_now: int = roundi(float(data.get("health", 100.0)))
	var hp_max: int = maxi(1, roundi(float(data.get("max_health", 100.0))))
	_health_value.text = "%d / %d" % [hp_now, hp_max]

	_populate_attributes(data.get("attributes", []) as Array)

	var sig_data: Dictionary = data.get("signature", {}) \
		if data.get("signature") is Dictionary else {}
	if sig_data.is_empty():
		sig_data = {"id": "", "kind": "signature", "rank": 0, "name": "本命主灯", "description": ""}
	_sig_slot.call("present", sig_data)
	_sig_name.text = "[主灯] %s" % str(sig_data.get("name", "流萤点星"))

	var arts_raw: Array = data.get("arts", []) as Array
	for idx: int in range(_art_slots.size()):
		var entry: Dictionary = arts_raw[idx] as Dictionary \
			if idx < arts_raw.size() and arts_raw[idx] is Dictionary \
			else {"id": "", "kind": "art", "rank": 0}
		_art_slots[idx].call("present", entry)

	_populate_passives(data.get("wicks", []) as Array, data.get("traits", []) as Array)
	_build_detail.text = "悬停或选中槽位查看灯术、灯芯与特质效果"


func focus_default() -> void:
	_resume_button.grab_focus()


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
	return null


func _populate_attributes(items: Array) -> void:
	for child: Node in _stat_list.get_children():
		_stat_list.remove_child(child)
		child.queue_free()
	var current_group: String = ""
	for raw: Variant in items:
		if not raw is Dictionary:
			continue
		var entry: Dictionary = raw as Dictionary
		var grp: String = str(entry.get("group", ""))
		if not grp.is_empty() and grp != current_group:
			current_group = grp
			var header_row: PauseStatRow = STAT_ROW_SCENE.instantiate() as PauseStatRow
			_stat_list.add_child(header_row)
			header_row.setup("", grp, "", false, true)
		var sid: String = str(entry.get("id", ""))
		var sname: String = str(entry.get("name", sid))
		var sval: String = str(entry.get("value", "0"))
		var boosted: bool = DEFAULT_VALUES.has(sid) and sval != DEFAULT_VALUES[sid]
		if sid == "move_speed" and not sval.contains("+0%"):
			boosted = true
		var row: PauseStatRow = STAT_ROW_SCENE.instantiate() as PauseStatRow
		_stat_list.add_child(row)
		row.setup(STAT_GLYPHS.get(sid, "✦"), sname, sval, boosted, false)


func _populate_passives(wicks_raw: Array, traits_raw: Array) -> void:
	for child: Node in _passive_grid.get_children():
		_passive_grid.remove_child(child)
		child.queue_free()
	var items: Array[Dictionary] = []
	for i: int in range(6):
		if i < wicks_raw.size() and wicks_raw[i] is Dictionary:
			var w: Dictionary = (wicks_raw[i] as Dictionary).duplicate(true)
			w["kind"] = "wick"
			items.append(w)
		else:
			items.append({"id": "", "kind": "wick", "rank": 0})
	for raw_t: Variant in traits_raw:
		if raw_t is Dictionary:
			var t: Dictionary = (raw_t as Dictionary).duplicate(true)
			t["kind"] = "trait"
			items.append(t)
	for item: Dictionary in items:
		var slot: Button = EQUIP_SLOT_SCENE.instantiate() as Button
		slot.custom_minimum_size = Vector2(68.0, 74.0)
		_passive_grid.add_child(slot)
		slot.call("present", item)
		slot.detail_requested.connect(_on_slot_detail)


func _on_slot_detail(data: Dictionary) -> void:
	var item_id: String = str(data.get("id", ""))
	var kind: String = str(data.get("kind", "art"))
	if item_id.is_empty():
		_build_detail.text = "空灯术槽 · 升级三选一时可填充" if kind == "art" else "空灯芯槽 · 机制灯芯共 6 格"
		return
	var rank_val: int = int(data.get("rank", 1))
	var tag_str: String = "主灯" if kind == "signature" else (
		"特质" if kind == "trait" else ("灯芯" if kind == "wick" else "灯术"))
	var awk_str: String = " · ✦已觉醒" if bool(data.get("awakened", false)) else " · Lv.%d" % rank_val
	_build_detail.text = "[%s] %s%s — %s" % [
		tag_str, str(data.get("name", item_id)), awk_str, str(data.get("description", ""))]


func _on_action(action: String) -> void:
	command_requested.emit(action, "")


func _sample_preview_data() -> Dictionary:
	return {
		"elapsed_text": "04:18",
		"kills": 412,
		"level": 12,
		"health": 265.0,
		"max_health": 265.0,
		"signature": {"id": "sig_ying", "kind": "signature", "rank": 3,
			"name": "流萤点星", "description": "自动索敌连发萤火微光，命中附加萤火标记"},
		"arts": [
			{"id": "beacon", "kind": "art", "rank": 4, "name": "灯桩结界", "description": "落满定位桩连线成圈引爆残核"},
			{"id": "orbit", "kind": "art", "rank": 3, "name": "环灯", "description": "绕身旋转的灯火持续灼烧近身影团"},
		],
		"wicks": [
			{"id": "split", "kind": "wick", "rank": 3, "name": "分火棱镜", "description": "投射数量与总威力提升"},
			{"id": "burn", "kind": "wick", "rank": 2, "name": "炽焰灯芯", "description": "命中概率灼烧暗影"},
		],
		"traits": [
			{"id": "bottle", "kind": "trait", "rank": 3, "name": "聚萤瓶", "description": "经验获取与拾取范围提升"},
			{"id": "agile", "kind": "trait", "rank": 2, "name": "疾风羽", "description": "提升移速与闪避率"},
		],
		"attributes": [
			{"group": "基础属性", "id": "max_hp", "name": "最大生命", "value": "265"},
			{"group": "基础属性", "id": "attack", "name": "攻击力", "value": "42"},
			{"group": "基础属性", "id": "defense", "name": "防御", "value": "22 (18%)"},
			{"group": "进攻特质", "id": "crit_chance", "name": "暴击率", "value": "13%"},
			{"group": "进攻特质", "id": "crit_damage", "name": "暴击伤害", "value": "168%"},
			{"group": "进攻特质", "id": "haste", "name": "技能急速", "value": "+12%"},
			{"group": "生存特质", "id": "dodge", "name": "闪避率", "value": "14%"},
			{"group": "机动范围", "id": "move_speed", "name": "移动速度", "value": "209 (+16%)"},
			{"group": "成长运气", "id": "luck", "name": "幸运", "value": "15"},
		],
	}
