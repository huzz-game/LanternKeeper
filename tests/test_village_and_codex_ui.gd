extends "res://tests/test_case.gd"
## 验证萤乡（ReferenceVillage）与书屋（ReferenceCodex）无状态视图契约、焦点闭环与主控集成。

const VILLAGE_SCENE: String = "res://ui/menus/reference_village/reference_village.tscn"
const CODEX_SCENE: String = "res://ui/menus/reference_codex/reference_codex.tscn"
const APP_SCENE: String = "res://game/night/lantern_keeper.tscn"
const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func test_village_fill_is_stateless_and_updates_cards_and_dock() -> void:
	var page: ReferenceVillage = add_scene(VILLAGE_SCENE) as ReferenceVillage
	watch_signals(page)
	var buildings: Array[Dictionary] = []
	for entry: Dictionary in CONTENT.buildings:
		var bid: String = str(entry.id)
		var rank: int = 2 if bid == "lamp" else 0
		buildings.append({
			"id": bid,
			"name": str(entry.name),
			"description": str(entry.description),
			"rank": rank,
			"max": int(entry.max),
			"cost": 42 if bid == "lamp" else int(entry.cost),
		})
	page.fill({
		"stardust": 1910,
		"shards": 5,
		"read_only": false,
		"buildings": buildings,
	})
	assert_eq((page.get_node("%StardustLabel") as Label).text, "✦ 1,910 星砂")
	assert_eq((page.get_node("%ShardLabel") as Label).text, "◇ 5 灯芯碎片")
	assert_eq((page.get_node("%DockTitle") as Label).text, "灯铺")
	assert_true((page.get_node("%PreviewLabel") as Label).text.contains("+6% → +9%"))
	assert_eq((page.get_node("%UpgradeButton") as Button).text, "✦ 42 点亮升级")
	assert_false((page.get_node("%UpgradeButton") as Button).disabled)
	var pips_row: HBoxContainer = page.get_node("%PipsRow") as HBoxContainer
	assert_true((pips_row.get_child(0).get_node("On") as Control).visible)
	assert_true((pips_row.get_child(1).get_node("On") as Control).visible)
	assert_false((pips_row.get_child(2).get_node("On") as Control).visible)
	page.select_building("clock")
	assert_eq((page.get_node("%DockTitle") as Label).text, "钟楼")
	assert_true((pips_row.get_child(5) as Control).visible)
	assert_false((pips_row.get_child(6) as Control).visible)
	assert_signal_not_emitted(page, "command_requested")


func test_village_selection_buy_and_focus_loop() -> void:
	var page: ReferenceVillage = add_scene(VILLAGE_SCENE) as ReferenceVillage
	watch_signals(page)
	page.fill({
		"stardust": 50,
		"shards": 1,
		"read_only": false,
		"buildings": [
			{"id": "lamp", "name": "灯铺", "description": "光域 +3%", "rank": 0, "max": 10, "cost": 20},
			{"id": "glass", "name": "琉璃坊", "description": "亮度 +3%", "rank": 0, "max": 10, "cost": 20},
			{"id": "oil", "name": "油坊", "description": "灯火上限 +5", "rank": 0, "max": 10, "cost": 20},
			{"id": "clinic", "name": "医馆", "description": "生命上限 +6", "rank": 0, "max": 10, "cost": 30},
			{"id": "flower", "name": "星标司", "description": "结界威力 +4%", "rank": 0, "max": 10, "cost": 30},
			{"id": "observatory", "name": "观星台", "description": "大招充能 +3%", "rank": 0, "max": 10, "cost": 60},
			{"id": "workshop", "name": "工坊", "description": "定位桩持续 +0.2 秒", "rank": 0, "max": 10, "cost": 40},
			{"id": "clock", "name": "钟楼", "description": "每 3 级重抽 +1", "rank": 6, "max": 6, "cost": 60},
		],
	})
	var card_flower: Button = page.get_action_control("flower")
	card_flower.pressed.emit()
	assert_eq(page.get_selected_id(), "flower")
	assert_signal_not_emitted(page, "command_requested")
	card_flower.pressed.emit()
	assert_signal_emitted_with(page, "command_requested", ["buy", "flower"])
	page.select_building("observatory")
	assert_true((page.get_node("%UpgradeButton") as Button).disabled)
	page.select_building("clock")
	assert_true((page.get_node("%UpgradeButton") as Button).disabled)
	assert_eq((page.get_node("%UpgradeButton") as Button).text, "✦ 已点亮满级")
	page.select_building("lamp")
	page.focus_default()
	var first: Control = get_viewport().gui_get_focus_owner()
	var current: Control = first
	var visited: Array[Control] = []
	for _i: int in range(10):
		assert_false(visited.has(current))
		visited.append(current)
		var next_ctrl: Control = current.get_node(current.focus_next) as Control
		assert_eq(next_ctrl.get_node(next_ctrl.focus_previous), current)
		current = next_ctrl
	assert_eq(current, first)
	assert_eq(visited.size(), 10)


