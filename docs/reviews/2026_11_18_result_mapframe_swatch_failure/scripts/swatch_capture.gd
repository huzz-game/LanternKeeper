extends SceneTree
## Diagnostic harness: preauthored swatch scene, no runtime UI assembly.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load(
		"res://ui/run_end/reference_result/frame_candidate/swatch.tscn") as PackedScene
	var scene: Control = packed.instantiate() as Control
	root.add_child(scene)
	for frame: int in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	var viewport: SubViewport = scene.get_node("Display/Viewport") as SubViewport
	var screenshot: Image = viewport.get_texture().get_image()
	var output: String = OS.get_environment("LANTERN_FRAME_OUTPUT")
	var error: Error = screenshot.save_png(output.path_join("swatch.png"))
	if error != OK:
		push_error("Swatch image write failed: " + error_string(error))
		quit(1)
		return
	scene.queue_free()
	await process_frame
	var audio_manager: Node = root.get_node_or_null("AudioManager")
	if audio_manager != null and audio_manager.has_method("shutdown"):
		await audio_manager.call("shutdown")
	quit()
