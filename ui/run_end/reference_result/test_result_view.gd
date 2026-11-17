extends "res://tests/test_case.gd"

const SCENE: String = "res://ui/run_end/reference_result/reference_result.tscn"


func test_states_intents_and_independent_export_feedback() -> void:
	var view: Control = add_scene(SCENE) as Control
	watch_signals(view)
	view.call("fill", {"saved": true, "victory": true, "elapsed": 65.0})
	assert_eq((view.get_node("%Title") as Label).text, "黎明降临")
	assert_eq((view.get_node("%TimeValue") as Label).text, "01:05")
	assert_false((view.get_node("%Revive") as Button).visible)
	assert_false((view.get_node("%Discard") as Button).visible)
	(view.get_node("%Retry") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["retry"])
	view.call("fill", {"can_revive": true, "can_discard_unsaved": true})
	assert_true((view.get_node("%Revive") as Button).visible)
	assert_false((view.get_node("%Discard") as Button).visible)
	assert_string_contains((view.get_node("%Status") as RichTextLabel).text, "结束本局后领取")
	(view.get_node("%Revive") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["revive"])
	var error_text: String = "存储空间不足，请清理磁盘后重试。".repeat(30)
	view.call("fill", {"save_error": error_text, "can_discard_unsaved": true})
	assert_true((view.get_node("%Discard") as Button).visible)
	assert_false((view.get_node("%Revive") as Button).visible)
	var status: RichTextLabel = view.get_node("%Status") as RichTextLabel
	assert_string_contains(status.text, error_text)
	assert_true(status.scroll_active)
	var before: String = status.text
	view.call("set_photo_status", "花海图片导出失败：目录不可写")
	assert_eq(status.text, before)
	var photo_status: RichTextLabel = view.get_node("%PhotoStatus") as RichTextLabel
	assert_eq(photo_status.tooltip_text, photo_status.text)
	view.call("set_photo_status", "花海图已保存（悬停查看位置）", "C:/captures/flower_map.png")
	assert_eq(photo_status.text, "花海图已保存（悬停查看位置）")
	assert_eq(photo_status.tooltip_text, "C:/captures/flower_map.png")
	assert_eq(status.text, before)
	(view.get_node("%Discard") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["discard_unsaved"])
	(view.get_node("%Return") as Button).pressed.emit()
	assert_signal_emitted_with(view, "action_requested", ["return"])
	assert_eq(view.call("get_action_control", "return"), view.get_node("%Return"))
	assert_null(view.call("get_action_control", "unknown"))


