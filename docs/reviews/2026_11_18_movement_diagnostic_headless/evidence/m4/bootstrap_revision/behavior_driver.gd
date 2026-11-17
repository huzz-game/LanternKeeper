extends RefCounted
## Controlled native-physics fixture, not natural gameplay or a performance sample.

const WORLD: PackedScene = preload("res://game/night/night_world.tscn")
const OBSTACLES: PackedScene = preload("res://tests/fixtures/world_obstacles.tscn")
const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const DIAG: Script = preload("res://core/utils/movement_diagnostics.gd")
const STEPS: Array[int] = [0, 120, 360, 600]
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var _host: Node
var _world: NightWorld
var _failures: Array[String] = []
var _trace: Array[Dictionary] = []
var _diagnostics: Array[Dictionary] = []
var _images: Array[Dictionary] = []


func run(host: Node, options: Dictionary) -> Dictionary:
	_host = host
	DIAG.configure()
	_check(str(options.get("diagnostic_variant")) == DIAG.MODE, "variant mismatch")
	if str(options.get("mode")) == "parse":
		return _parse_scenes()
	await _movement_cases()
	_world = WORLD.instantiate() as NightWorld
	_host.add_child(_world)
	_freeze(_world)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 1117)
	model.arts.clear()
	_world.start(model)
	_world.hero.camera.position_smoothing_enabled = false
	_world.hero.camera.force_update_scroll()
	for index: int in range(180):
		var enemy: ShadowEnemy = _world.spawn_enemy(index % 5)
		if enemy == null:
			_failures.append("Could not acquire 180 enemies")
			break
		enemy.position = Vector2.from_angle(index * TAU / 180.0) * (160.0 + index % 4 * 30.0)
		if str(enemy.data.id) == "moth":
			_world._remove_enemy(enemy)
			enemy = _world.spawn_enemy(0)
			enemy.position = Vector2.from_angle(index * TAU / 180.0) * 220.0
		enemy.maximum_hp = 1000000000.0
		enemy.hp = enemy.maximum_hp
	await _host.get_tree().physics_frame
	DIAG.reset()
	for step: int in range(601):
		if step > 0:
			_advance()
		if STEPS.has(step):
			await _capture(step, options)
	for action: StringName in ACTIONS:
		Input.action_release(action)
	_damage_and_reuse()
	DIAG.stop()
	_world.stop()
	_world.queue_free()
	_world = null
	await _host.get_tree().process_frame
	return {"failures": _failures, "trace": _trace, "diagnostics": _diagnostics,
		"images": _images, "seed": 1117, "steps": STEPS, "mode": DIAG.MODE}


func _parse_scenes() -> Dictionary:
	var scripts: Array[String] = ["res://components/world_mover/world_mover.gd",
		"res://entities/enemies/shadows/shadow_enemy.gd",
		"res://entities/player/ah_ying/lantern_hero.gd", "res://game/night/night_world.gd",
		"res://diagnostic/diagnostic_profile.gd"]
	for path: String in scripts:
		var loaded: Script = load(path) as Script
		_check(loaded != null and loaded.can_instantiate(), "load " + path)
	var trees: Dictionary = {}
	for path: String in ["res://diagnostic/bootstrap.tscn",
		"res://diagnostic/diagnostic_profile.tscn"]:
		var scene: PackedScene = load(path) as PackedScene
		var instance: Node = scene.instantiate()
		trees[path] = {"root": str(instance.name), "children": instance.get_child_count()}
		_check(instance.get_child_count() == 0, "single-node scene tree " + path)
		# Never add the observer to the tree during a parse/inspection stage.
		instance.queue_free()
	return {"failures": _failures, "scene_trees": trees, "mode": DIAG.MODE}


