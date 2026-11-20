class_name CombatBuildDock
extends Control
## 通用底部构筑预览底座组件：统一展示角色天生被动、4 把主动武器槽与流派印记，杜绝跨界面裁切错位。

@onready var passive_slot: NightPassiveSlot = $PassiveSlot
@onready var _slots: Array[NightAbilitySlot] = [
	$DockPlank/Row/Slots/Slot1,
	$DockPlank/Row/Slots/Slot2,
	$DockPlank/Row/Slots/Slot3,
	$DockPlank/Row/Slots/Slot4,
]
@onready var _pins: Array[TextureRect] = [
	$SynergyPins/Pin1,
	$SynergyPins/Pin2,
	$SynergyPins/Pin3,
	$SynergyPins/Pin4,
	$SynergyPins/Pin5,
	$SynergyPins/Pin6,
]


func present_build(build_state: Dictionary) -> void:
	visible = not build_state.is_empty()
	if build_state.is_empty():
		return
	var pstate: Dictionary = build_state.get("passive_state", {}) \
		if build_state.get("passive_state") is Dictionary else {}
	passive_slot.present(pstate)
	if pstate.has("level") or pstate.has("xp_ratio"):
		passive_slot.set_xp_progress(
			float(pstate.get("xp_ratio", 0.0)), int(pstate.get("level", 1)))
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
