class_name ReferenceCodex
extends Control
## 书屋守夜典籍（无状态视图）：以对开胡桃木典籍展示主动灯术、流派灯芯、暗影生态与守夜要诀。

signal command_requested(action: String, value: String)

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const ENEMY_TEXTURES: Dictionary[String, Texture2D] = {
	"round": preload("res://entities/enemies/shadow/animations/rest_pose.tres"),
	"bat": preload("res://entities/enemies/bat/animations/rest_pose.tres"),
	"moth": preload("res://entities/enemies/moth/animations/rest_pose.tres"),
	"worm": preload("res://entities/enemies/worm/animations/rest_pose.tres"),
	"mist": preload("res://entities/enemies/mist/animations/rest_pose.tres"),
	"elite": preload("res://entities/enemies/elite/animations/rest_pose.tres"),
	"eye": preload("res://entities/enemies/eye/animations/rest_pose.tres"),
	"witch": preload("res://entities/enemies/witch/animations/rest_pose.tres"),
	"shield": preload("res://entities/enemies/shield/animations/rest_pose.tres"),
	"scissors": preload("res://entities/enemies/scissors/animations/rest_pose.tres"),
}
const ENEMY_GUIDES: Dictionary[String, Dictionary] = {
	"round": {
		"role": "基础影团",
		"trait": "成群结队朝提灯合围，压缩移动与走位空间。",
		"counter": "击败后留下暗影残核；用《灯桩结界》成圈聚拢引爆可获双倍经验与灯火。",
	},
	"bat": {
		"role": "游走飞影",
		"trait": "保持在光域外缘盘旋游走，周期性发射紫黑暗影飞弹。",
		"counter": "留意紫黑弹道横向走位躲避，或用《光棱》《回旋星》远程清扫。",
	},
	"moth": {
		"role": "突袭飞蛾",
		"trait": "中距离停顿 0.45 秒拉出琥珀红冲锋箭头预警，高速直线扑击并扣减灯火。",
		"counter": "见红色直线箭头立即侧移躲开，扑空后飞蛾会陷入短暂硬直。",
	},
	"worm": {
		"role": "蚀地暗虫",
		"trait": "吟唱 0.75 秒紫色圆形预警圈，在地面留下减速蚀光暗沼。",
		"counter": "提前绕开紫色预警圈，避免在暗沼内停留损耗提灯能量。",
	},
	"mist": {
		"role": "重装雾团",
		"trait": "高生命厚重雾体，周期性吟唱铺设大范围蚀光毒沼封锁路线。",
		"counter": "利用穿透或范围灯术持续削血，配合结界成圈净化场地。",
	},
	"elite": {
		"role": "精英暗影",
		"trait": "周期性读条 0.9 秒释放扩散吸光暗环，大范围抽取提灯能量。",
		"counter": "走出暗环范围，或用《灯桩结界》成圈 /《光脉》/ Space 主动技直接打断。",
	},
	"shield": {
		"role": "持盾精英",
		"trait": "正面高举弧形紫盾减免 75% 直线弹幕，近身蓄力扇形重劈预警。",
		"counter": "绕至背后输出，或用《灯桩结界》连线成圈瞬间震碎护盾并造成眩晕。",
	},
	"scissors": {
		"role": "切桩刺客",
		"trait": "优先高速冲向场上尚未闭合的定位桩发动剪击破坏。",
		"counter": "列为最高优先集火目标，或携带【分裂棱镜】加速投桩闭合结界。",
	},
	"eye": {
		"role": "夜魇首领",
		"trait": "萤火草坡 80% 黎明节点降临，施放多段凝视光束与环形暗潮预警。",
		"counter": "借结界成圈对夜魇造成额外净化增伤，击败掉落灯芯碎片并迎来黎明。",
	},
	"witch": {
		"role": "夜魇首领",
		"trait": "晶石洞 80% 黎明节点降临，编织迷雾法阵并召唤影团围剿。",
		"counter": "善用晶石折射与五级觉醒超武快速破阵，击败即可驱散长夜。",
	},
}
const WICK_TIERS: Dictionary[String, String] = {
	"split": "1→5 级：投射数量、定位桩上限与总威力同步提升，更快铺满结界并扩大弹幕覆盖。",
	"burn": "1→5 级：命中概率灼烧暗影随级提升；击败敌人必定留下高能暗影残核。",
	"pull": "1→5 级：命中附带聚怪牵引；《灯桩结界》成圈吸附范围随等级大幅扩张。",
	"scope": "1→5 级：技能与结界范围扩大且弹体穿透提升（星川可将溢出范围转化为暴击伤害）。",
	"haste": "1→5 级：技能急速提升；施法时按概率直接返还半数冷却时间。",
	"guard": "1→5 级：结界成圈或施放 Space 主动技时，获得临时护罩与短暂移速加成。",
	"bottle": "1→5 级：经验值获取 +18% → +90%，并扩大萤火拾取吸附范围。",
	"lifesteal": "1→5 级：击败暗影回复 1.5 → 7.5 生命，命中首领额外按概率汲取生命。",
	"armor": "1→5 级：受到伤害减免 10% → 42%，受击时向四周震出晶刺反伤。",
	"barrier": "1→5 级：获得 18 → 74 点灵光护盾，脱离受击 6 秒后自动充能再生。",
	"regen": "1→5 级：最大生命 +20 → +100（立即回复），并持续恢复 0.8 → 4.0 点/秒生命。",
}

