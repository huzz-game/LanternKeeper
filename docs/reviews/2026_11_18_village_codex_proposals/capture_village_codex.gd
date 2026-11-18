extends SceneTree
## 实际 Godot 4.7 Compatibility 渲染器截图脚本：捕获主控制器集成态下的萤乡与书屋四页签。

const APP_SCENE: String = "res://game/night/lantern_keeper.tscn"
const OUT_DIR: String = "res://docs/reviews/2026_11_18_village_codex_proposals/captures"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		var cpath: String = str(entry.get("path", ""))
		if not cpath.is_empty() and ResourceLoader.exists(cpath):
			load(cpath)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.mouse_set_mode(DisplayServer.MOUSE_MODE_HIDDEN)
	var packed: PackedScene = load(APP_SCENE) as PackedScene
	var app: Node = packed.instantiate()
	root.add_child(app)
	current_scene = app
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame
	await process_frame

	var profile: Node = root.get_node("NightProfile")
	profile.set("stardust", 1910)
	profile.set("shards", 5)
	profile.set("buildings", {
		"lamp": 2,
		"glass": 1,
		"oil": 1,
		"flower": 1,
	})
	profile.set("wins", 3)
	profile.set("total_loops", 48)
	var disc: Array[String] = [
		"beacon_awaken",
		"firefly_awaken",
		"orbit_awaken",
		"pulse_awaken",
		"star_awaken",
	]
	profile.set("discoveries", disc)

	app.call("_on_command_requested", "shop", "")
	await _capture("village_focused")
	root.gui_release_focus()
	await _capture("village_fixture")

	app.call("_on_command_requested", "codex", "")
	root.gui_release_focus()
	await _capture("codex_tab0_arts")

	var codex_view: Control = app.get_node("UI/NightShell/Book") as Control
	codex_view.call("select_tab", 1)
	root.gui_release_focus()
	await _capture("codex_tab1_wicks")

	codex_view.call("select_tab", 2)
	codex_view.call("select_entry", "shield")
	root.gui_release_focus()
	await _capture("codex_tab2_bestiary")

	codex_view.call("select_tab", 3)
	root.gui_release_focus()
	await _capture("codex_tab3_guide")

	var manifest: Dictionary = {
		"scene": APP_SCENE,
		"viewport": [root.size.x, root.size.y],
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"seed": null,
		"state": "Menu -> Shop / Codex controlled profile fixture in real integrated LanternKeeper",
		"captures": [
			"village_focused.png",
			"village_fixture.png",
			"codex_tab0_arts.png",
			"codex_tab1_wicks.png",
			"codex_tab2_bestiary.png",
			"codex_tab3_guide.png",
		],
	}
	var out_manifest: String = ProjectSettings.globalize_path(OUT_DIR.path_join("manifest.json"))
	var file: FileAccess = FileAccess.open(out_manifest, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(manifest, "\t"))
		file.close()

	app.queue_free()
	await process_frame
	await root.get_node("AudioManager").call("shutdown")
	quit()


func _capture(name: String) -> void:
	for _i: int in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var abs_path: String = ProjectSettings.globalize_path(OUT_DIR.path_join(name + ".png"))
	assert(image.save_png(abs_path) == OK)
