class_name WorldMover
extends CharacterBody2D

const CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")
## Sweeps a parent's foot collider against scenery using an explicit motion vector.
## The body returns to its local anchor before the caller applies the resolved displacement.

@export var slide_iterations: int = 4
@export var collision_margin: float = 0.05

var blocked: bool = false
var wall_normal: Vector2 = Vector2.ZERO

@onready var footprint: CollisionShape2D = $Footprint


func resolve_motion(motion: Vector2) -> Vector2:
	var _cpu_started: int = CPU_PROBE.begin()
	var _cpu_result: Vector2 = _cpu_body_resolve_motion(motion)
	CPU_PROBE.finish(21, _cpu_started)
	return _cpu_result


func _cpu_body_resolve_motion(motion: Vector2) -> Vector2:
	blocked = false
	wall_normal = Vector2.ZERO
	var origin: Vector2 = global_position
	var remainder: Vector2 = motion
	force_update_transform()
	for index: int in range(slide_iterations):
		var _cpu_span_25: int = CPU_PROBE.begin()
		var collision: KinematicCollision2D = move_and_collide(
			remainder, false, collision_margin, true)
		CPU_PROBE.finish(25, _cpu_span_25)
		if collision == null:
			break
		if not blocked:
			wall_normal = collision.get_normal()
		blocked = true
		remainder = collision.get_remainder().slide(collision.get_normal())
		if remainder.length_squared() < 0.000001:
			break
	var resolved: Vector2 = global_position - origin
	global_position = origin
	force_update_transform()
	return resolved


func set_radius(radius: float) -> void:
	(footprint.shape as CircleShape2D).radius = maxf(1.0, radius)


func is_clear_at(world_position: Vector2) -> bool:
	# Pool activation is deferred. Query the world directly even while this body's
	# process mode is still disabled and its RID has not rejoined the space.
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = footprint.shape
	query.transform = Transform2D(0.0, world_position)
	query.collision_mask = collision_mask
	query.margin = collision_margin
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func can_reach(world_position: Vector2) -> bool:
	var _cpu_started: int = CPU_PROBE.begin()
	var _cpu_result: bool = _cpu_body_can_reach(world_position)
	CPU_PROBE.finish(22, _cpu_started)
	return _cpu_result


func _cpu_body_can_reach(world_position: Vector2) -> bool:
	force_update_transform()
	return not test_move(global_transform, world_position - global_position,
		null, collision_margin, true)