func test_complete_snapshot_slots_and_source_immutability() -> void:
	var view: Control = add_scene(SCENE) as Control
	var cells: PackedFloat32Array = PackedFloat32Array()
	cells.resize(4096)
	cells.fill(1.0)
	var data: Dictionary = {"progress": cells, "arts": [
		{"id": "firefly", "rank": 5, "awakened": true}], "wicks": [
		{"id": "bottle", "rank": 3}]}
	view.call("fill", data)
	assert_false((view.get_node("%Photo") as Button).disabled)
	assert_eq((view.get_node("%FlowerMap") as NightFlowerMap).field.progress, cells)
	var map_view: NightFlowerMap = view.get_node("%FlowerMap") as NightFlowerMap
	var map_ground: Polygon2D = map_view.get_node("SubViewport/BloomField/Ground") as Polygon2D
	var context_ground: Polygon2D = map_view.get_node("SubViewport/TerrainContext/Ground") as Polygon2D
	var map_material: ShaderMaterial = map_ground.material as ShaderMaterial
	var context_material: ShaderMaterial = context_ground.material as ShaderMaterial
	assert_false(map_material == context_material)
	assert_eq(map_material.get_shader_parameter("boundary_fade"), 0.0)
	assert_eq(context_material.get_shader_parameter("boundary_fade"), 0.0)
	var gameplay: BloomField = add_scene("res://game/bloom/bloom_field.tscn") as BloomField
	var gameplay_ground: Polygon2D = gameplay.get_node("Ground") as Polygon2D
	var gameplay_material: ShaderMaterial = gameplay_ground.material as ShaderMaterial
	# Headless may report null for an unset uniform; rendered mode uses the 1.0 default.
	var default_fade: Variant = gameplay_material.get_shader_parameter("boundary_fade")
	assert_true(default_fade == null or default_fade == 1.0)
	assert_false(gameplay_material == map_material)
	assert_eq(view.get_node("%ArtOne").call("get_item_data")["rank"], 5)
	assert_eq(view.get_node("%WickOne").call("get_item_data")["id"], "bottle")
	assert_eq(view.get_node("%ArtTwo").call("get_item_data")["id"], "")
	var copy: Dictionary = view.call("get_result_data")
	copy.progress[0] = 0.0
	assert_eq(data.progress[0], 1.0)
	view.call("fill", {"progress": PackedFloat32Array([0.0])})
	assert_true((view.get_node("%Photo") as Button).disabled)
	assert_true((view.get_node("%MapEmpty") as Label).visible)
	assert_null(view.call("snapshot"))
	var all_items: Dictionary = {"arts": [], "wicks": []}
	for id: String in ["firefly", "dandelion", "star", "prism"]:
		all_items.arts.append({"id": id, "rank": 5, "awakened": true})
	for id: String in ["bottle", "wind", "chart", "glass"]:
		all_items.wicks.append({"id": id, "rank": 3})
	view.call("fill", all_items)
	var names: Array[String] = ["ArtOne", "ArtTwo", "ArtThree", "ArtFour",
		"WickOne", "WickTwo", "WickThree", "WickFour"]
	for index: int in range(names.size()):
		var slot: Button = view.get_node("%" + names[index]) as Button
		var item: Dictionary = slot.call("get_item_data")
		assert_eq((slot.get_node("Visual/Icon") as TextureRect).texture,
			NightIcons.texture_for(str(item.id)))
		if index < 4:
			assert_eq((slot.get_node("Points") as Label).text, "●●●●●")
			assert_true((slot.get_node("Visual/Awakened") as Label).visible)
		else:
			assert_false((slot.get_node("Points") as Label).visible)
			assert_eq((slot.get_node("Visual/WickRank") as Label).text, "3")


func test_keyboard_gamepad_mouse_and_fixed_footer() -> void:
	var view: Control = add_scene(SCENE) as Control
	view.call("fill", {"saved": true, "arts": [
		{"id": "firefly", "name": "萤弹", "rank": 5},
		{"id": "dandelion", "name": "蒲公英", "rank": 2}]})
	await wait_frames(3)
	var map_rect: Rect2 = (view.get_node("%MapEmpty") as Label).get_global_rect()
	var first: Button = view.get_node("%ArtOne") as Button
	var second: Button = view.get_node("%ArtTwo") as Button
	first.grab_focus()
	send_key(KEY_RIGHT)
	await wait_frames(2)
	send_key(KEY_RIGHT, false)
	assert_eq(view.get_viewport().gui_get_focus_owner(), second)
	assert_string_contains((view.get_node("%Detail") as RichTextLabel).text, "蒲公英")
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
	assert_eq(view.get_viewport().gui_get_focus_owner(), view.get_node("%WickTwo"))
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = first.get_global_rect().get_center()
	motion.global_position = motion.position
	view.get_viewport().notify_mouse_entered()
	view.get_viewport().push_input(motion, true)
	await wait_frames(2)
	assert_string_contains((view.get_node("%Detail") as RichTextLabel).text, "萤弹")
	view.call("fill", {"can_discard_unsaved": true, "save_error": "保存失败".repeat(50)})
	view.call("set_photo_status", "图片导出失败：目录不可写。".repeat(50))
	await wait_frames(3)
	assert_eq((view.get_node("%MapEmpty") as Label).get_global_rect(), map_rect)


