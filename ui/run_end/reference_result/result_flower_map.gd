extends "res://ui/night/flower_map.gd"
## Full square progress map with uncultivated terrain beyond its side boundaries.
## Side context never invents flower progress and is included in the photo export.

@onready var _context: BloomField = $SubViewport/TerrainContext


func present(cells: PackedFloat32Array, cave: bool) -> void:
	_context.cave = cave
	_context.reset()
	_context.light_position = Vector2.ZERO
	_context.light_radius = 240.0
	_context.tick(1.0)
	super.present(cells, cave)
	field.light_radius = 240.0
