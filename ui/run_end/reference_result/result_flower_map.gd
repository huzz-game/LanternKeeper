extends "res://ui/night/flower_map.gd"
## Full square progress map with uncultivated terrain beyond its side boundaries.
## Side context never invents flower progress and is included in the photo export.

@onready var _context: BloomField = $SubViewport/TerrainContext
@onready var _context_ground: Polygon2D = $SubViewport/TerrainContext/Ground
@onready var _map_ground: Polygon2D = $SubViewport/BloomField/Ground
@onready var _context_material: ShaderMaterial = _context_ground.material as ShaderMaterial
@onready var _map_material: ShaderMaterial = _map_ground.material as ShaderMaterial
@onready var _scenery: ResultMeadowScenery = $SubViewport/MeadowScenery


func present(cells: PackedFloat32Array, cave: bool) -> void:
	_context.cave = cave
	_context.reset()
	_context.light_position = Vector2.ZERO
	_context.light_radius = 240.0
	_context.tick(1.0)
	super.present(cells, cave)
	field.light_radius = 240.0
	# This overview has terrain outside the playfield; gameplay keeps its boundary fade.
	_context_material.set_shader_parameter("boundary_fade", 0.0)
	_map_material.set_shader_parameter("boundary_fade", 0.0)
	_scenery.present(cave, field.light_position, field.light_radius)