func test_cancel_never_chooses_a_result_flow() -> void:
	var view: Control = add_scene(SCENE) as Control
	view.call("fill", {"can_revive": true, "saved": false})
	watch_signals(view)
	await wait_frames(2)
	send_key(KEY_ESCAPE)
	await wait_frames(2)
	send_key(KEY_ESCAPE, false)
	var joy: InputEventJoypadButton = InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_B
	joy.pressed = true
	Input.parse_input_event(joy)
	Input.flush_buffered_events()
	await wait_frames(2)
	joy = InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_B
	joy.pressed = false
	Input.parse_input_event(joy)
	Input.flush_buffered_events()
	assert_signal_emit_count(view, "action_requested", 0)
	assert_true(view.visible)
	assert_false(view.call("get_result_data")["saved"])


func test_footer_rows_preserve_active_actions_focus_and_error_details() -> void:
	var view: Control = add_scene(SCENE) as Control
	watch_signals(view)
	view.call("fill", {"saved": true, "victory": true})
	await wait_frames(3)
	var retry: Button = view.call("get_action_control", "retry") as Button
	var home: Button = view.call("get_action_control", "return") as Button
	var saved_status: RichTextLabel = view.get_node("%SavedStatus") as RichTextLabel
	assert_true(retry.is_visible_in_tree())
	assert_true(home.is_visible_in_tree())
	assert_false((view.get_node("%Status") as Control).is_visible_in_tree())
	assert_true(absf(saved_status.get_global_rect().get_center().y
		- retry.get_global_rect().get_center().y) < 6.0)
	assert_true(saved_status.get_global_rect().end.x < retry.get_global_rect().position.x)
	view.call("focus_default")
	assert_eq(view.get_viewport().gui_get_focus_owner(), retry)
	send_key(KEY_ENTER)
	await wait_frames(2)
	send_key(KEY_ENTER, false)
	assert_signal_emitted_with(view, "action_requested", ["retry"])
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = home.get_global_rect().get_center()
	motion.global_position = motion.position
	view.get_viewport().notify_mouse_entered()
	view.get_viewport().push_input(motion, true)
	await wait_frames(2)
	for pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = motion.position
		click.global_position = motion.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		view.get_viewport().push_input(click, true)
		await wait_frames(2)
	assert_signal_emitted_with(view, "action_requested", ["return"])
	var error_text: String = "磁盘写入失败 [error]，请检查可用空间。".repeat(12)
	view.call("fill", {"can_discard_unsaved": true, "save_error": error_text})
	await wait_frames(3)
	var status: RichTextLabel = view.get_node("%Status") as RichTextLabel
	assert_false(saved_status.is_visible_in_tree())
	assert_true(status.is_visible_in_tree())
	assert_string_contains(status.get_parsed_text(), "本局奖励尚未保存")
	assert_string_contains(status.get_parsed_text(), "返回或重试时再次保存")
	assert_string_contains(status.get_parsed_text(), error_text)
	assert_eq(status.tooltip_text, error_text)
	assert_eq(view.get_viewport().gui_get_focus_owner(), view.get_node("%Retry"))
	var discard: Button = view.call("get_action_control", "discard_unsaved") as Button
	assert_true(discard.is_visible_in_tree())
	discard.grab_focus()
	view.call("fill", {"can_revive": true, "saved": false})
	await wait_frames(3)
	var revive: Button = view.call("get_action_control", "revive") as Button
	assert_eq(view.get_viewport().gui_get_focus_owner(), revive)
	assert_true(revive.is_visible_in_tree())
	assert_false(discard.is_visible_in_tree())
	assert_eq((view.get_node("%Count") as Label).text, "1/1")
	assert_true((view.get_node("%Count") as Label).is_visible_in_tree())
	assert_string_contains(status.get_parsed_text(), "本局可复活一次")
	assert_eq(status.tooltip_text, "")


