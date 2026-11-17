extends SceneTree
## Integrated menu/input capture using explicit isolated currency fixtures, not earned progress.

const APP: String = "res://game/night/lantern_keeper.tscn"

var _app: Node
var _page: Control
var _profile: Node
var _output: String
var _records: Array[Dictionary] = []


func _initialize() -> void:
	_output = OS.get_environment("LANTERN_PORTRAIT_OUT")
	call_deferred("_run")


func _run() -> void:
	assert(not _output.is_empty())
	var user_root: String = OS.get_environment("APPDATA").replace("\\", "/").to_lower()
	assert(OS.get_user_data_dir().replace("\\", "/").to_lower().begins_with(user_root + "/"))
	_profile = root.get_node("NightProfile")
	assert(int(_profile.get("shards")) == 0)
	assert((_profile.get("unlocked") as Array).size() == 1)
	var packed: PackedScene = load(APP) as PackedScene
	_app = packed.instantiate()
	root.add_child(_app)
	_app.call("_on_command_requested", "prepare", "")
	_page = _app.get_node("UI/NightShell/Prepare") as Control
	root.gui_release_focus()
	await _capture("locked")
	var flower: Button = _page.get_node("Canvas/HeroOne") as Button
	flower.grab_focus()
	await _capture("locked_focus")
	await _click(flower)
	assert(int(_profile.get("shards")) == 0)
	assert(not (_profile.get("unlocked") as Array).has("hua_ling"))
	_records.append({"check": "insufficient_funds_keeps_locked", "passed": true})
	await create_timer(5.1).timeout
	# Explicit isolated QA fixture. Production click handlers perform all purchases.
	_profile.set("shards", 36)
	assert(bool(_profile.call("save_profile")))
	var ids: Array[String] = ["hua_ling", "xing_chuan", "tong_hu"]
	var names: Array[String] = ["HeroOne", "HeroTwo", "HeroThree"]
	var costs: Array[int] = [8, 12, 16]
	for index: int in range(3):
		var before: int = int(_profile.get("shards"))
		var button: Button = _page.get_node("Canvas/" + names[index]) as Button
		await _click(button)
		assert((_profile.get("unlocked") as Array).has(ids[index]))
		assert(int(_profile.get("shards")) == before - costs[index])
		assert(str(_app.get("selected_hero")) == ids[index])
		assert(not (button.get_node("Lock") as CanvasItem).visible)
		root.gui_release_focus()
		await _capture("unlocked_" + ids[index])
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(
			"user://lantern_profile.json"))
		assert(saved is Dictionary)
		assert(int(saved.shards) == before - costs[index])
		assert(saved.unlocked.has(ids[index]))
		_records.append({"check": "mouse_purchase", "id": ids[index],
			"cost": costs[index], "before": before, "after": saved.shards,
			"persisted": true, "passed": true})
	await _click(flower)
	assert(int(_profile.get("shards")) == 0)
	assert(str(_app.get("selected_hero")) == "hua_ling")
	flower.grab_focus()
	await _capture("owned_selected_focus")
	_records.append({"check": "owned_selection_does_not_charge_again", "passed": true})
	var portrait: TextureRect = flower.get_node("Portrait") as TextureRect
	if portrait.material is ShaderMaterial:
		await _check_round_clip(portrait)
	var report: Dictionary = {"source": "Godot Compatibility renderer, real application menu",
		"resolution": [root.size.x, root.size.y], "seed": null,
		"fixture": "Fresh isolated profile; explicitly set 36 shards after insufficient-funds check",
		"not_natural_progression": true, "checks": _records,
		"profile": _profile.call("payload"), "user_data_dir": OS.get_user_data_dir()}
	var file: FileAccess = FileAccess.open(_output.path_join("manifest.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("PORTRAIT_CAPTURE " + JSON.stringify({"ok": true, "checks": _records.size()}))
	await _app.call("_request_quit")


func _click(button: Button) -> void:
	var point: Vector2 = button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await process_frame


func _capture(label: String) -> void:
	for frame: int in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	assert(picture.save_png(_output.path_join(label + ".png")) == OK)


func _check_round_clip(portrait: TextureRect) -> void:
	var original: Texture2D = portrait.texture
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE])
	var solid: GradientTexture2D = GradientTexture2D.new()
	solid.gradient = gradient
	portrait.texture = solid
	await _capture("diagnostic_solid_portrait")
	var clipped: Image = root.get_texture().get_image()
	portrait.hide()
	await _capture("diagnostic_portrait_hidden")
	var backdrop: Image = root.get_texture().get_image()
	var transform: Transform2D = root.get_final_transform() \
		* portrait.get_global_transform_with_canvas()
	var corners: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(portrait.size.x - 1.0, 1.0),
		portrait.size - Vector2.ONE, Vector2(1.0, portrait.size.y - 1.0)]
	for corner: Vector2 in corners:
		var pixel: Vector2i = Vector2i(transform * corner)
		var passed: bool = clipped.get_pixelv(pixel) == backdrop.get_pixelv(pixel)
		_records.append({"check": "rounded_corner_matches_background", "passed": passed,
			"pixel": [pixel.x, pixel.y]})
		assert(passed)
	var center: Vector2i = Vector2i(transform * (portrait.size * 0.5))
	assert(clipped.get_pixelv(center) != backdrop.get_pixelv(center))
	_records.append({"check": "clip_preserves_portrait_center", "passed": true})
	portrait.texture = original
	portrait.show()
