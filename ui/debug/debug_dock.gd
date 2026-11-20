class_name NightDebugDock
extends PanelContainer
## 仅限开发试玩（Debug）的左侧垂直调试栏：倍速切换、即时升级、掉落觉醒箱、指定刷怪与直获技能/觉醒。

signal debug_command(action: String, payload: Dictionary)

const CONTENT: NightContent = preload("res://core/data/night_content.tres")

var _collapsed: bool = false
var _skill_catalog: Array[Dictionary] = []
var _disable_slot_buttons: Array[Button] = []
var _disable_slot_masks: Array[ColorRect] = []
var _disabled_slots: Array[bool] = [false, false, false, false, false]
var _slot_names: Array[String] = ["普攻", "空", "空", "空", "空"]

@onready var _speed_button: Button = $Margin/VBox/Header/SpeedButton
@onready var _toggle_button: Button = $Margin/VBox/Header/ToggleButton
@onready var _body: VBoxContainer = $Margin/VBox/Body
@onready var _enemy_option: OptionButton = $Margin/VBox/Body/EnemyOption
@onready var _spawn_count: SpinBox = $Margin/VBox/Body/SpawnRow/SpawnCount
@onready var _skill_option: OptionButton = $Margin/VBox/Body/SkillOption
@onready var _disable_slot_0: Button = $Margin/VBox/Body/DisableRow/DisableSlot0
@onready var _disable_slot_1: Button = $Margin/VBox/Body/DisableRow/DisableSlot1
@onready var _disable_slot_2: Button = $Margin/VBox/Body/DisableRow/DisableSlot2
@onready var _disable_slot_3: Button = $Margin/VBox/Body/DisableRow/DisableSlot3
@onready var _disable_slot_4: Button = $Margin/VBox/Body/DisableRow/DisableSlot4
@onready var _disable_mask_0: ColorRect = $Margin/VBox/Body/DisableRow/DisableSlot0/DisableMask
@onready var _disable_mask_1: ColorRect = $Margin/VBox/Body/DisableRow/DisableSlot1/DisableMask
@onready var _disable_mask_2: ColorRect = $Margin/VBox/Body/DisableRow/DisableSlot2/DisableMask
@onready var _disable_mask_3: ColorRect = $Margin/VBox/Body/DisableRow/DisableSlot3/DisableMask
@onready var _disable_mask_4: ColorRect = $Margin/VBox/Body/DisableRow/DisableSlot4/DisableMask


func _ready() -> void:
	visible = OS.is_debug_build()
	_disable_slot_buttons = [
		_disable_slot_0, _disable_slot_1, _disable_slot_2, _disable_slot_3, _disable_slot_4
	]
	_disable_slot_masks = [
		_disable_mask_0, _disable_mask_1, _disable_mask_2, _disable_mask_3, _disable_mask_4
	]
	_populate_enemies()
	_populate_skills("ah_ying")
	set_speed_scale(1.0)
	set_disabled_slots([false, false, false, false, false])
	_apply_collapse_state()


func configure_for_hero(hero_id: String) -> void:
	_populate_skills(hero_id)


func set_debug_enabled(enabled: bool) -> void:
	visible = enabled


func set_speed_scale(speed_mult: float) -> void:
	if _speed_button == null:
		return
	var text_scale: String = "%.1fx" % speed_mult \
		if not is_equal_approx(speed_mult, roundf(speed_mult)) \
		else "%dx" % roundi(speed_mult)
	_speed_button.text = "倍速 " + text_scale


func set_slot_disabled(slot_index: int, disabled: bool) -> void:
	if slot_index < 0 or slot_index >= _disable_slot_buttons.size():
		return
	_disabled_slots[slot_index] = disabled
	_disable_slot_buttons[slot_index].set_pressed_no_signal(disabled)
	_disable_slot_masks[slot_index].visible = disabled
	_refresh_slot_tooltip(slot_index)


func set_disabled_slots(states: Array[bool]) -> void:
	for idx: int in range(_disable_slot_buttons.size()):
		var disabled: bool = idx < states.size() and states[idx]
		set_slot_disabled(idx, disabled)


func set_slot_names(names: Array[String]) -> void:
	for idx: int in range(_slot_names.size()):
		if idx < names.size() and not names[idx].is_empty():
			_slot_names[idx] = names[idx]
		else:
			_slot_names[idx] = "普攻" if idx == 0 else "空"
		_refresh_slot_tooltip(idx)