func test_meadow_scenery_preserves_authored_landmarks_and_isolates_world() -> void:
	var path: String = "res://ui/run_end/reference_result/result_flower_map.tscn"
	var first: NightFlowerMap = add_scene(path) as NightFlowerMap
	var second: NightFlowerMap = add_scene(path) as NightFlowerMap
	var first_viewport: SubViewport = first.get_node("SubViewport") as SubViewport
	var second_viewport: SubViewport = second.get_node("SubViewport") as SubViewport
	assert_false(first_viewport.world_2d == second_viewport.world_2d)
	assert_false(first_viewport.world_2d == first.get_viewport().world_2d)
	assert_false(first_viewport.find_world_2d().space == second_viewport.find_world_2d().space)
	assert_false(first_viewport.find_world_2d().space == first.get_viewport().find_world_2d().space)
	var cells: PackedFloat32Array = PackedFloat32Array()
	cells.resize(4096)
	cells.fill(0.5)
	first.present(cells, false)
	var scenery: ResultMeadowScenery = first.get_node("SubViewport/MeadowScenery") \
		as ResultMeadowScenery
	assert_true(scenery.visible)
	assert_false(scenery.is_processing())
	assert_eq(scenery.light_position, Vector2(first_viewport.size) * 0.5)
	assert_eq(scenery.light_radius, 56.25)
	var original: Node2D = add_scene("res://stages/meadow/meadow_scenery.tscn") as Node2D
	original.set_process(false)
	var expected_transforms: Dictionary[String, Transform2D] = {}
	var actual_transforms: Dictionary[String, Transform2D] = {}
	var expected_sources: Dictionary[String, String] = {}
	var actual_sources: Dictionary[String, String] = {}
	var visible_landmarks: int = 0
	for child: Node in original.get_children():
		var authored: Node2D = child as Node2D
		var reflected: Node2D = scenery.get_node(NodePath(authored.name)) as Node2D
		expected_transforms[str(authored.name)] = authored.transform
		actual_transforms[str(authored.name)] = reflected.transform
		expected_sources[str(authored.name)] = authored.scene_file_path
		actual_sources[str(authored.name)] = reflected.scene_file_path
		if reflected.visible:
			visible_landmarks += 1
	assert_eq(actual_transforms, expected_transforms)
	assert_eq(actual_sources, expected_sources)
	assert_eq(visible_landmarks, original.get_child_count())
	assert_eq(first.field.progress, cells)
	first.present(cells, true)
	assert_false(scenery.visible)
	assert_false(scenery.is_processing())
	assert_eq(first.field.progress, cells)
	first.present(cells, false)
	assert_true(scenery.visible)
	assert_eq(first.field.progress, cells)


func test_title_subset_covers_actual_states_and_body_keeps_sans() -> void:
	var view: Control = add_scene(SCENE) as Control
	var title: Label = view.get_node("%Title") as Label
	var title_font: FontVariation = title.get_theme_font("font") as FontVariation
	if not assert_not_null(title_font):
		return
	assert_eq(title_font.base_font.resource_path,
		"res://ui/run_end/reference_result/fonts/result_title_serif.ttf")
	assert_eq(title_font.base_font.get_font_name(), "Lantern Result Serif")
	assert_eq(title_font.variation_opentype.get("weight"), 650.0)
	var body_font: Font = (view.get_node("%TimeValue") as Label).get_theme_font("font")
	assert_eq(body_font, load("res://ui/theme/night_font.tres"))
	var states: Array[Dictionary] = [
		{"victory": true, "saved": true},
		{"victory": false, "saved": false, "save_error": "保存失败"},
		{"victory": false, "can_revive": true}]
	for data: Dictionary in states:
		view.call("fill", data)
		for index: int in range(title.text.length()):
			assert_true(title_font.base_font.has_char(title.text.unicode_at(index)),
				"Title subset lacks actual character: " + title.text[index])
		assert_eq(title.get_theme_font("font"), title_font)
		assert_eq((view.get_node("%TimeValue") as Label).get_theme_font("font"), body_font)


