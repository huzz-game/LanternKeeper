extends SceneTree
## Controlled real-engine fixture, never natural gameplay or performance evidence.

const Probe: Script = preload("res://tests/support/enemy_uniform_probe.gd")

var _probe: Probe
var _output: String = ""
var _width: int = 1280
var _height: int = 720
var _frames: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_output = OS.get_environment("UNIFORM_CAPTURE_DIR")
	if _output.is_empty() or not _output.is_absolute_path():
		push_error("UNIFORM_CAPTURE_DIR must be an absolute isolated output directory")
		quit(2)
		return
	if not OS.get_environment("UNIFORM_CAPTURE_WIDTH").is_empty():
		_width = int(OS.get_environment("UNIFORM_CAPTURE_WIDTH"))
		_height = int(OS.get_environment("UNIFORM_CAPTURE_HEIGHT"))
	if not Vector2i(_width, _height) in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		push_error("Only the two agreed capture resolutions are supported")
		quit(2)
		return
	if FileAccess.file_exists(_output.path_join("index.json")):
		push_error("Refusing to replace prior capture evidence")
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(_output) != OK:
		quit(2)
		return
	root.size = Vector2i(_width, _height)
	_probe = Probe.new()
	_probe.prepare(root)
	if not _probe.errors.is_empty():
		_finish()
		return
	for index: int in range(Probe.STEPS.size()):
		_probe.step(index)
		await process_frame
		await process_frame
		_probe.world.hero.camera.force_update_scroll()
		await RenderingServer.frame_post_draw
		var frame: Image = root.get_texture().get_image()
		var filename: String = "%02d_%s.png" % [index, Probe.STEPS[index]]
		if frame.get_width() != _width or frame.get_height() != _height:
			_probe.errors.append("Actual viewport size differs from requested size")
		if frame.save_png(_output.path_join(filename)) != OK:
			_probe.errors.append("Failed to save " + filename)
		_frames.append({"label": Probe.STEPS[index], "file": filename,
			"width": frame.get_width(), "height": frame.get_height(),
			"state": _probe.snapshot()})
		if not _probe.errors.is_empty():
			break
	_finish()


func _finish() -> void:
	var record: Dictionary = {
		"evidence_kind": "controlled_real_engine_fixture",
		"seed": Probe.SEED, "resolution": [_width, _height],
		"engine": Engine.get_version_info(),
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"source_sha256": FileAccess.get_sha256(
			"res://entities/enemies/shadows/shadow_enemy.gd"),
		"probe_sha256": FileAccess.get_sha256("res://tests/support/enemy_uniform_probe.gd"),
		"driver_sha256": FileAccess.get_sha256("res://tools/capture_enemy_uniform_contract.gd"),
		"step_count": Probe.STEPS.size(), "errors": _probe.errors,
		"trace": _probe.trace, "frames": _frames}
	var output: FileAccess = FileAccess.open(_output.path_join("index.json"), FileAccess.WRITE)
	if output == null:
		_probe.cleanup()
		quit(2)
		return
	output.store_string(JSON.stringify(record, "\t", true, true))
	output.close()
	var failed: bool = not _probe.errors.is_empty()
	_probe.cleanup()
	quit(1 if failed else 0)
