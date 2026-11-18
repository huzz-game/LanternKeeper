class_name ReferenceVillage
extends Control
## 萤乡局外建筑升级页（无状态视图）：展示 8 座建筑插画卡与底部点亮升级栏，所有写入由宿主控制器执行。

signal command_requested(action: String, value: String)

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const ATLAS: Texture2D = preload(
	"res://ui/menus/reference_village/art/building_illustrations.png"
)
const CELL_W: float = 224.0
const CELL_H: float = 122.0
const BUILDING_IDS: Array[String] = [
	"lamp", "glass", "oil", "clinic",
	"flower", "observatory", "workshop", "clock",
]

var _cards: Array[VillageBuildingCard] = []
var _pips: Array[Control] = []
var _art_map: Dictionary[String, Texture2D] = {}
var _entries: Array[Dictionary] = []
var _selected_id: String = "lamp"
var _stardust: int = 0
var _shards: int = 0
var _read_only: bool = false

@onready var _cards_grid: GridContainer = %CardsGrid
@onready var _pips_row: HBoxContainer = %PipsRow
@onready var _stardust_label: Label = %StardustLabel
@onready var _shard_label: Label = %ShardLabel
@onready var _dock_art: TextureRect = %DockArt
@onready var _dock_title: Label = %DockTitle
@onready var _preview_label: Label = %PreviewLabel
@onready var _upgrade_button: Button = %UpgradeButton
@onready var _close_button: Button = %Close


func _ready() -> void:
	_build_art_map()
	for child: Node in _cards_grid.get_children():
		var card: VillageBuildingCard = child as VillageBuildingCard
		if card != null:
			_cards.append(card)
	for pip_node: Node in _pips_row.get_children():
		var pip_ctrl: Control = pip_node as Control
		if pip_ctrl != null:
			_pips.append(pip_ctrl)
	if get_tree().current_scene == self:
		fill(_build_standalone_payload())
		focus_default()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().current_scene != self or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		command_requested.emit("menu", "")


func fill(data: Dictionary) -> void:
	_stardust = int(data.get("stardust", 0))
	_shards = int(data.get("shards", 0))
	_read_only = bool(data.get("read_only", false))
	_entries.clear()
	var raw_list: Variant = data.get("buildings", [])
	if raw_list is Array:
		for item: Variant in raw_list:
			if item is Dictionary:
				_entries.append((item as Dictionary).duplicate())
	if _entries.is_empty():
		_entries = _default_entries()
	if _find_entry(_selected_id).is_empty() and not _entries.is_empty():
		_selected_id = str(_entries[0].get("id", "lamp"))
	_stardust_label.text = "✦ %s 星砂" % _format_number(_stardust)
	_shard_label.text = "◇ %d 灯芯碎片" % _shards
	for i: int in range(_cards.size()):
		var card: VillageBuildingCard = _cards[i]
		if i >= _entries.size():
			card.visible = false
			continue
		card.visible = true
		var entry: Dictionary = _entries[i]
		var bid: String = str(entry.get("id", ""))
		var tex: Texture2D = _art_map.get(bid, null)
		card.present(entry, tex, bid == _selected_id)
	_refresh_dock()


func select_building(building_id: String) -> void:
	if _find_entry(building_id).is_empty():
		return
	_selected_id = building_id
	for card: VillageBuildingCard in _cards:
		card.set_selected(card.building_id == _selected_id)
	_refresh_dock()


func get_selected_id() -> String:
	return _selected_id


func focus_default() -> void:
	for card: VillageBuildingCard in _cards:
		if card.visible and card.building_id == _selected_id:
			card.grab_focus()
			return
	if not _cards.is_empty():
		_cards[0].grab_focus()


func get_action_control(action: String) -> Button:
	match action:
		"menu", "shop_back", "close":
			return _close_button
		"buy":
			return _upgrade_button
	for card: VillageBuildingCard in _cards:
		if card.building_id == action:
			return card
	return null


func _build_art_map() -> void:
	for idx: int in range(BUILDING_IDS.size()):
		var col: int = idx % 4
		var row: int = floori(float(idx) / 4.0)
		var region_tex: AtlasTexture = AtlasTexture.new()
		region_tex.atlas = ATLAS
		region_tex.region = Rect2(
			float(col) * CELL_W, float(row) * CELL_H, CELL_W, CELL_H
		)
		region_tex.filter_clip = true
		_art_map[BUILDING_IDS[idx]] = region_tex


func _build_standalone_payload() -> Dictionary:
	return {
		"stardust": NightProfile.stardust,
		"shards": NightProfile.shards,
		"read_only": NightProfile.read_only,
		"buildings": _default_entries(),
	}


func _default_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in CONTENT.buildings:
		var bid: String = str(entry.get("id", ""))
		var rank: int = int(NightProfile.buildings.get(bid, 0))
		var cost: int = NightProfile.building_cost(entry)
		out.append({
			"id": bid,
			"name": str(entry.get("name", "")),
			"description": str(entry.get("description", "")),
			"rank": rank,
			"max": int(entry.get("max", 10)),
			"cost": cost,
		})
	return out