var _tiles: Array[CodexEntryTile] = []
var _tab_buttons: Array[Button] = []
var _current_tab: int = 0
var _selected_by_tab: Dictionary[int, String] = {
	0: "beacon",
	1: "split",
	2: "round",
}
var _discoveries: Dictionary = {}
var _wins: int = 0
var _total_loops: int = 0

@onready var _dawn_label: Label = %DawnLabel
@onready var _loop_label: Label = %LoopLabel
@onready var _awaken_label: Label = %AwakenLabel
@onready var _entries_scroll: ScrollContainer = %EntriesScroll
@onready var _entries_grid: GridContainer = %EntriesGrid
@onready var _guide_left_box: VBoxContainer = %GuideLeftBox
@onready var _detail_view: VBoxContainer = %DetailView
@onready var _guide_right_view: VBoxContainer = %GuideRightView
@onready var _detail_icon: TextureRect = %DetailIcon
@onready var _detail_title: Label = %DetailTitle
@onready var _tag_pill_1: PanelContainer = %TagPill1
@onready var _tag_pill_2: PanelContainer = %TagPill2
@onready var _detail_tag_icon_1: TextureRect = %DetailTagIcon1
@onready var _detail_tag_label_1: Label = %DetailTagLabel1
@onready var _detail_tag_icon_2: TextureRect = %DetailTagIcon2
@onready var _detail_tag_label_2: Label = %DetailTagLabel2
@onready var _role_pill: PanelContainer = %RolePill
@onready var _detail_role_label: Label = %DetailRoleLabel
@onready var _detail_desc: Label = %DetailDesc
@onready var _awaken_box: VBoxContainer = %AwakenBox
@onready var _formula_base_icon: TextureRect = %FormulaBaseIcon
@onready var _formula_base_name: Label = %FormulaBaseName
@onready var _formula_tag_icon_1: TextureRect = %FormulaTagIcon1
@onready var _formula_tag_icon_2: TextureRect = %FormulaTagIcon2
@onready var _formula_awaken_icon: TextureRect = %FormulaAwakenIcon
@onready var _formula_awaken_name: Label = %FormulaAwakenName
@onready var _awaken_status_label: Label = %AwakenStatusLabel
@onready var _awaken_desc_label: Label = %AwakenDescLabel
@onready var _info_box: PanelContainer = %InfoBox
@onready var _info_heading: Label = %InfoHeading
@onready var _info_body: Label = %InfoBody
@onready var _inset_frame: PanelContainer = %InsetFrame
@onready var _tab_arts: Button = %TabArts
@onready var _tab_wicks: Button = %TabWicks
@onready var _tab_bestiary: Button = %TabBestiary
@onready var _tab_guide: Button = %TabGuide
@onready var _close_button: Button = %Close
@onready var _codex_summary: RichTextLabel = %CodexSummary


func _ready() -> void:
	for child: Node in _entries_grid.get_children():
		var tile: CodexEntryTile = child as CodexEntryTile
		if tile != null:
			_tiles.append(tile)
	_tab_buttons = [_tab_arts, _tab_wicks, _tab_bestiary, _tab_guide]
	_populate_hero_guide_cards()
	if get_tree().current_scene == self:
		fill({
			"wins": NightProfile.wins,
			"total_loops": NightProfile.total_loops,
			"discoveries": NightProfile.discoveries,
		})
		focus_default()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().current_scene != self or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		command_requested.emit("menu", "")


func fill(data: Dictionary) -> void:
	_wins = int(data.get("wins", 0))
	_total_loops = int(data.get("total_loops", 0))
	_discoveries.clear()
	var raw_disc: Variant = data.get("discoveries", [])
	if raw_disc is Array:
		for item: Variant in raw_disc:
			_discoveries[str(item)] = true
	elif raw_disc is Dictionary:
		for k: Variant in raw_disc:
			if bool((raw_disc as Dictionary)[k]):
				_discoveries[str(k)] = true
	var awakened_count: int = 0
	for art: Dictionary in CONTENT.arts:
		if _discoveries.has(str(art.get("id", "")) + "_awaken"):
			awakened_count += 1
	_dawn_label.text = "☼ 黎明 %d" % _wins
	_loop_label.text = "△ 成圈 %d" % _total_loops
	_awaken_label.text = "✦ 已觉醒 %d/%d" % [awakened_count, CONTENT.arts.size()]
	_codex_summary.text = str(data.get("summary_text", _build_summary_text()))
	_refresh_tab()


