class_name ReferencePrepare
extends Control
## Approved portrait / pedestal / map composition. The app owns every game decision.

signal command_requested(action: String, value: String)

const HERO: Texture2D = preload("res://entities/player/ah_ying/ah_ying.png")
const FLOWER: Texture2D = preload("res://ui/menus/reference_prepare/hua_ling.tres")
const STAR: Texture2D = preload("res://ui/menus/reference_prepare/xing_chuan.tres")
const KETTLE: Texture2D = preload("res://ui/menus/reference_prepare/tong_hu.tres")
const HERO_FACE: Texture2D = preload("res://ui/menus/reference_prepare/face_ah_ying.tres")
const FLOWER_FACE: Texture2D = preload("res://ui/menus/reference_prepare/face_hua_ling.tres")
const STAR_FACE: Texture2D = preload("res://ui/menus/reference_prepare/face_xing_chuan.tres")
const KETTLE_FACE: Texture2D = preload("res://ui/menus/reference_prepare/face_tong_hu.tres")

var _selected_map: String = "meadow"

@onready var _portraits: Array[ReferenceHeroPortrait] = [
	$Canvas/HeroZero, $Canvas/HeroOne, $Canvas/HeroTwo, $Canvas/HeroThree]
@onready var _hero: TextureRect = $Canvas/Hero
@onready var _name: Label = $Canvas/HeroTitle
@onready var _passive: Label = $Canvas/Details/Passive/Text
@onready var _active: Label = $Canvas/Details/Active/Text
@onready var _ultimate: Label = $Canvas/Details/Ultimate/Text
@onready var _meadow: Button = $Canvas/Maps/Meadow
@onready var _crystal: Button = $Canvas/Maps/Crystal
@onready var _crystal_lock: Label = $Canvas/Maps/Crystal/Lock
@onready var _depth: Button = $Canvas/RunOptions/Depth
@onready var _mode: Button = $Canvas/RunOptions/Mode
@onready var _depart: Button = $Canvas/Depart
@onready var _depart_focus: TextureRect = $Canvas/Depart/FocusShape


func _ready() -> void:
	focus_default()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		command_requested.emit("menu", "")
		get_viewport().set_input_as_handled()


func fill(data: Dictionary) -> void:
	var heroes: Array = data.get("heroes", [])
	var selected: Dictionary = {}
	for index: int in range(mini(heroes.size(), _portraits.size())):
		if not heroes[index] is Dictionary:
			continue
		var entry: Dictionary = heroes[index]
		_portraits[index].fill(entry, _portrait_for(str(entry.get("id", "ah_ying"))))
		if bool(entry.get("selected", false)):
			selected = entry
	if not selected.is_empty():
		_hero.texture = _texture_for(str(selected.get("id", "ah_ying")))
		_name.text = "%s · %s" % [str(selected.get("name", "")),
			str(selected.get("subtitle", ""))]
		_passive.text = str(selected.get("passive", ""))
		_active.text = str(data.get("active", selected.get("active", "")))
		_ultimate.text = str(data.get("ultimate", selected.get("ultimate", "")))
	var detail: String = str(data.get("character_detail", ""))
	_hero.tooltip_text = detail if not detail.is_empty() else _name.text + "\n" + _passive.text
	_selected_map = str(data.get("map_id", "crystal" \
		if str(data.get("map_name", "萤火草坡")) == "晶石洞" else "meadow"))
	_meadow.set_pressed_no_signal(_selected_map == "meadow")
	_crystal.set_pressed_no_signal(_selected_map == "crystal")
	_crystal_lock.visible = not bool(data.get("crystal_unlocked", true))
	_depth.text = "夜深 %d  ↻" % int(data.get("depth", 1))
	_mode.text = str(data.get("mode", "标准夜")) + "  ↔"
	_depart.disabled = not bool(data.get("can_start", true))
	_depart.tooltip_text = "%s · %s · %s" % [str(data.get("map_name", "萤火草坡")),
		_depth.text, _mode.text]


func focus_default() -> void:
	_depart.grab_focus()


func _texture_for(id: String) -> Texture2D:
	match id:
		"hua_ling":
			return FLOWER
		"xing_chuan":
			return STAR
		"tong_hu":
			return KETTLE
	return HERO


func _on_hero_requested(id: String) -> void:
	command_requested.emit("hero", id)


func _portrait_for(id: String) -> Texture2D:
	match id:
		"hua_ling":
			return FLOWER_FACE
		"xing_chuan":
			return STAR_FACE
		"tong_hu":
			return KETTLE_FACE
	return HERO_FACE


func _on_map_pressed(id: String) -> void:
	# Existing application toggles on map intent; do not toggle when already selected.
	_meadow.set_pressed_no_signal(_selected_map == "meadow")
	_crystal.set_pressed_no_signal(_selected_map == "crystal")
	if id != _selected_map:
		command_requested.emit("map", id)


func _on_action_pressed(action: String) -> void:
	command_requested.emit(action, "")


func _on_depart_focus_changed(focused: bool) -> void:
	_depart_focus.visible = focused
