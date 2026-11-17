extends Control
## Presentation only. The controller owns pausing, choice validity, and reroll spending.

signal command_requested(action: String, value: String)

var _submitted: bool = false

@onready var _cards: Array[Button] = [$Cards/First, $Cards/Second, $Cards/Third]
@onready var _reroll: Button = $Footer/Reroll
@onready var _count: Label = $Footer/Reroll/Count


func _ready() -> void:
	focus_default()


func fill(cards: Array[Dictionary], rerolls: int) -> void:
	_submitted = false
	for index: int in range(_cards.size()):
		var card: Button = _cards[index]
		card.visible = index < cards.size()
		if index < cards.size():
			card.present(cards[index])
	_reroll.disabled = rerolls <= 0
	_count.text = str(maxi(0, rerolls))
	_reroll.tooltip_text = "重抽 · 剩余 %d 次" % maxi(0, rerolls)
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
