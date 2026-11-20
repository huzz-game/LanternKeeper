extends "res://tests/test_case.gd"

const SLOT: String = "res://ui/common/equipment_slot/equipment_slot.tscn"
const PREVIEW: String = "res://ui/common/equipment_slot/preview.tscn"


func test_shared_texture_identity_matches_hud_and_upgrade_for_every_id() -> void:
	var slot: Button = add_scene(SLOT) as Button
	var hud: Control = add_scene("res://ui/night/ability_slot.tscn") as Control
	var card: Button = add_scene(
		"res://ui/level_up/reference_upgrade/reference_upgrade_card.tscn") as Button
	for id: String in NightIcons.ARTS:
		slot.call("present", {"id": id, "rank": 5, "awakened": true})
		hud.call("present", id, 5, true)
		card.call("present", {"art_id": id, "level": 5, "kind": "awaken"})
		var texture: Texture2D = (slot.get_node("Visual/Icon") as TextureRect).texture
		assert_eq(texture, NightIcons.texture_for(id), id)
		assert_eq(texture, (hud.get_node("VBox/Icon") as TextureRect).texture, id)
		assert_eq(texture, (card.get_node("Icon") as TextureRect).texture, id)
	assert_ne(NightIcons.texture_for("firefly"), NightIcons.texture_for("bottle"))


func test_rank_empty_and_awakened_states_preserve_caller_data() -> void:
	var slot: Button = add_scene(SLOT) as Button
	var data: Dictionary = {"id": "firefly", "rank": 5, "kind": "art", "awakened": true,
		"name": "萤弹", "description": "效果", "recipe_id": "bottle", "recipe_name": "聚萤瓶"}
	var original: Dictionary = data.duplicate(true)
	watch_signals(slot)
	slot.call("present", data)
	assert_eq(data, original)
	assert_signal_emit_count(slot, "detail_requested", 0)
	assert_true((slot.get_node("AwakenedCrest") as TextureRect).visible)
	assert_true((slot.get_node("AwakenedGlow") as Panel).visible)
	assert_false((slot.get_node("RankCrest") as TextureRect).visible)
	slot.mouse_entered.emit()
	assert_signal_emitted_with(slot, "detail_requested", [data])
	var emitted: Array = get_signal_args(slot, "detail_requested")
	emitted[0]["name"] = "changed by receiver"
	assert_eq(slot.call("get_item_data")["name"], "萤弹")
	slot.call("present", {"id": "bottle", "rank": 3, "kind": "wick"})
	assert_true((slot.get_node("RankCrest") as TextureRect).visible)
	assert_eq((slot.get_node("RankCrest") as TextureRect).texture, NightIcons.rank_badge_texture(3))
	assert_false((slot.get_node("AwakenedCrest") as TextureRect).visible)
	slot.call("present", {"id": "", "kind": "art"})
	assert_null((slot.get_node("Visual/Icon") as TextureRect).texture)
	assert_true((slot.get_node("Visual/Empty") as Label).visible)
	assert_false((slot.get_node("RankCrest") as TextureRect).visible)
	assert_false(slot.disabled)
	assert_eq(slot.accessibility_name, "空灯术槽")


func test_keyboard_gamepad_and_hover_show_details_without_mutating_equipment() -> void:
	var view: Control = add_scene(PREVIEW) as Control
	await wait_frames(2)
	var first: Button = view.get_node("Center/Column/Slots/ArtOne") as Button
	var second: Button = view.get_node("Center/Column/Slots/ArtTwo") as Button
	var wick: Button = view.get_node("Center/Column/Slots/WickTwo") as Button
	var detail: Label = view.get_node("Center/Column/Detail") as Label
	first.grab_focus()
	send_key(KEY_RIGHT)
	await wait_frames(2)
	send_key(KEY_RIGHT, false)
	assert_eq(view.get_viewport().gui_get_focus_owner(), second)
	assert_string_contains(detail.text, "蒲公英")
	var joy: InputEventJoypadButton = InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_DPAD_DOWN
	joy.pressed = true
	Input.parse_input_event(joy)
	Input.flush_buffered_events()
	await wait_frames(2)
	joy = InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_DPAD_DOWN
	joy.pressed = false
	Input.parse_input_event(joy)
	Input.flush_buffered_events()
	assert_eq(view.get_viewport().gui_get_focus_owner(), wick)
	assert_string_contains(detail.text, "长明芯")
	var bottle: Button = view.get_node("Center/Column/Slots/WickOne") as Button
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = bottle.get_global_rect().get_center()
	motion.global_position = motion.position
	view.get_viewport().notify_mouse_entered()
	view.get_viewport().push_input(motion, true)
	await wait_frames(2)
	assert_string_contains(detail.text, "聚萤瓶")
	assert_string_contains(detail.text, "觉醒搭配 · 萤弹")
	assert_eq(first.call("get_item_data")["rank"], 5)
	assert_true((first.get_node("AwakenedCrest") as TextureRect).visible)