func _refresh_slot_tooltip(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _disable_slot_buttons.size():
		return
	var prefix: String = "普攻" if slot_index == 0 else ("%d号位" % slot_index)
	var skill_name: String = _slot_names[slot_index]
	var status: String = "已禁用，点击恢复" if _disabled_slots[slot_index] else "点击禁用"
	_disable_slot_buttons[slot_index].tooltip_text = "%s：%s（%s）" \
		% [prefix, skill_name, status]


func toggle_collapsed() -> void:
	_collapsed = not _collapsed
	_apply_collapse_state()


func _apply_collapse_state() -> void:
	if _body != null:
		_body.visible = not _collapsed
	if _toggle_button != null:
		_toggle_button.text = "展开" if _collapsed else "收起"
	reset_size()


func _populate_enemies() -> void:
	if _enemy_option == null:
		return
	_enemy_option.clear()
	for idx: int in range(CONTENT.enemies.size()):
		var entry: Dictionary = CONTENT.enemies[idx]
		var ename: String = str(entry.get("name", "影团"))
		var eid: String = str(entry.get("id", ""))
		var suffix: String = " [首领]" if bool(entry.get("is_boss", false)) \
			else (" [精英]" if eid in ["elite", "shield", "scissors"] else "")
		_enemy_option.add_item(ename + suffix, idx)


func _populate_skills(hero_id: String) -> void:
	if _skill_option == null:
		return
	_skill_option.clear()
	_skill_catalog.clear()
	var hero_entry: Dictionary = CONTENT.find_entry(CONTENT.characters, hero_id)
	var sig_id: String = str(hero_entry.get("signature", "sig_ying"))
	var sig_entry: Dictionary = CONTENT.find_entry(CONTENT.signatures, sig_id)
	if not sig_entry.is_empty():
		_skill_catalog.append({"kind": "signature", "id": sig_id})
		_skill_option.add_item("[主灯] " + str(sig_entry.get("name", "本命灯技")))
	for art: Dictionary in CONTENT.arts:
		var aid: String = str(art.get("id", ""))
		_skill_catalog.append({"kind": "art", "id": aid})
		_skill_option.add_item("[主动] " + str(art.get("name", aid)))
	for wick: Dictionary in CONTENT.wicks:
		var wid: String = str(wick.get("id", ""))
		_skill_catalog.append({"kind": "wick", "id": wid})
		_skill_option.add_item("[被动] " + str(wick.get("name", wid)))


func _release_controls_focus() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()


func _on_speed_pressed() -> void:
	_release_controls_focus()
	debug_command.emit("speed_cycle", {})


func _on_toggle_pressed() -> void:
	_release_controls_focus()
	toggle_collapsed()


func _on_level_up_pressed() -> void:
	_release_controls_focus()
	debug_command.emit("level_up", {})


func _on_chest_pressed() -> void:
	_release_controls_focus()
	debug_command.emit("spawn_chest", {})


func _on_spawn_enemies_pressed() -> void:
	_release_controls_focus()
	var selected_idx: int = maxi(0, _enemy_option.selected)
	var enemy_index: int = _enemy_option.get_item_id(selected_idx) \
		if _enemy_option.item_count > 0 else 0
	var count: int = clampi(roundi(_spawn_count.value), 1, 50)
	debug_command.emit("spawn_enemies", {"enemy_index": enemy_index, "count": count})


func _on_grant_skill_pressed() -> void:
	_release_controls_focus()
	var idx: int = _skill_option.selected
	if idx >= 0 and idx < _skill_catalog.size():
		debug_command.emit("grant_skill", _skill_catalog[idx].duplicate())


func _on_max_skill_pressed() -> void:
	_release_controls_focus()
	var idx: int = _skill_option.selected
	if idx >= 0 and idx < _skill_catalog.size():
		debug_command.emit("max_skill", _skill_catalog[idx].duplicate())


func _on_dawn_jump_pressed() -> void:
	_release_controls_focus()
	debug_command.emit("dawn_jump", {"step": 0.15})


func _on_heal_pressed() -> void:
	_release_controls_focus()
	debug_command.emit("refill_hero", {})


func _on_disable_slot_pressed(slot_index: int) -> void:
	_release_controls_focus()
	debug_command.emit("toggle_skill_slot", {"slot": slot_index})
