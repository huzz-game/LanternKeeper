extends Control
## Presentation only. The controller owns pausing, choice validity, and reroll spending.

signal command_requested(action: String, value: String)

var _submitted: bool = false

@onready var _cards: Array[Button] = [$Cards/First, $Cards/Second, $Cards/Third]
@onready var _reroll: Button = $Footer/Reroll
@onready var _count: Label = $Footer/Reroll/Count
@onready var _passive: NightPassiveSlot = $BuildDock/PassiveSlot
@onready var _slots: Array[NightAbilitySlot] = [
	$BuildDock/Slots/Slot1,
	$BuildDock/Slots/Slot2,
	$BuildDock/Slots/Slot3,
	$BuildDock/Slots/Slot4,
]
@onready var _pins: Array[TextureRect] = [
	$BuildDock/SynergyPins/Pin1,
	$BuildDock/SynergyPins/Pin2,
	$BuildDock/SynergyPins/Pin3,
	$BuildDock/SynergyPins/Pin4,
	$BuildDock/SynergyPins/Pin5,
	$BuildDock/SynergyPins/Pin6,
]


func _ready() -> void:
	focus_default()


func fill(cards: Array[Dictionary], rerolls: int, build_state: Dictionary = {}) -> void:
	_submitted = false
	for index: int in range(_cards.size()):
		var card: Button = _cards[index]
		card.visible = index < cards.size()
		if index < cards.size():
			card.present(cards[index])
	_reroll.disabled = rerolls <= 0
	_count.text = str(maxi(0, rerolls))
	_reroll.tooltip_text = "重抽 · 剩余 %d 次" % maxi(0, rerolls)
	$BuildDock.visible = not build_state.is_empty()
	if not build_state.is_empty():
		var pstate: Dictionary = build_state.get("passive_state", {}) \
			if build_state.get("passive_state") is Dictionary else {}
		_passive.present(pstate)
		var arts: Dictionary = build_state.get("arts", {}) \
			if build_state.get("arts") is Dictionary else {}
		var awakened: Dictionary = build_state.get("awakened", {}) \
			if build_state.get("awakened") is Dictionary else {}
		var ids: Array = arts.keys()
		for i: int in range(_slots.size()):
			var id: String = str(ids[i]) if i < ids.size() else ""
			_slots[i].present(id, int(arts.get(id, 0)), awakened.has(id))
		var raw_tags: Variant = build_state.get("synergy_tags", [])
		var tags_arr: Array = raw_tags as Array if raw_tags is Array else []
		for i: int in range(_pins.size()):
			var has_tag: bool = i < tags_arr.size()
			_pins[i].visible = has_tag
			if has_tag:
				_pins[i].texture = NightIcons.tag_texture(str(tags_arr[i]))
	focus_default()


func focus_default() -> void:
	for card: Button in _cards:
		if card.visible and not card.disabled:
			card.grab_focus(true)
			return
	$Footer/Skip.grab_focus(true)


func _on_choice_pressed(index: int) -> void:
	if not _submitted and is_visible_in_tree() and _cards[index].visible \
			and not _cards[index].disabled:
		_submitted = true
		command_requested.emit("upgrade", str(index))


func _on_reroll_pressed() -> void:
	if not _submitted and is_visible_in_tree() and not _reroll.disabled:
		_submitted = true
		command_requested.emit("reroll", "")


func _on_skip_pressed() -> void:
	if not _submitted and is_visible_in_tree():
		_submitted = true
		command_requested.emit("skip", "")
