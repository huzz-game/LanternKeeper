extends SceneTree
## Controlled UI transition capture; no natural run or profile rewards are simulated.

var _view: Control
var _out: String
var _records: Array[Dictionary] = []
var _cells: PackedFloat32Array = PackedFloat32Array()


func _initialize() -> void:
	_out = OS.get_environment("PHOTO_FOCUS_CAPTURE_OUT")
	call_deferred("_run")


func _run() -> void:
	assert(not _out.is_empty())
	var scene: PackedScene = load(
		"res://ui/run_end/reference_result/reference_result.tscn") as PackedScene
	_view = scene.instantiate() as Control
	root.add_child(_view)
	_cells.resize(4096)
	_cells.fill(0.5)
	_view.call("fill", _data(false))
	_view.call("set_photo_status", "花海图保存失败，请检查磁盘权限。", "C:/captures/error")
	var feedback: RichTextLabel = _view.get_node("%PhotoStatus") as RichTextLabel
	feedback.grab_focus()
	await _capture("failed_focused")
	_view.call("fill", _data(true))
	await _capture("saved_after_fill")
	_view.call("set_photo_status", "花海图已保存", "C:/captures/flower_map.png")
	feedback.grab_focus()
	await _capture("feedback_restored")
	var report: FileAccess = FileAccess.open(_out.path_join("captures.json"), FileAccess.WRITE)
	assert(report != null)
	report.store_string(JSON.stringify({"frames": _records, "size": root.size,
		"engine": Engine.get_version_info(), "fixture": "controlled_result_focus_transition",
		"source_sha256": FileAccess.get_sha256(
			"res://ui/run_end/reference_result/reference_result.gd")}, "\t"))
	report.close()
	_view.queue_free()
	await process_frame
	await process_frame
	var manager: Node = root.get_node_or_null("AudioManager")
	if manager != null:
		var drained: bool = await manager.call("shutdown")
		assert(drained)
	quit()


func _data(saved: bool) -> Dictionary:
	return {"progress": _cells, "saved": saved, "victory": saved,
		"elapsed": 512.0, "kills": 412, "reward": 86,
		"can_discard_unsaved": not saved,
		"save_error": "" if saved else "磁盘写入失败，请检查可用空间"}


func _capture(label: String) -> void:
	for frame: int in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	assert(picture.save_png(_out.path_join(label + ".png")) == OK)
	var feedback: RichTextLabel = _view.get_node("%PhotoStatus") as RichTextLabel
	var photo: Button = _view.get_node("%Photo") as Button
	var focused: Control = root.gui_get_focus_owner()
	_records.append({"file": label + ".png", "focus": str(_view.get_path_to(focused))
		if focused != null else "", "feedback_text": feedback.text,
		"feedback_tooltip": feedback.tooltip_text, "feedback_focus_mode": feedback.focus_mode,
		"feedback_visible": feedback.visible, "feedback_rect": _rect(feedback),
		"photo_rect": _rect(photo), "image_size": [picture.get_width(), picture.get_height()]})


func _rect(control: Control) -> Array[float]:
	var bounds: Rect2 = control.get_global_rect()
	return [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y]
