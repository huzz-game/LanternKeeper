extends Node2D

@export var use_instance: bool = false

func _ready() -> void:
	get_viewport().transparent_bg = true
	call_deferred("_capture")

func _capture() -> void:
	var cases: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.5, 0.18),
		Vector2(1.0, 0.85), Vector2(1.0, 0.0)]
	var mode: String = "shared" if use_instance else "local"
	var report: Dictionary = {"mode": mode, "engine": Engine.get_version_info(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "cases": [],
		"material_ids": []}
	for child: Node in get_children():
		report.material_ids.append((child as Sprite2D).material.get_instance_id())
	for phase: int in range(3):
		for index: int in range(4):
			var sprite: Sprite2D = get_node("Sample%d" % index) as Sprite2D
			var value: Vector2 = Vector2.ZERO if phase == 0 else cases[(index + phase - 1) % 4]
			if use_instance:
				sprite.set_instance_shader_parameter("edge_light", value.x)
				sprite.set_instance_shader_parameter("flash_amount", value.y)
			else:
				var material_value: ShaderMaterial = sprite.material as ShaderMaterial
				material_value.set_shader_parameter("edge_light", value.x)
				material_value.set_shader_parameter("flash_amount", value.y)
		for frame: int in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		var filename: String = "res://%s_%d.png" % [mode, phase]
		var error: Error = image.save_png(filename)
		report.cases.append({"phase": phase, "image": filename, "save_error": error})
	var file: FileAccess = FileAccess.open("res://%s_report.json" % mode, FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	get_tree().quit()
