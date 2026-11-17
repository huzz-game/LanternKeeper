extends SceneTree
## Standalone startup diagnostic only; full result capture remains separate.

const PHOTO: PackedScene = preload(
	"res://ui/run_end/reference_result/photo_button/photo_button.tscn"
)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var photo: Button = PHOTO.instantiate() as Button
	root.add_child(photo)
	for frame: int in range(120):
		await process_frame
	await RenderingServer.frame_post_draw
	var output_path: String = OS.get_environment("LANTERN_STARTUP_OUTPUT")
	assert(output_path.is_absolute_path())
	assert(DirAccess.make_dir_recursive_absolute(output_path) == OK)
	var screenshot_error: Error = root.get_texture().get_image().save_png(
		output_path.path_join("standalone_font24.png")
	)
	assert(screenshot_error == OK)
	var rect: Rect2 = photo.get_global_rect()
	var minimum: Vector2 = photo.get_combined_minimum_size()
	var font_size: int = photo.get_theme_font_size("font_size")
	var font: Font = photo.get_theme_font("font")
	var string_size: Vector2 = font.get_string_size(
		photo.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
	)
	var evidence: Dictionary = {
		"evidence_kind": "Standalone prefab startup; not full result-page validation",
		"user_data_dir": OS.get_user_data_dir(),
		"viewport": [root.size.x, root.size.y],
		"photo_rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
		"combined_minimum": [minimum.x, minimum.y],
		"font_size": font_size,
		"font_string_size": [string_size.x, string_size.y]
	}
	photo.queue_free()
	await process_frame
	var audio_manager: Node = root.get_node("AudioManager")
	var drained: bool = await audio_manager.call("shutdown")
	evidence["audio_shutdown_drained"] = drained
	var output: FileAccess = FileAccess.open(
		output_path.path_join("startup_manifest.json"), FileAccess.WRITE
	)
	assert(output != null)
	output.store_string(JSON.stringify(evidence, "\t"))
	output.close()
	quit()