func _find_entry(building_id: String) -> Dictionary:
	for entry: Dictionary in _entries:
		if str(entry.get("id", "")) == building_id:
			return entry
	return {}


func _refresh_dock() -> void:
	var entry: Dictionary = _find_entry(_selected_id)
	if entry.is_empty():
		return
	var bid: String = str(entry.get("id", ""))
	var bname: String = str(entry.get("name", ""))
	var rank: int = int(entry.get("rank", 0))
	var max_rank: int = int(entry.get("max", 10))
	var cost: int = int(entry.get("cost", 20))
	var maxed: bool = rank >= max_rank
	_dock_art.texture = _art_map.get(bid, null)
	_dock_title.text = bname
	for i: int in range(_pips.size()):
		var pip: Control = _pips[i]
		pip.visible = i < max_rank
		var lit: Control = pip.get_node("On") as Control
		if lit != null:
			lit.visible = i < rank
	_preview_label.text = _format_preview(bid, str(entry.get("description", "")), rank, max_rank)
	if maxed:
		_upgrade_button.disabled = true
		_upgrade_button.text = "✦ 已点亮满级"
	elif _read_only:
		_upgrade_button.disabled = true
		_upgrade_button.text = "存档只读"
	elif _stardust < cost:
		_upgrade_button.disabled = true
		_upgrade_button.text = "✦ %d 星砂不足" % cost
	else:
		_upgrade_button.disabled = false
		_upgrade_button.text = "✦ %d 点亮升级" % cost


func _format_preview(bid: String, desc: String, rank: int, max_rank: int) -> String:
	var maxed: bool = rank >= max_rank
	match bid:
		"lamp":
			return "光域加成  +%d%%（已满级）" % (max_rank * 3) if maxed \
				else "光域加成  +%d%% → +%d%%" % [rank * 3, (rank + 1) * 3]
		"glass":
			return "亮度加成  +%d%%（已满级）" % (max_rank * 3) if maxed \
				else "亮度加成  +%d%% → +%d%%" % [rank * 3, (rank + 1) * 3]
		"oil":
			return "灯火上限  +%d（已满级）" % (max_rank * 5) if maxed \
				else "灯火上限  +%d → +%d" % [rank * 5, (rank + 1) * 5]
		"clinic":
			return "生命上限  +%d（已满级）" % (max_rank * 6) if maxed \
				else "生命上限  +%d → +%d" % [rank * 6, (rank + 1) * 6]
		"flower":
			return "结界威力  +%d%%（已满级）" % (max_rank * 4) if maxed \
				else "结界威力  +%d%% → +%d%%" % [rank * 4, (rank + 1) * 4]
		"observatory":
			return "大招充能  +%d%%（已满级）" % (max_rank * 3) if maxed \
				else "大招充能  +%d%% → +%d%%" % [rank * 3, (rank + 1) * 3]
		"workshop":
			return "定位桩持续  +%.1f秒（已满级）" % (float(max_rank) * 0.2) if maxed \
				else "定位桩持续  +%.1f秒 → +%.1f秒" % [float(rank) * 0.2, float(rank + 1) * 0.2]
		"clock":
			return "每3级重抽 +1  （%d/%d 已满级）" % [max_rank, max_rank] if maxed \
				else "每3级重抽 +1  （%d/%d → %d/%d）" % [rank, max_rank, rank + 1, max_rank]
	return desc


func _format_number(val: int) -> String:
	var s: String = str(maxi(0, val))
	if s.length() <= 3:
		return s
	var parts: PackedStringArray = PackedStringArray()
	while s.length() > 3:
		parts.insert(0, s.substr(s.length() - 3, 3))
		s = s.substr(0, s.length() - 3)
	parts.insert(0, s)
	return ",".join(parts)


func _on_card_activated(building_id: String, was_selected: bool) -> void:
	if building_id.is_empty():
		return
	if not was_selected or _selected_id != building_id:
		AudioManager.play_sfx(&"ui_click", 0.03)
		select_building(building_id)
		return
	var entry: Dictionary = _find_entry(building_id)
	if entry.is_empty():
		return
	var maxed: bool = int(entry.get("rank", 0)) >= int(entry.get("max", 10))
	var cost: int = int(entry.get("cost", 20))
	if not maxed and not _read_only and _stardust >= cost:
		command_requested.emit("buy", building_id)


func _on_card_focused(building_id: String) -> void:
	if not building_id.is_empty() and _selected_id != building_id:
		AudioManager.play_sfx(&"ui_hover", 0.05)
	select_building(building_id)


func _on_upgrade_pressed() -> void:
	if not _selected_id.is_empty():
		command_requested.emit("buy", _selected_id)


func _on_close_pressed() -> void:
	command_requested.emit("menu", "")
