extends Control
## Read-only result view. The controller owns saving, revival and photo export.

signal action_requested(action: String)
signal detail_requested(data: Dictionary)

const DATA: Script = preload("res://ui/run_end/reference_result/result_data.gd")
const VICTORY_TITLE: ShaderMaterial = preload(
	"res://ui/run_end/reference_result/title_victory_material.tres")
const DEFEAT_TITLE: ShaderMaterial = preload(
	"res://ui/run_end/reference_result/title_defeat_material.tres")

var _data: Dictionary = {}
var _has_data: bool = false

@onready var _title: Label = %Title
@onready var _title_plate: Label = %TitlePlate
@onready var _time: Label = %TimeValue
@onready var _bloom: Label = %BloomValue
@onready var _kills: Label = %KillsValue
@onready var _reward: Label = %RewardValue
@onready var _map: NightFlowerMap = %FlowerMap
@onready var _map_empty: Label = %MapEmpty
@onready var _photo: Button = %Photo
@onready var _photo_status: RichTextLabel = %PhotoStatus
@onready var _status: RichTextLabel = %Status
@onready var _detail: RichTextLabel = %Detail
@onready var _revive: Button = %Revive
@onready var _retry: Button = %Retry
@onready var _return: Button = %Return
@onready var _discard: Button = %Discard
@onready var _notice_layout: VBoxContainer = %NoticeLayout
@onready var _saved_layout: MarginContainer = %SavedLayout
@onready var _saved_retry: Button = %SavedRetry
@onready var _saved_return: Button = %SavedReturn
@onready var _actions: HBoxContainer = %Actions
@onready var _retry_caption: Label = %RetryCaption
@onready var _saved_divider: HSeparator = %SavedDivider
@onready var _arts: Array[Button] = [%ArtOne, %ArtTwo, %ArtThree, %ArtFour]
@onready var _wicks: Array[Button] = [%WickOne, %WickTwo, %WickThree, %WickFour]


func _ready() -> void:
	if _has_data:
		fill(_data)
	else:
		# F6 shows the actual empty-result state; no fabricated run statistics or map.
		fill({})


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		# Ending, reviving and discarding require their explicit flow buttons.
		get_viewport().set_input_as_handled()


func fill(data: Dictionary) -> void:
	_data = DATA.snapshot(data)
	_has_data = true
	if not is_node_ready():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var had_focus: bool = focused != null and is_ancestor_of(focused)
	_title.text = str(_data.title)
	_title.material = VICTORY_TITLE if bool(_data.get("victory", false)) else DEFEAT_TITLE
	_title_plate.theme_type_variation = &"VictoryTitle" if bool(_data.get("victory", false)) \
		else &"DefeatTitle"
	_time.text = str(_data.time_text)
	_bloom.text = str(_data.bloom_text)
	_kills.text = str(_data.kills_text)
	_reward.text = str(_data.reward_text)
	for index: int in range(4):
		_arts[index].call("present", _data.arts[index])
		_wicks[index].call("present", _data.wicks[index])
	var valid_map: bool = DATA.has_valid_progress(_data, 4096)
	_map.visible = valid_map
	_map_empty.visible = not valid_map
	_photo.disabled = not valid_map
	if valid_map:
		_map.present(_data.progress, bool(_data.get("cave", false)))
	_detail.text = "选择灯术或灯芯查看详情"
	_revive.visible = bool(_data.get("can_revive", false))
	_discard.visible = bool(_data.show_discard)
	_saved_layout.visible = bool(_data.get("saved", false)) and not _revive.visible
	_notice_layout.visible = not _saved_layout.visible
	_saved_divider.visible = _saved_layout.visible
	_actions.theme_type_variation = &"ReviveActions" if _revive.visible else &"HBoxContainer"
	_retry.theme_type_variation = &"Button" if _revive.visible else &"PrimaryButton"
	_retry_caption.theme_type_variation = &"WoodCaption" if _revive.visible else &"PrimaryCaption"
	_status.tooltip_text = str(_data.get("save_error", ""))
	if _revive.visible:
		_status.text = "[center][img=28x28]" \
			+ "res://ui/run_end/reference_result/art/footer_clock.tres[/img]  " \
			+ "结束本局后领取奖励    |    本局可复活一次[/center]"
	elif bool(_data.get("saved", false)):
		_status.text = "本局奖励已保存"
	else:
		_status.text = "[center][img=28x28]" \
			+ "res://ui/run_end/reference_result/art/footer_warning.tres[/img]  " \
			+ "本局奖励尚未保存    |    返回或重试时再次保存"
		var error_text: String = str(_data.get("save_error", ""))
		if not error_text.is_empty():
			_status.text += "\n[font_size=12]" + error_text.replace("[", "[lb]") \
				+ "[/font_size]"
		_status.text += "[/center]"
	set_photo_status("")
	# Fix focus after state transitions hide a previously focused action.
	focused = get_viewport().gui_get_focus_owner()
	if had_focus and (focused == null or not focused.is_visible_in_tree()):
		focus_default()


func focus_default() -> void:
	if _revive.visible:
		_revive.grab_focus()
	else:
		get_action_control("retry").grab_focus()


func get_action_control(action: String) -> Button:
	match action:
		"photo":
			return _photo
		"revive":
			return _revive
		"retry":
			return _saved_retry if _saved_layout.visible else _retry
		"return":
			return _saved_return if _saved_layout.visible else _return
		"discard_unsaved":
			return _discard
	return null


func set_photo_status(message: String, detail: String = "") -> void:
	var had_focus: bool = _photo_status.has_focus()
	var has_message: bool = not message.is_empty()
	_photo_status.text = message
	_photo_status.tooltip_text = (detail if not detail.is_empty() else message) \
		if has_message else ""
	_photo_status.focus_mode = Control.FOCUS_ALL if has_message else Control.FOCUS_NONE
	if had_focus and not has_message:
		focus_default()


func snapshot() -> Image:
	if not DATA.has_valid_progress(_data, 4096):
		return null
	return _map.snapshot()


func get_result_data() -> Dictionary:
	return _data.duplicate(true)


func _on_action(action: String) -> void:
	if action == "revive" and not _revive.visible:
		return
	if action == "discard_unsaved" and not _discard.visible:
		return
	if action == "photo" and _photo.disabled:
		return
	action_requested.emit(action)


func _on_detail(data: Dictionary) -> void:
	var item_name: String = str(data.get("name", data.get("id", "")))
	if item_name.is_empty():
		item_name = "空灯术槽" if str(data.get("kind", "art")) == "art" else "空灯芯槽"
	_detail.text = item_name + "  " + str(data.get("description", ""))
	if not str(data.get("recipe_name", "")).is_empty():
		_detail.text += "\n觉醒搭配 · " + str(data.recipe_name)
		_detail.text += "  " + str(data.get("recipe_description", ""))
	detail_requested.emit(data.duplicate(true))