func _movement_cases() -> void:
	var fixture: Node2D = OBSTACLES.instantiate() as Node2D
	_host.add_child(fixture)
	_freeze(fixture)
	var hero: LanternHero = fixture.get_node("Hero") as LanternHero
	var enemy: ShadowEnemy = fixture.get_node("Enemy") as ShadowEnemy
	await _host.get_tree().physics_frame
	for origin: Vector2 in [Vector2(-200, -20), Vector2(200, -20),
		Vector2(0, -200), Vector2(0, 200)]:
		hero.position = origin
		var goal: Vector2 = Vector2(0, -20)
		hero.move_in_world(origin.direction_to(goal) * 250.0)
		_check(hero.position.distance_to(goal) > 25.0, "rock stops fast motion")
		_check((hero.position - goal).dot(origin - goal) > 0.0, "stays on entry side")
		_check(hero.mover.position.length() < 0.001, "hero foot anchor")
		_trace.append({"label": "rock", "origin": _vector(origin),
			"position": _vector(hero.position), "mover": _mover(hero.mover)})
		hero.move_in_world(Vector2.ZERO)
		_trace.append({"label": "zero_motion", "position": _vector(hero.position),
			"mover": _mover(hero.mover)})
	var finishes: Array[Vector2] = []
	for _repetition: int in range(2):
		enemy.setup(CONTENT.enemies[0], Vector2(0, 130), 1.0)
		for _step: int in range(1200):
			var previous: Vector2 = enemy.position
			enemy.tick(1.0 / 60.0, Vector2(0, -180), true, false)
			_check(enemy.position.distance_to(previous) < 3.0, "no pursuit teleport")
			if enemy.position.distance_to(Vector2(0, -180)) < 8.0:
				break
		_check(enemy.position.distance_to(Vector2(0, -180)) < 8.0, "pursuit reaches target")
		finishes.append(enemy.position)
		_trace.append({"label": "pursuit", "state": _enemy(enemy)})
		enemy.on_pool_released()
		_check(enemy._avoidance_direction == Vector2.ZERO, "release clears steering")
	_check(finishes[0].distance_to(finishes[1]) < 0.01, "reuse pursuit is deterministic")
	_diagnostics.append(DIAG.snapshot())
	fixture.queue_free()
	await _host.get_tree().process_frame
	await _host.get_tree().process_frame


func _advance() -> void:
	var angle: float = _world.hero.position.angle() + 0.23
	var direction: Vector2 = _world.hero.position.direction_to(Vector2.from_angle(angle) * 105.0)
	var strengths: Array[float] = [maxf(0.0, -direction.x), maxf(0.0, direction.x),
		maxf(0.0, -direction.y), maxf(0.0, direction.y)]
	for index: int in range(ACTIONS.size()):
		if strengths[index] > 0.001:
			Input.action_press(ACTIONS[index], strengths[index])
		else:
			Input.action_release(ACTIONS[index])
	var radius: float = _world.effective_radius()
	_world.hero.step(1.0 / 60.0, _world.session.speed(), 990.0, radius)
	for enemy: ShadowEnemy in _world.enemies:
		var lit: bool = enemy.position.distance_to(_world.hero.position) <= radius
		enemy.tick(1.0 / 60.0, _world.hero.position, lit, false)
	_world.session.elapsed += 1.0 / 60.0
	_world.field._process(1.0 / 60.0)


func _capture(step: int, options: Dictionary) -> void:
	_world.hero.camera.force_update_scroll()
	_world.queue_redraw()
	await _host.get_tree().process_frame
	await _host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var states: Array[Dictionary] = []
	var indices: Array[int] = []
	for enemy: ShadowEnemy in _world.enemies:
		states.append(_enemy(enemy))
		indices.append(enemy.get_index())
	_check(indices.size() == 180, "180 active")
	_check(_world._enemy_pool.get_child_count() == 184, "184 resident")
	for index: int in range(indices.size()):
		_check(indices[index] == 183 - index, "frozen pool order")
	_trace.append({"label": "frame_" + str(step), "enemies": states, "indices": indices,
		"hero": {"position": _vector(_world.hero.position),
			"facing": _vector(_world.hero.facing), "mover": _mover(_world.hero.mover),
			"phase": _world.hero._phase, "animation": str(_world.hero.animator._animation),
			"frame": _world.hero.animator._frame_index},
		"session": {"elapsed": _world.session.elapsed, "health": _world.session.health,
			"rng_state": str(_world.session.rng.state), "kills": _world.session.kills}})
	_diagnostics.append(DIAG.snapshot())
	var path: String = str(options.image_dir).path_join("frame_%04d.png" % step)
	var image: Image = _host.get_tree().root.get_texture().get_image()
	_check(image.save_png(path) == OK, "save fixed-state engine image")
	_images.append({"step": step, "path": path, "sha256": FileAccess.get_sha256(path),
		"width": image.get_width(), "height": image.get_height(),
		"source": "actual engine viewport; manual fixed-step controlled fixture"})


