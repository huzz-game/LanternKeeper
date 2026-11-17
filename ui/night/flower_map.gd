class_name NightFlowerMap
extends TextureRect
## A rendered postcard of the actual run; no invented route or canned victory art.

@onready var field: BloomField = $SubViewport/BloomField
@onready var viewport: SubViewport = $SubViewport


func present(cells: PackedFloat32Array, cave: bool) -> void:
	field.cave = cave
	field.reset()
	field.progress = cells.duplicate()
	field.light_position = Vector2.ZERO
	field.light_radius = 1500.0
	field.tick(1.0)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func snapshot() -> Image:
	return viewport.get_texture().get_image()