func select_tab(tab_index: int) -> void:
	_current_tab = clampi(tab_index, 0, 3)
	_refresh_tab()


func select_entry(entry_id: String) -> void:
	if _current_tab < 0 or _current_tab > 2 or entry_id.is_empty():
		return
	_selected_by_tab[_current_tab] = entry_id
	for tile: CodexEntryTile in _tiles:
		if tile.visible:
			tile.set_selected(tile.entry_id == entry_id)
	_refresh_right_detail()


func get_current_tab() -> int:
	return _current_tab


func get_summary_node() -> RichTextLabel:
	return _codex_summary


func focus_default() -> void:
	if _current_tab == 3:
		_tab_guide.grab_focus()
		return
	var target_id: String = _selected_by_tab.get(_current_tab, "")
	for tile: CodexEntryTile in _tiles:
		if tile.visible and tile.entry_id == target_id:
			tile.grab_focus()
			return
	if not _tiles.is_empty() and _tiles[0].visible:
		_tiles[0].grab_focus()
	else:
		_close_button.grab_focus()


func get_action_control(action: String) -> Button:
	match action:
		"menu", "codex_back", "close":
			return _close_button
		"tab_arts":
			return _tab_arts
		"tab_wicks":
			return _tab_wicks
		"tab_bestiary":
			return _tab_bestiary
		"tab_guide":
			return _tab_guide
	for tile: CodexEntryTile in _tiles:
		if tile.visible and tile.entry_id == action:
			return tile
	return null


func _populate_hero_guide_cards() -> void:
	var cards: Array[Node] = _guide_left_box.get_children()
	for i: int in range(mini(cards.size(), CONTENT.characters.size())):
		var row: Control = cards[i] as Control
		var hero: Dictionary = CONTENT.characters[i]
		var hid: String = str(hero.get("id", "ah_ying"))
		var icon_node: TextureRect = row.get_node("HBox/Icon") as TextureRect
		var title_node: Label = row.get_node("HBox/TextCol/Title") as Label
		var desc_node: Label = row.get_node("HBox/TextCol/Desc") as Label
		if icon_node != null:
			icon_node.texture = NightIcons.hero_passive_texture(hid)
		if title_node != null:
			title_node.text = "%s · 天生被动【%s】" % [
				str(hero.get("name", "")),
				str(hero.get("passive_name", "")),
			]
		if desc_node != null:
			desc_node.text = str(hero.get("passive", ""))


func _refresh_tab() -> void:
	for i: int in range(_tab_buttons.size()):
		_tab_buttons[i].set_pressed_no_signal(i == _current_tab)
	var is_guide: bool = _current_tab == 3
	_entries_scroll.visible = not is_guide
	_detail_view.visible = not is_guide
	_guide_left_box.visible = is_guide
	_guide_right_view.visible = is_guide
	if is_guide:
		return
	var catalog: Array[Dictionary] = _current_catalog()
	var selected_id: String = _selected_by_tab.get(_current_tab, "")
	if CONTENT.find_entry(catalog, selected_id).is_empty() and not catalog.is_empty():
		selected_id = str(catalog[0].get("id", ""))
		_selected_by_tab[_current_tab] = selected_id
	for i: int in range(_tiles.size()):
		var tile: CodexEntryTile = _tiles[i]
		if i >= catalog.size():
			tile.visible = false
			continue
		tile.visible = true
		var item: Dictionary = catalog[i]
		var id: String = str(item.get("id", ""))
		var tags: Array[String] = _extract_tags(item)
		var sub: String = ""
		if _current_tab == 2:
			var guide_info: Dictionary = ENEMY_GUIDES.get(id, {})
			sub = str(guide_info.get("role", "暗影"))
		tile.present(
			id,
			str(item.get("name", "")),
			_icon_for_tab(_current_tab, id),
			tags,
			sub,
			id == selected_id
		)
	_refresh_right_detail()


