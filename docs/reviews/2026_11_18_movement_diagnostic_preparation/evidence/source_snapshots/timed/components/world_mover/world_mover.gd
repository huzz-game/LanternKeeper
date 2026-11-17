class_name WorldMover
extends CharacterBody2D
## Sweeps a parent's foot collider against scenery using an explicit motion vector.
## The body returns to its local anchor before the caller applies the resolved displacement.

# DIAGNOSTIC_BEGIN
const MOVE_DIAG: Script = preload("res://core/utils/movement_diagnostics.gd")
# DIAGNOSTIC_END

@export var slide_iterations: int = 4
@export var collision_margin: float = 0.05

var blocked: bool = false
var wall_normal: Vector2 = Vector2.ZERO

@onready var footprint: CollisionShape2D = $Footprint


func resolve_motion(motion: Vector2, _diagnostic_actor: int = 2) -> Vector2:
	# DIAGNOSTIC_BEGIN
	var _diag_sweeps: int = 0
	MOVE_DIAG.count_event(0, _diagnostic_actor)
	if motion == Vector2.ZERO:
		MOVE_DIAG.count_event(1, _diagnostic_actor)
	# DIAGNOSTIC_END
	# DIAGNOSTIC_BEGIN
	var _diag_start_0: int = MOVE_DIAG.begin_span()
	# DIAGNOSTIC_END
	blocked = false
	wall_normal = Vector2.ZERO
	var origin: Vector2 = global_position
	var remainder: Vector2 = motion
	# DIAGNOSTIC_BEGIN
	MOVE_DIAG.end_span(0, _diagnostic_actor, _diag_start_0)
	# DIAGNOSTIC_END
	# DIAGNOSTIC_BEGIN
	var _diag_start_1: int = MOVE_DIAG.begin_span()
	# DIAGNOSTIC_END
	force_update_transform()
	# DIAGNOSTIC_BEGIN
	MOVE_DIAG.end_span(1, _diagnostic_actor, _diag_start_1)
	# DIAGNOSTIC_END
	for index: int in range(slide_iterations):
		# DIAGNOSTIC_BEGIN
		var _diag_start_2: int = MOVE_DIAG.begin_span()
		# DIAGNOSTIC_END
		var collision: KinematicCollision2D = move_and_collide(
			remainder, false, collision_margin, true)
		# DIAGNOSTIC_BEGIN
		MOVE_DIAG.end_span(2, _diagnostic_actor, _diag_start_2)
		# DIAGNOSTIC_END
		# DIAGNOSTIC_BEGIN
		_diag_sweeps += 1
		MOVE_DIAG.count_event(2, _diagnostic_actor)
		if collision != null:
			MOVE_DIAG.count_event(3, _diagnostic_actor)
		# DIAGNOSTIC_END
		# DIAGNOSTIC_BEGIN
		var _diag_start_3: int = MOVE_DIAG.begin_span()
		# DIAGNOSTIC_END
		if collision == null:
			# DIAGNOSTIC_BEGIN
			MOVE_DIAG.end_span(3, _diagnostic_actor, _diag_start_3)
			# DIAGNOSTIC_END
			break
		if not blocked:
			wall_normal = collision.get_normal()
		blocked = true
		remainder = collision.get_remainder().slide(collision.get_normal())
		if remainder.length_squared() < 0.000001:
			# DIAGNOSTIC_BEGIN
			MOVE_DIAG.end_span(3, _diagnostic_actor, _diag_start_3)
			# DIAGNOSTIC_END
			break
		# DIAGNOSTIC_BEGIN
		MOVE_DIAG.end_span(3, _diagnostic_actor, _diag_start_3)
		# DIAGNOSTIC_END
	# DIAGNOSTIC_BEGIN
	var _diag_start_4: int = MOVE_DIAG.begin_span()
	# DIAGNOSTIC_END
	var resolved: Vector2 = global_position - origin
	# DIAGNOSTIC_BEGIN
	MOVE_DIAG.end_span(4, _diagnostic_actor, _diag_start_4)
	# DIAGNOSTIC_END
	# DIAGNOSTIC_BEGIN
	var _diag_start_5: int = MOVE_DIAG.begin_span()
	# DIAGNOSTIC_END
	global_position = origin
	# DIAGNOSTIC_BEGIN
	MOVE_DIAG.end_span(5, _diagnostic_actor, _diag_start_5)
	# DIAGNOSTIC_END
	# DIAGNOSTIC_BEGIN
	var _diag_start_6: int = MOVE_DIAG.begin_span()
	# DIAGNOSTIC_END
	force_update_transform()
	# DIAGNOSTIC_BEGIN
	MOVE_DIAG.end_span(6, _diagnostic_actor, _diag_start_6)
	# DIAGNOSTIC_END
	# DIAGNOSTIC_BEGIN
	MOVE_DIAG.count_event(4 if blocked else 5, _diagnostic_actor)
	MOVE_DIAG.count_event(6, _diagnostic_actor, _diag_sweeps)
	# DIAGNOSTIC_END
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
	force_update_transform()
	return not test_move(global_transform, world_position - global_position,
		null, collision_margin, true)
