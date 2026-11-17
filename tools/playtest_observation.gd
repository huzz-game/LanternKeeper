extends RefCounted
## QA telemetry only. Accepts value snapshots, never gameplay objects or input setters.

var _hero_position: Vector2 = Vector2.ZERO
var _hero_sample_position: Vector2 = Vector2.ZERO
var _hero_distance: float = 0.0
var _boss_id: int = 0
var _boss_position: Vector2 = Vector2.ZERO
var _boss_sample_position: Vector2 = Vector2.ZERO
var _boss_distance: float = 0.0
var _boss_reset: bool = false
var _frames: int = 0
var _blocked_frames: int = 0
var _last_wall_usec: int = 0
var _last_game_time: float = 0.0


func reset(hero_position: Vector2, wall_usec: int, game_time: float) -> void:
	_hero_position = hero_position
	_hero_sample_position = hero_position
	_hero_distance = 0.0
	_boss_id = 0
	_boss_position = Vector2.ZERO
	_boss_sample_position = Vector2.ZERO
	_boss_distance = 0.0
	_boss_reset = false
	_frames = 0
	_blocked_frames = 0
	_last_wall_usec = wall_usec
	_last_game_time = game_time


func record_frame(hero_position: Vector2, boss_id: int, boss_position: Vector2,
		blocked: bool) -> void:
	_hero_distance += _hero_position.distance_to(hero_position)
	_hero_position = hero_position
	_frames += 1
	if blocked:
		_blocked_frames += 1
	if boss_id != _boss_id:
		_boss_id = boss_id
		_boss_position = boss_position
		_boss_sample_position = boss_position
		_boss_distance = 0.0
		_boss_reset = true
	elif boss_id != 0:
		_boss_distance += _boss_position.distance_to(boss_position)
		_boss_position = boss_position


func snapshot(wall_usec: int, game_time: float) -> Dictionary:
	var hero_delta: Vector2 = _hero_position - _hero_sample_position
	var boss_delta: Vector2 = _boss_position - _boss_sample_position
	var result: Dictionary = {
		"window_wall_seconds": float(wall_usec - _last_wall_usec) / 1000000.0,
		"window_game_seconds": game_time - _last_game_time,
		"hero_position": [_hero_position.x, _hero_position.y],
		"hero_net_displacement": [hero_delta.x, hero_delta.y],
		"hero_sampled_path_distance": _hero_distance,
		"sampled_frames": _frames, "hero_blocked_frames": _blocked_frames,
		"boss_instance_id": _boss_id,
		"boss_position": null,
		"boss_net_displacement": null,
		"boss_sampled_path_distance": null,
		"boss_identity_changed_within_window": _boss_reset,
	}
	if _boss_id != 0:
		result["boss_position"] = [_boss_position.x, _boss_position.y]
		result["boss_net_displacement"] = [boss_delta.x, boss_delta.y]
		result["boss_sampled_path_distance"] = _boss_distance
	_hero_sample_position = _hero_position
	_boss_sample_position = _boss_position
	_hero_distance = 0.0
	_boss_distance = 0.0
	_boss_reset = false
	_frames = 0
	_blocked_frames = 0
	_last_wall_usec = wall_usec
	_last_game_time = game_time
	return result


func describe_targets(hero_position: Vector2, positions: Array[Vector2],
		radius: float, boss_id: int, boss_position: Vector2) -> Dictionary:
	var nearest: float = INF
	var in_radius: int = 0
	var closer_than_boss: int = 0
	var boss_distance: float = hero_position.distance_to(boss_position)
	for position: Vector2 in positions:
		var distance: float = hero_position.distance_to(position)
		nearest = minf(nearest, distance)
		if distance < radius:
			in_radius += 1
		if boss_id != 0 and distance < boss_distance:
			closer_than_boss += 1
	var result: Dictionary = {
		"alive_enemy_count": positions.size(),
		"alive_enemies_within_effective_radius": in_radius,
		"nearest_alive_enemy_distance": null,
		"effective_light_radius": radius,
		"hero_boss_distance": null,
		"boss_within_effective_radius": null,
		"enemies_closer_than_boss": null,
		"target_count_scope": "alive radius candidates; not per-weapon hits or boss priority",
	}
	if not positions.is_empty():
		result["nearest_alive_enemy_distance"] = nearest
	if boss_id != 0:
		result["hero_boss_distance"] = boss_distance
		result["boss_within_effective_radius"] = boss_distance < radius
		result["enemies_closer_than_boss"] = closer_than_boss
	return result