func test_codex_four_tabs_and_v0_6_entries() -> void:
	var page: ReferenceCodex = add_scene(CODEX_SCENE) as ReferenceCodex
	watch_signals(page)
	page.fill({
		"wins": 3,
		"total_loops": 48,
		"discoveries": {"beacon_awaken": true, "firefly_awaken": true},
	})
	assert_eq((page.get_node("%DawnLabel") as Label).text, "☼ 黎明 3")
	assert_eq((page.get_node("%LoopLabel") as Label).text, "△ 成圈 48")
	assert_eq((page.get_node("%AwakenLabel") as Label).text, "✦ 已觉醒 2/8")
	assert_eq((page.get_node("%DetailTitle") as Label).text, "灯桩结界")
	assert_eq((page.get_node("%FormulaAwakenName") as Label).text, "天罗星阵")
	assert_eq((page.get_node("%AwakenStatusLabel") as Label).text, "✦ 已觉醒")
	page.select_entry("dandelion")
	assert_eq((page.get_node("%DetailTitle") as Label).text, "星絮")
	assert_eq((page.get_node("%FormulaAwakenName") as Label).text, "风之絮")
	assert_eq((page.get_node("%AwakenStatusLabel") as Label).text, "✦ 五级觉醒")
	page.select_tab(1)
	assert_eq(page.get_current_tab(), 1)
	assert_eq((page.get_node("%DetailTitle") as Label).text, "分裂棱镜")
	assert_true((page.get_node("%InfoBody") as Label).text.contains("定位桩上限"))
	page.select_entry("regen")
	assert_eq((page.get_node("%DetailTitle") as Label).text, "晨露生机")
	page.select_tab(2)
	page.select_entry("shield")
	assert_eq((page.get_node("%DetailTitle") as Label).text, "罩灯骑士")
	assert_true((page.get_node("%InfoBody") as Label).text.contains("震碎护盾"))
	page.select_tab(3)
	assert_true((page.get_node("%GuideLeftBox") as Control).visible)
	assert_true((page.get_node("%GuideRightView") as Control).visible)
	(page.get_node("%Close") as Button).pressed.emit()
	assert_signal_emitted_with(page, "command_requested", ["menu", ""])


func test_app_integration_hides_legacy_chrome_and_buys_building() -> void:
	var app: Node = add_scene(APP_SCENE)
	NightProfile.stardust = 100
	NightProfile.buildings.clear()
	app._on_command_requested("shop", "")
	assert_eq(app.page, "shop")
	assert_false(app.ui.backdrop.visible)
	assert_false(app.ui.currency.visible)
	assert_false(app.ui.status.visible)
	app._on_command_requested("buy", "lamp")
	assert_eq(int(NightProfile.buildings.get("lamp", 0)), 1)
	assert_eq(NightProfile.stardust, 80)
	(app.ui.shop_view.get_action_control("close") as Button).pressed.emit()
	assert_eq(app.page, "menu")
	NightProfile.discoveries.assign(["beacon_awaken", "prism_awaken"])
	app._on_command_requested("codex", "")
	assert_eq(app.page, "codex")
	assert_eq((app.ui.codex_view.get_node("%AwakenLabel") as Label).text, "✦ 已觉醒 2/8")
	(app.ui.codex_view.get_action_control("close") as Button).pressed.emit()
	assert_eq(app.page, "menu")
