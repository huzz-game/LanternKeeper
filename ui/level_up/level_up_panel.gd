extends CanvasLayer
## 升级三选一叠加层面板：暂停局内时间并展示 3 项数据驱动赐福与重铸按钮。

var _choices: Array[UpgradeData] = []
var _paused_by_self: bool = false

@onready var _title_label: Label = %TitleLabel
@onready var _option_button_1: Button = %OptionButton1
@onready var _option_button_2: Button = %OptionButton2
@onready var _option_button_3: Button = %OptionButton3
@onready var _reroll_button: Button = %RerollButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.player_leveled_up.connect(_on_player_leveled_up)


func _exit_tree() -> void:
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false


func _on_player_leveled_up(new_level: int, choices: Array[UpgradeData]) -> void:
	_choices = choices
	_title_label.text = "灯火升华 (Lv.%d) — 选择一项赐福" % new_level
	_populate_buttons()
	visible = true
	get_tree().paused = true
	_paused_by_self = true
	if _option_button_1.visible:
		_option_button_1.grab_focus()


func _populate_buttons() -> void:
	var buttons: Array[Button] = [_option_button_1, _option_button_2, _option_button_3]
	for i in range(buttons.size()):
		var btn: Button = buttons[i]
		if i < _choices.size() and _choices[i] != null:
			var upg: UpgradeData = _choices[i]
			var next_rank: int = GameState.get_upgrade_rank(upg.id) + 1
			btn.text = "【%s Lv.%d】 %s" % [upg.title, next_rank, upg.description]
			btn.visible = true
			btn.disabled = false
		else:
			btn.visible = false
	_reroll_button.text = "重铸赐福 (剩余 %d 次)" % GameState.rerolls_left
	_reroll_button.disabled = (GameState.rerolls_left <= 0)


func _choose_index(index: int) -> void:
	var chosen: UpgradeData = _choices[index] if index >= 0 and index < _choices.size() else null
	visible = false
	if _paused_by_self:
		get_tree().paused = false
		_paused_by_self = false
	GameState.select_upgrade(chosen)


func _on_option_1_pressed() -> void:
	_choose_index(0)


func _on_option_2_pressed() -> void:
	_choose_index(1)


func _on_option_3_pressed() -> void:
	_choose_index(2)


func _on_reroll_button_pressed() -> void:
	if GameState.rerolls_left <= 0:
		return
	_choices = GameState.reroll_choices()
	_populate_buttons()
