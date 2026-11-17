extends "res://game/night/night_world.gd"
## Records the actual warning call arguments; this is not a rendered visual test.

var warning_centers: PackedVector2Array = PackedVector2Array()


func _draw_warning_circle(center: Vector2, _radius: float, _progress: float,
		_tint: Color) -> void:
	warning_centers.append(center)
