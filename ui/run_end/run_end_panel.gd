extends CanvasLayer
## 局末结算叠加面板：展示胜负、本局战绩、满灯油复活、双倍火种与重开/主菜单入口（自动适配 Steam/海外移动/TapTap 渠道）。

const MAIN_MENU_SCENE: String = "res://ui/menus/main_menu/main_menu.tscn"
const RUN_SCENE: String = "res://game/run.tscn"

var _last_embers_earned: int = 0
var _doubled: bool = false
var _paused_by_self: bool = false

@onready var _title_label: Label = %TitleLabel
@onready var _summary_label: Label = %SummaryLabel
@onready var _revive_button: Button = %ReviveButton
@onready var _double_embers_button: Button = %DoubleEmbersButton
@onready var _retry_button: Button = %RetryButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.run_ended.connect(_on_run_ended)
	PlatformServices.rewarded_ad_completed.connect(_on_rewarded_ad_completed)


func _exit_tree() -> void:
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false


func _on_run_ended(victory: bool, embers_earned: int) -> void:
	_last_embers_earned = embers_earned
	_doubled = false
	_title_label.text = "黎明降临 — 守夜成功" if victory else "灯火熄灭 — 守夜失败"
	_refresh_summary()
	var allow_blessing: bool = PlatformServices.is_rewarded_placement_available()
	var prefix: String = "激励视频：" if PlatformServices.uses_ad_for_blessing() else "圣所赐福："
	_revive_button.visible = (not victory and GameState.can_revive_run() and allow_blessing)
	_revive_button.disabled = false
	_revive_button.text = "%s满灯油复活 (本局剩余 1 次)" % prefix
	_double_embers_button.visible = allow_blessing
	_double_embers_button.disabled = false
	_double_embers_button.text = "%s灵魂火种翻倍 (+%d)" % [prefix, _last_embers_earned]
	visible = true
	get_tree().paused = true
	_paused_by_self = true
	if _revive_button.visible:
		_revive_button.grab_focus()
	else:
		_retry_button.grab_focus()


func _refresh_summary() -> void:
	var secs: int = roundi(GameState.elapsed_time)
	var mins_part: int = floori(float(secs) / 60.0)
	var secs_part: int = secs % 60
	var display_embers: int = _last_embers_earned * (2 if _doubled else 1)
	_summary_label.text = (
		"存活时长: %02d:%02d   |   最终等级: Lv.%d\n"
		+ "击退暗影: %d   |   本局收获灵魂火种: +%d\n"
		+ "累计灵魂火种: %d"
	) % [
		mins_part,
		secs_part,
		GameState.level,
		GameState.kills,
		display_embers,
		GameState.total_soul_embers,
	]


func _on_revive_button_pressed() -> void:
	if not GameState.can_revive_run():
		return
	_revive_button.disabled = true
	PlatformServices.request_rewarded_ad("revive_full_fuel")


func _on_double_embers_button_pressed() -> void:
	if _doubled or _last_embers_earned <= 0:
		return
	_double_embers_button.disabled = true
	PlatformServices.request_rewarded_ad("double_run_embers")


func _on_rewarded_ad_completed(placement: String, rewarded: bool) -> void:
	if not visible or not rewarded:
		return
	if placement == "revive_full_fuel":
		_unpause_self()
		GameState.revive_current_run()
		return
	if placement == "double_run_embers" and not _doubled:
		_doubled = true
		GameState.grant_bonus_meta_embers(_last_embers_earned)
		_double_embers_button.text = "已领取双倍灵魂火种"
		_refresh_summary()


func _unpause_self() -> void:
	visible = false
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false


func _on_retry_button_pressed() -> void:
	_unpause_self()
	get_tree().change_scene_to_file(RUN_SCENE)


func _on_main_menu_button_pressed() -> void:
	_unpause_self()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
