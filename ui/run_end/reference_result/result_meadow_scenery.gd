class_name ResultMeadowScenery
extends "res://stages/meadow/meadow_scenery.gd"
## Original meadow landmarks, illuminated once in the overview's coordinate space.


func _ready() -> void:
	super._ready()
	set_process(false)


func present(cave: bool, world_light_position: Vector2, world_light_radius: float) -> void:
	visible = not cave
	if cave:
		return
	light_position = to_global(world_light_position)
	light_radius = world_light_radius * absf(global_scale.x)
	_refresh = 0.0
	# Parent lighting uses global coordinates; the overview's uniform scale is included.
	super._process(0.0)
