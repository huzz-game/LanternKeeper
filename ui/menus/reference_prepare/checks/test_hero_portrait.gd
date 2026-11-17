extends "res://tests/test_case.gd"

const SCENE: String = "res://ui/menus/reference_prepare/hero_portrait.tscn"
const FACE: Texture2D = preload("res://ui/menus/reference_prepare/face_hua_ling.tres")


func test_lock_price_and_owned_states_preserve_data_and_intent() -> void:
	var view: Button = add_scene(SCENE) as Button
	watch_signals(view)
	for cost: int in [8, 12, 16]:
		var data: Dictionary = {"id": "hua_ling", "name": "花铃", "owned": false,
			"selected": false, "cost": cost}
		var original: Dictionary = data.duplicate(true)
		view.call("fill", data, FACE)
		assert_eq(data, original)
		assert_true((view.get_node("LockIcon") as TextureRect).visible)
		assert_eq((view.get_node("Lock") as Label).text, "◇ %d" % cost)
		assert_string_contains(view.accessibility_description, "%d 灯芯碎片" % cost)
	assert_signal_emit_count(view, "hero_requested", 0)
	view.pressed.emit()
	assert_signal_emitted_with(view, "hero_requested", ["hua_ling"])
	view.call("fill", {"id": "hua_ling", "owned": true, "selected": true}, FACE)
	assert_false((view.get_node("Lock") as Label).visible)
	assert_false((view.get_node("LockIcon") as TextureRect).visible)
	assert_true(view.button_pressed)
	assert_eq((view.get_node("Portrait") as TextureRect).modulate, Color.WHITE)
	view.grab_focus()
	assert_true(view.has_focus())
	assert_eq((view.get_node("LockIcon") as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_round_clip_material_is_local_to_each_portrait() -> void:
	var first: Control = add_scene(SCENE) as Control
	var second: Control = add_scene(SCENE) as Control
	var first_face: TextureRect = first.get_node("Portrait") as TextureRect
	var second_face: TextureRect = second.get_node("Portrait") as TextureRect
	assert_ne(first_face.material, second_face.material)
	var material: ShaderMaterial = first_face.material as ShaderMaterial
	assert_eq(material.get_shader_parameter("rect_size"), first_face.size)
	assert_eq(material.get_shader_parameter("corner_radius"), 22.0)
