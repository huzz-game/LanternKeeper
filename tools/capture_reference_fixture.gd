extends SceneTree
## Explicit art fixture: real scene, real field coverage, controlled initial state.
## Captured before normal simulation resumes; never presented as an organic playthrough.

var app: Node
var world: Node
var model: RefCounted


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	app = load("res://game/night/lantern_keeper.tscn").instantiate()
	root.add_child(app)
	app.pause_on_focus_loss = false
	app.start_run(1117)
	world = app.world
	world.set_physics_process(false)
	model = app.session
	model.level = 8
	model.xp = 48
	model.health = model.max_health()
	model.fuel = model.max_fuel() * 0.78
	model.charge = 300.0
	model.dawn = 0.45
	model.arts.assign({"firefly": 2, "star": 2, "orbit": 2, "prism": 2})
	world.hero.position = Vector2.ZERO
	world.hero.camera.position_smoothing_enabled = false
	world.hero.step(0.01, 0.0, 1000.0, model.radius())
	world.field.light_position = Vector2.ZERO
	world.field.light_radius = model.radius()
	world._scenery.light_position = Vector2.ZERO
	world._scenery.light_radius = model.radius()
	# A winding flowering corridor joins the lower-left meadow to the player.
	world.field.fill_polygon(PackedVector2Array([Vector2(-1000, -20),
		Vector2(-550, -20), Vector2(-320, 45), Vector2(-140, -65),
		Vector2(-50, -35), Vector2(-100, 100), Vector2(-230, 170),
		Vector2(-380, 330), Vector2(-300, 1000), Vector2(-1000, 1000)]))
	# Off-camera real bloom brings total map coverage to the reference's 32%.
	for y: int in range(world.field.grid_width):
		for x: int in range(world.field.grid_width):
			if world.field.flower_count >= 1311:
				break
			var center: Vector2 = world.field.center(Vector2i(x, y))
			if center.y < -550.0:
				world.field.illuminate(center, 1.0, 3.0)
	world.field.tick(1.0)
	# Positions are world-space and use actual pooled enemies.
	var positions: Array[Vector2] = [Vector2(-275, -185), Vector2(-210, -205),
		Vector2(-225, -150), Vector2(-145, -135), Vector2(-210, -95),
		Vector2(-420, -15), Vector2(-295, 5), Vector2(105, -130),
		Vector2(160, -75), Vector2(210, -20), Vector2(170, 35),
		Vector2(120, 75), Vector2(245, 110), Vector2(325, -140),
		Vector2(400, -95), Vector2(315, -40), Vector2(370, 80),
		Vector2(410, 100), Vector2(175, 190), Vector2(120, 230)]
	for pos: Vector2 in positions:
		var enemy: Node = world.spawn_enemy(0)
		enemy.position = pos
		enemy.tick(0.3, pos, pos.length() < model.radius(), false)
		enemy._reveal = 1.0 if pos.length() < model.radius() else 0.0
		assert(enemy.visible and enemy.sprite.visible)
		assert(enemy.sprite.scale.x * enemy.sprite.texture.get_width() / 4.0 > 40.0,
			"Fixture enemy must have finished its spawn animation and be readable")
	# An open, curved trail; no fabricated loop closure or gameplay reward.
	world.trail.duration = 10.0
	for index: int in range(100):
		var t: float = float(index) / 99.0
		world.trail.track(Vector2(-60.0 + sin(t * TAU) * 80.0,
			230.0 * (1.0 - t)), 0.025)
	app.ui._notice_left = 0.0
	for index: int in range(15):
		await process_frame
	app.ui._notice_left = 0.0
	app.ui.notice.hide()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/reports/combat_reference_fixture.png")
	print("REFERENCE_FIXTURE " + JSON.stringify({"seed": 1117, "level": model.level,
		"flower_count": world.field.flower_count, "bloom_ratio": world.field.ratio(),
		"viewport": root.size, "enemies": world.enemies.size()}))
	world.stop()
	app.queue_free()
	model = null
	await process_frame
	world = null
	app = null
	quit()