func _damage_and_reuse() -> void:
	_world.stop()
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 1117)
	_world.start(model)
	var ordinary: ShadowEnemy = _world.spawn_enemy(0, true)
	var shield: ShadowEnemy = _world.spawn_enemy(8, true)
	var elite: ShadowEnemy = _world.spawn_enemy(5, true)
	ordinary.position = Vector2(10, 0)
	shield.position = Vector2(800, 0)
	elite.position = Vector2(50, 0)
	ordinary.hp = 10000.0
	shield.hp = 10000.0
	DIAG.reset()
	var before: float = ordinary.hp
	_world.deal_damage(ordinary, 10.0)
	_check(ordinary.hp < before, "ordinary damage applied")
	_radius_counts(0, 1, 1)
	_trace.append({"label": "ordinary_damage", "delta": before - ordinary.hp})
	DIAG.reset()
	_world.deal_damage(shield, 10.0)
	_check(shield.hp == 10000.0, "far shield short circuit")
	_radius_counts(1, 0, 0)
	DIAG.reset()
	var radius_before: float = _world.effective_radius()
	_world.deal_damage(elite, 1000000.0)
	var radius_after: float = _world.effective_radius()
	_check(radius_after > radius_before, "elite death changes radius in same call sequence")
	var pool_index: int = elite.get_index()
	var reused: ShadowEnemy = _world.spawn_enemy(0, true)
	_check(reused == elite and reused.get_index() == pool_index, "same pooled node reused")
	_check(reused._avoidance_direction == Vector2.ZERO, "setup clears steering")
	_check(reused.knockback == Vector2.ZERO and reused.root_left == 0.0, "setup clears forces")
	reused.setup(CONTENT.enemies[0], Vector2(-360, 40), 1.0)
	reused.tick(1.0, Vector2(-360, -180), true, false)
	_check(reused.position.y > -35.0, "same-frame reused mover collides")
	before = ordinary.hp
	_world.deal_damage(ordinary, 10.0)
	_trace.append({"label": "elite_death_reuse", "radius_before": radius_before,
		"radius_after": radius_after, "ordinary_delta": before - ordinary.hp,
		"reused": _enemy(reused), "kills": model.kills})
	_diagnostics.append(DIAG.snapshot())


func _radius_counts(shield: int, outer: int, inner: int) -> void:
	var snapshot: Dictionary = DIAG.snapshot()
	_diagnostics.append(snapshot)
	if DIAG.MODE != "baseline":
		var counts: PackedInt64Array = snapshot.radius_calls
		_check(counts[1] == shield and counts[2] == outer and counts[3] == inner,
			"damage radius calls preserve short circuit")


func _enemy(enemy: ShadowEnemy) -> Dictionary:
	var result: Dictionary = {"pool_index": enemy.get_index(), "id": str(enemy.data.id),
		"mover": _mover(enemy.mover)}
	for key: String in ["hp", "maximum_hp", "alive", "age", "attack_left", "behavior_left",
		"flash_left", "root_left", "slow_factor", "_reveal", "_was_lit", "_rest_scale",
		"_entry_left", "_previous_behavior_left", "_avoidance_sign", "_avoidance_probe_left",
		"visible"]:
		result[key] = enemy.get(key)
	for key: String in ["position", "knockback", "destination", "_avoidance_direction"]:
		var value: Vector2 = enemy.get(key)
		result[key] = _vector(value)
	result["edge_light"] = enemy.sprite.get_instance_shader_parameter(&"edge_light")
	result["flash_amount"] = enemy.sprite.get_instance_shader_parameter(&"flash_amount")
	result["sprite_position"] = _vector(enemy.sprite.position)
	result["sprite_scale"] = _vector(enemy.sprite.scale)
	result["sprite_rotation"] = enemy.sprite.rotation
	result["sprite_flip_h"] = enemy.sprite.flip_h
	var color: Color = enemy.sprite.modulate
	result["sprite_modulate"] = [color.r, color.g, color.b, color.a]
	result["texture"] = enemy.sprite.texture.resource_path
	result["animation"] = str(enemy.animator._animation)
	result["animation_frame"] = enemy.animator._frame_index
	result["animation_elapsed"] = enemy.animator._elapsed
	result["animation_locked"] = enemy.animator._locked
	return result


func _mover(mover: WorldMover) -> Dictionary:
	return {"position": _vector(mover.position), "blocked": mover.blocked,
		"wall_normal": _vector(mover.wall_normal)}


func _vector(value: Vector2) -> Array[float]:
	return [value.x, value.y]


func _freeze(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children():
		_freeze(child)


func _check(condition: bool, message: String) -> void:
	if not condition and not _failures.has(message):
		_failures.append(message)
