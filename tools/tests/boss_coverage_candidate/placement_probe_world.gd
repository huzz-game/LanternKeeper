extends "res://game/night/night_world.gd"
## Test-only failure injection at the second ring placement, never natural-play evidence.

var reject_ring_placement: bool = false
var ring_center: Vector2 = Vector2.ZERO
var rejected_targets: Dictionary[int, Vector2] = {}
var retained_positions: Dictionary[int, Vector2] = {}


func _place_enemy(enemy: ShadowEnemy, desired: Vector2) -> bool:
	if reject_ring_placement and absf(
			desired.distance_to(ring_center) - CONTENT.boss_ring_radius) < 0.01:
		var identity: int = enemy.get_instance_id()
		rejected_targets[identity] = desired
		retained_positions[identity] = enemy.position
		return false
	return super._place_enemy(enemy, desired)
