@tool
extends "res://game/bloom/bloom_field.gd"
## Diagnostic-only counter; invokes the original erosion unchanged.

var erode_calls: int = 0
var erode_arguments: Array[Dictionary] = []


func erode(pos: Vector2, radius: float) -> void:
	erode_calls += 1
	erode_arguments.append({"position": [pos.x, pos.y], "radius": radius})
	super.erode(pos, radius)