func test_empty_photo_feedback_preserves_layout_and_skips_keyboard_focus() -> void:
	var view: Control = add_scene(SCENE) as Control
	var cells: PackedFloat32Array = PackedFloat32Array()
	cells.resize(4096)
	view.call("fill", {"progress": cells, "saved": true, "victory": true})
	await wait_frames(3)
	var photo: Button = view.get_node("%Photo") as Button
	var feedback: RichTextLabel = view.get_node("%PhotoStatus") as RichTextLabel
	var photo_rect: Rect2 = photo.get_global_rect()
	var feedback_rect: Rect2 = feedback.get_global_rect()
	assert_true(feedback.visible)
	assert_eq(feedback.focus_mode, Control.FOCUS_NONE)
	photo.grab_focus()
	send_key(KEY_TAB)
	await wait_frames(2)
	send_key(KEY_TAB, false)
	assert_false(view.get_viewport().gui_get_focus_owner() == feedback)
	var message: String = "花海图导出失败，请检查磁盘权限。".repeat(40)
	view.call("set_photo_status", message, "C:/captures/flower_map.png")
	await wait_frames(3)
	assert_eq(feedback.text, message)
	assert_eq(feedback.tooltip_text, "C:/captures/flower_map.png")
	assert_true(feedback.scroll_active)
	assert_eq(feedback.focus_mode, Control.FOCUS_ALL)
	feedback.grab_focus()
	assert_eq(view.get_viewport().gui_get_focus_owner(), feedback)
	assert_eq(photo.get_global_rect(), photo_rect)
	assert_eq(feedback.get_global_rect(), feedback_rect)
	view.call("set_photo_status", "", "stale path must clear")
	await wait_frames(3)
	assert_eq(feedback.text, "")
	assert_eq(feedback.tooltip_text, "")
	assert_eq(feedback.focus_mode, Control.FOCUS_NONE)
	assert_true(feedback.visible)
	assert_eq(view.get_viewport().gui_get_focus_owner(), view.call("get_action_control", "retry"))
	assert_eq(photo.get_global_rect(), photo_rect)
	assert_eq(feedback.get_global_rect(), feedback_rect)


func test_photo_feedback_focus_uses_new_result_state_after_fill() -> void:
	var view: Control = add_scene(SCENE) as Control
	watch_signals(view)
	view.call("fill", {"can_discard_unsaved": true, "save_error": "写入失败"})
	view.call("set_photo_status", "花海图保存失败")
	var feedback: RichTextLabel = view.get_node("%PhotoStatus") as RichTextLabel
	await wait_frames(3)
	feedback.grab_focus()
	view.call("fill", {"saved": true, "victory": true})
	await wait_frames(3)
	assert_eq(view.get_viewport().gui_get_focus_owner(), view.get_node("%SavedRetry"))
	assert_eq(feedback.text, "")
	assert_eq(feedback.focus_mode, Control.FOCUS_NONE)
	view.call("set_photo_status", "已导出")
	feedback.grab_focus()
	view.call("fill", {"can_revive": true, "saved": false})
	await wait_frames(3)
	assert_eq(view.get_viewport().gui_get_focus_owner(), view.get_node("%Revive"))
	assert_eq(feedback.focus_mode, Control.FOCUS_NONE)
	assert_signal_emit_count(view, "action_requested", 0)


func test_photo_feedback_updates_do_not_steal_other_controls_focus() -> void:
	var view: Control = add_scene(SCENE) as Control
	view.call("fill", {"saved": true, "victory": true})
	await wait_frames(3)
	var home: Button = view.call("get_action_control", "return") as Button
	home.grab_focus()
	view.call("set_photo_status", "花海图已保存", "C:/captures/flower_map.png")
	assert_eq(view.get_viewport().gui_get_focus_owner(), home)
	view.call("set_photo_status", "")
	assert_eq(view.get_viewport().gui_get_focus_owner(), home)
	view.call("fill", {"saved": true, "victory": true})
	await wait_frames(3)
	assert_eq(view.get_viewport().gui_get_focus_owner(), home)