func _refresh_right_detail() -> void:
	var catalog: Array[Dictionary] = _current_catalog()
	var selected_id: String = _selected_by_tab.get(_current_tab, "")
	var entry: Dictionary = CONTENT.find_entry(catalog, selected_id)
	if entry.is_empty():
		return
	var id: String = str(entry.get("id", ""))
	var tags: Array[String] = _extract_tags(entry)
	_detail_icon.texture = _icon_for_tab(_current_tab, id)
	_detail_title.text = str(entry.get("name", ""))
	_tag_pill_1.visible = tags.size() >= 1
	if tags.size() >= 1:
		_detail_tag_icon_1.texture = NightIcons.tag_texture(tags[0])
		_detail_tag_label_1.text = NightIcons.tag_label(tags[0])
	_tag_pill_2.visible = tags.size() >= 2
	if tags.size() >= 2:
		_detail_tag_icon_2.texture = NightIcons.tag_texture(tags[1])
		_detail_tag_label_2.text = NightIcons.tag_label(tags[1])
	_role_pill.visible = _current_tab == 2
	_awaken_box.visible = _current_tab == 0
	_inset_frame.visible = _current_tab == 0
	_info_box.visible = _current_tab != 0
	if _current_tab == 0:
		_detail_desc.text = str(entry.get("description", ""))
		var art_tex: Texture2D = NightIcons.texture_for(id)
		_formula_base_icon.texture = art_tex
		_formula_base_name.text = str(entry.get("name", ""))
		_formula_tag_icon_1.visible = tags.size() >= 1
		if tags.size() >= 1:
			_formula_tag_icon_1.texture = NightIcons.tag_texture(tags[0])
		_formula_tag_icon_2.visible = tags.size() >= 2
		if tags.size() >= 2:
			_formula_tag_icon_2.texture = NightIcons.tag_texture(tags[1])
		_formula_awaken_icon.texture = art_tex
		_formula_awaken_name.text = str(entry.get("awaken", ""))
		var discovered: bool = _discoveries.has(id + "_awaken")
		_awaken_status_label.text = "✦ 已觉醒" if discovered else "✦ 五级觉醒"
		_awaken_desc_label.text = str(entry.get("awaken_description", ""))
	elif _current_tab == 1:
		_detail_desc.text = str(entry.get("description", ""))
		var matched_arts: PackedStringArray = PackedStringArray()
		for art: Dictionary in CONTENT.arts:
			var art_tags: Array[String] = _extract_tags(art)
			for t: String in tags:
				if art_tags.has(t):
					matched_arts.append(str(art.get("name", "")))
					break
		_info_heading.text = "被动强化（最高 %d 级 · 最多持有 6 种）" % int(entry.get("max_rank", 5))
		_info_body.text = "%s\n\n✦ 可联动觉醒的主动灯术：%s" % [
			WICK_TIERS.get(id, str(entry.get("description", ""))),
			"、".join(matched_arts),
		]
	elif _current_tab == 2:
		var guide: Dictionary = ENEMY_GUIDES.get(id, {})
		var hp: int = roundi(float(entry.get("health", 20.0)))
		var spd: int = roundi(float(entry.get("speed", 60.0)))
		_detail_role_label.text = "%s · 生命 %d · 移速 %d" % [
			str(guide.get("role", "暗影")),
			hp,
			spd,
		]
		_detail_desc.text = str(guide.get("trait", ""))
		_info_heading.text = "守夜应对与反制要诀"
		_info_body.text = str(guide.get("counter", ""))


func _current_catalog() -> Array[Dictionary]:
	match _current_tab:
		0:
			return CONTENT.arts
		1:
			return CONTENT.wicks
		2:
			return CONTENT.enemies
	return []


func _icon_for_tab(tab_idx: int, id: String) -> Texture2D:
	if tab_idx == 2:
		return ENEMY_TEXTURES.get(id, NightIcons.texture_for("firefly"))
	return NightIcons.texture_for(id)


func _extract_tags(entry: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = entry.get("tags", [])
	if raw is Array:
		for item: Variant in raw:
			out.append(str(item))
	return out


func _build_summary_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("守夜纪事：迎来黎明 %d 次 · 结界成圈 %d 次" % [_wins, _total_loops])
	for art: Dictionary in CONTENT.arts:
		var id: String = str(art.get("id", ""))
		var discovered: bool = _discoveries.has(id + "_awaken")
		lines.append("%s — %s（五级觉醒 → %s %s）" % [
			str(art.get("name", "")),
			str(art.get("description", "")),
			str(art.get("awaken", "")),
			"✦ 已觉醒" if discovered else "待点亮",
		])
	lines.append("守夜要诀：主动灯术满五级且持有匹配流派印记后，拾取阶段精英掉落的【觉醒契机】即可觉醒。")
	return "\n".join(lines)


func _on_tile_selected(entry_id: String) -> void:
	if not entry_id.is_empty() and str(_selected_by_tab.get(_current_tab, "")) != entry_id:
		AudioManager.play_sfx(&"ui_hover", 0.04)
	select_entry(entry_id)


func _on_tab_pressed(tab_index: int) -> void:
	if _current_tab != tab_index:
		AudioManager.play_sfx(&"ui_click", 0.03)
	select_tab(tab_index)


func _on_close_pressed() -> void:
	command_requested.emit("menu", "")
