extends SceneTree

const HOST: PackedScene = preload("res://host.tscn")


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var host: Control = HOST.instantiate() as Control
	root.add_child(host)
	await process_frame
	await process_frame
	var result: Dictionary[String, Dictionary] = {}
	for path: String in ["Overlay", "Overlay/Shadow", "Overlay/Top"]:
		var control: Control = host.get_node(path) as Control
		result[path] = {
			"anchors": [control.anchor_left, control.anchor_top,
				control.anchor_right, control.anchor_bottom],
			"offsets": [control.offset_left, control.offset_top,
				control.offset_right, control.offset_bottom],
			"size": [control.size.x, control.size.y], "visible": control.visible}
	print(JSON.stringify(result))
	host.queue_free()
	quit()
