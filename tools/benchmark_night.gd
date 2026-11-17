extends SceneTree
## Bounded rendered benchmark. Does not read or mutate the user's progression.

var world: Node
var model: RefCounted
var samples: PackedFloat64Array = PackedFloat64Array()
var frame: int = 0
var previous: int = 0
var draw_calls: int = 0


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	world = load("res://game/night/night_world.tscn").instantiate()
	root.add_child(world)
	model = load("res://core/data/night_session.gd").new()
	model.setup(load("res://core/data/night_content.tres"), "xing_chuan", {}, 7001)
	model.arts.assign({"prism": 5, "firefly": 5, "orbit": 5, "star": 5})
	model.awakened.assign({"prism": true, "firefly": true, "orbit": true, "star": true})
	world.start(model)
	world._invulnerable_left = 1000.0
	world.field.illuminate(Vector2.ZERO, 650.0, 10.0)
	previous = Time.get_ticks_usec()
	process_frame.connect(_measure)


func _measure() -> void:
	var now: int = Time.get_ticks_usec()
	var milliseconds: float = (now - previous) / 1000.0
	previous = now
	frame += 1
	while model.pending_levels > 0:
		model.apply_choice(model.choices()[0])
	world.running = true
	while world.enemies.size() < 180:
		var enemy: Node = world.spawn_enemy(4)
		if enemy == null:
			break
		enemy.position = Vector2.from_angle(model.rng.randf_range(0.0, TAU)) \
			* model.rng.randf_range(140.0, 500.0)
	if frame > 90:
		samples.append(milliseconds)
		draw_calls = maxi(draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if frame >= 330:
		var total: float = 0.0
		for sample: float in samples:
			total += sample
		samples.sort()
		print("NIGHT_BENCHMARK " + JSON.stringify({"samples": samples.size(),
			"mean_ms": total / samples.size(), "p95_ms": samples[floori(samples.size() * 0.95)],
			"max_draw_calls": draw_calls, "enemies": world.enemies.size(),
			"renderer": RenderingServer.get_video_adapter_name()}))
		world.stop()
		process_frame.disconnect(_measure)
		world.queue_free()
		model = null
		await process_frame
		world = null
		quit()
