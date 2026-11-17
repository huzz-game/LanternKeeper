extends Node2D
## Same-frame visual reference and candidate; not a performance measurement.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const TYPES: Array[int] = [0, 1, 3, 4]

@export var run_probe: bool = true

var output: String
var enemies: Array[ShadowEnemy] = []
var results: Array[Dictionary] = []

@onready var pool: ObjectPool = $EnemyPool
@onready var hero: LanternHero = $Hero
@onready var trail: TrailRecorder = $Trail
@onready var batch: Node = $ShadowBatches


func _ready() -> void:
	output = OS.get_environment("LANTERN_SHADOW_PROBE_OUT")
	assert(not output.is_empty())
	DirAccess.make_dir_recursive_absolute(output)
	get_viewport().transparent_bg = true
	hero.camera.enabled = false
	hero.aura.visible = false
	trail.set_process(false)
	batch.bind($EnemyPool, hero, trail)
	if run_probe:
		call_deferred("_run")


func _setup(count: int, overlap: bool = false) -> void:
	pool.release_all()
	enemies.clear()
	hero.visible = true
	hero.position = Vector2(0, 0)
	trail.visible = false
	for index: int in range(count):
		var enemy: ShadowEnemy = pool.acquire() as ShadowEnemy
		var pos: Vector2 = Vector2((index % 4 - 1.5) * 130.0, floori(float(index) / 4.0) * 50.0 - 60.0)
		if overlap:
			pos = Vector2((index % 5 - 2) * 6.0, (floori(float(index) / 5.0) - 2) * 3.0)
		enemy.setup(CONTENT.enemies[TYPES[index % 4]], pos, 1.0)
		enemy.sprite.scale = Vector2.ONE * enemy._rest_scale
		enemy.shadow.visible = true
		enemy.shadow.color = Color(0.025, 0.02, 0.07, 0.5)
		enemy.modulate = Color.WHITE
		enemies.append(enemy)


func _run() -> void:
	_setup(4)
	await _pair("four_types", false)
	await _pair("four_types_shadow_only", true)
	_setup(20, true)
	await _pair("twenty_overlap", false)
	await _pair("twenty_overlap_shadow_only", true)
	for index: int in range(enemies.size()):
		enemies[index].position += Vector2(index % 3 * 0.375, index % 4 * 0.125)
	await _pair("subpixel_overlap", true)
	# Equal Y ties, then cross the differently colored hero shadow and additive trail.
	for index: int in range(enemies.size()):
		enemies[index].position = Vector2((index % 5 - 2) * 5.0, 0.0)
	trail.visible = true
	trail.get_node("Line2D").points = PackedVector2Array([Vector2(-60, -2), Vector2(60, 2)])
	trail._process(0.0)
	await _pair("same_y_hero_trail", true)
	for index: int in range(enemies.size()):
		enemies[index].position.y = float(index - 10) * 0.5
	hero.position.y = 1.5
	await _pair("cross_hero_after_trail", true)
	hero.position.y = -1.5
	await _pair("cross_hero_before_trail", true)
	# Nonuniform colors make incorrect instance order observable.
	for index: int in range(enemies.size()):
		enemies[index].shadow.color = Color(0.02 + index * 0.015, 0.02, 0.07, 0.25 + index * 0.02)
	await _pair("colored_order_probe", true)
	enemies[0].visible = false
	enemies[1].shadow.visible = false
	pool.release(enemies[2])
	await _pair("hidden_and_released", true)
	var reused: ShadowEnemy = pool.acquire() as ShadowEnemy
	assert(reused == enemies[2])
	reused.setup(CONTENT.enemies[4], Vector2(15, 2.25), 1.0)
	reused.sprite.scale = Vector2.ONE * reused._rest_scale
	await _pair("same_frame_pool_reuse", true)
	pool.release_all()
	await _pair("all_released", true)
	_setup(4)
	await _pair("restart_four_types", false)
	_setup(20, true)
	trail.visible = true
	scale = Vector2.ONE * 1.15
	await _pair("game_zoom_1_15", true)
	scale = Vector2.ONE * 1.5028
	await _pair("reference_zoom_1_5028", true)
	position += Vector2(0.375, 0.125)
	await _pair("zoom_with_subpixel_pan", true)
	for step: int in range(5):
		for index: int in range(enemies.size()):
			enemies[index].position += Vector2(0.37 * (index % 3 - 1), 1.31)
		hero.position.y = float(step) - 2.0
		await _pair("moving_step_%d" % step, true)
	var next_scene: PackedScene = load("res://tools/shadow_batch_probe/fixture.tscn")
	var other: Node2D = next_scene.instantiate() as Node2D
	other.run_probe = false
	(other.get_node("EnemyPool") as ObjectPool).initial_size = 4
	other.position = Vector2(-2000, -2000)
	get_tree().root.add_child(other)
	other._setup(4)
	other.batch.enabled = true
	other.batch.sync()
	await _pair("second_world_resource_isolation", true)
	other.queue_free()
	await get_tree().process_frame
	other = null
	next_scene = null
	await _pair("other_world_freed", true)
	_setup(180, true)
	await _pair("one_eighty_overlap", true)
	pool.release_all()
	await _pair("one_eighty_released", true)
	_setup(20, true)
	hero.y_sort_enabled = true
	batch.audit_contract()
	assert(not batch.contract_reason.is_empty())
	await _pair("contract_fallback", true)
	hero.y_sort_enabled = false
	batch.audit_contract()
	assert(batch.contract_reason.is_empty())
	await _pair("contract_recovered", true)
	scale = Vector2.ONE
	position = Vector2(640, 360)
	_setup(3, true)
	trail.visible = true
	for origin_y: float in [-100.0, 0.0, 100.0]:
		for ordering: int in range(3):
			for index: int in range(3):
				var step: int = (index + ordering) % 3
				enemies[index].position = Vector2(0, origin_y + float(step) * 0.0006)
				enemies[index].shadow.color = [Color(0.7, 0.1, 0.1, 0.5),
					Color(0.1, 0.7, 0.1, 0.5), Color(0.1, 0.1, 0.7, 0.5)][index]
			hero.position = Vector2(0, origin_y + 0.0003)
			trail.position = Vector2(0, origin_y + 0.0009)
			await _pair("near_equal_y_%s_order_%d" % [str(origin_y), ordering], true)
	_setup(3, true)
	trail.visible = true
	for index: int in range(3):
		enemies[index].position = Vector2(0, float(index) * 0.000006)
		enemies[index].shadow.color = [Color(0.7, 0.1, 0.1, 0.5),
			Color(0.1, 0.7, 0.1, 0.5), Color(0.1, 0.1, 0.7, 0.5)][index]
	hero.position = Vector2(0, 0.000003)
	trail.position = Vector2(0, 0.000009)
	await _pair("near_zero_epsilon_triplet", true)
	_setup(4)
	scale = Vector2.ONE
	hero.position = Vector2.ZERO
	trail.position = Vector2.ZERO
	for origin_y: float in [-100.0, 0.0, 100.0]:
		for ordering: int in range(3):
			_setup(3, true)
			hero.position.y = -250.0
			trail.position.y = -240.0
			for index: int in range(3):
				enemies[index].position = Vector2(0, origin_y + float((index + ordering) % 3) * 0.0006)
			await _pair("same_color_near_y_%s_order_%d" % [str(origin_y), ordering], true)
			assert(batch.runtime_reason.is_empty())
			assert(batch.counts[0] + batch.counts[1] + batch.counts[2] == 3)
	_setup(180, true)
	hero.position.y = -250.0
	trail.position.y = -240.0
	for index: int in range(180):
		enemies[index].position = Vector2((index % 5 - 2) * 1.25,
			100.0 + float(index) * 0.0001)
	await _pair("same_color_180_near_chain", true)
	assert(batch.runtime_reason.is_empty())
	assert(batch.counts[0] + batch.counts[1] + batch.counts[2] == 180)
	_setup(3, true)
	hero.position.y = 100.0003
	trail.position.y = 100.0009
	for index: int in range(3):
		enemies[index].position = Vector2(0, 100.0 + float(index) * 0.0006)
	await _pair("same_color_near_hero_trail_stays_fallback", true)
	assert(batch.runtime_reason == "near_anchor")
	assert(batch.counts == PackedInt32Array([0, 0, 0]))
	for variant: String in ["color", "alpha", "shadow_modulate", "self_modulate",
		"actor_modulate", "equal_product_different_factors"]:
		_setup(3, true)
		hero.position.y = -250.0
		trail.position.y = -240.0
		for index: int in range(3):
			enemies[index].position = Vector2(0, 100.0 + float(index) * 0.0006)
		match variant:
			"color":
				enemies[1].shadow.color = Color(0.7, 0.2, 0.1, 0.5)
			"alpha":
				enemies[1].shadow.color.a = 0.25
			"shadow_modulate":
				enemies[1].shadow.modulate.a = 0.5
			"self_modulate":
				enemies[1].shadow.self_modulate.a = 0.5
			"actor_modulate":
				enemies[1].modulate.a = 0.5
			"equal_product_different_factors":
				enemies[0].shadow.color = Color(0.2, 0.2, 0.2, 0.5)
				enemies[1].shadow.color = Color(0.4, 0.4, 0.4, 1.0)
				enemies[1].shadow.modulate = Color(0.5, 0.5, 0.5, 0.5)
		await _pair("different_factors_" + variant, true)
		assert(batch.runtime_reason == "near_enemy")
		assert(batch.counts == PackedInt32Array([0, 0, 0]))
		for actor: ShadowEnemy in enemies:
			actor.shadow.modulate = Color.WHITE
			actor.shadow.self_modulate = Color.WHITE
			actor.modulate = Color.WHITE
	_setup(3, true)
	hero.position.y = -250.0
	trail.position.y = -240.0
	for index: int in range(3):
		enemies[index].position = Vector2(0, 100.0 + float(index) * 0.0006)
		enemies[index].shadow.modulate = Color(0.8, 0.8, 0.8, 0.8)
	await _pair("same_color_common_modulate", true)
	for actor: ShadowEnemy in enemies:
		actor.shadow.modulate = Color.WHITE
	_setup(4)
	hero.position = Vector2.ZERO
	trail.position = Vector2.ZERO
	for action: String in ["enabled_false", "process_disabled", "hidden", "detached", "freed"]:
		await _lifecycle_pair(action)
	var features: Dictionary = {}
	for feature: String in ["editor", "template", "debug", "release", "windows",
		"linux", "web", "gl_compatibility", "forward_plus", "mobile"]:
		features[feature] = OS.has_feature(feature)
	var viewport: Viewport = get_viewport()
	var report: Dictionary = {"cases": results, "feature_flags": features,
		"project_features": ProjectSettings.get_setting("application/config/features"),
		"viewport": {"size": [viewport.size.x, viewport.size.y],
			"transparent_bg": viewport.transparent_bg, "use_hdr_2d": viewport.use_hdr_2d,
			"msaa_2d": viewport.msaa_2d}, "engine": Engine.get_version_info(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"measurement": "Fixed-state RGBA equivalence only, not performance"}
	var file: FileAccess = FileAccess.open(output + "/fixture_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	pool.release_all()
	enemies.clear()
	await get_tree().root.get_node("AudioManager").shutdown()
	get_tree().quit()


func _pair(label: String, shadows_only: bool) -> void:
	for actor: ShadowEnemy in enemies:
		actor.sprite.visible = not shadows_only
	hero.visual.visible = not shadows_only
	for mode: String in ["reference", "candidate"]:
		batch.enabled = mode == "candidate"
		batch.sync()
		for frame: int in range(3):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var screenshot: Image = get_viewport().get_texture().get_image()
		assert(screenshot.save_png(output + "/" + label + "_" + mode + ".png") == OK)
		results.append({"case": label, "mode": mode, "batch_counts": batch.counts,
			"active_enemies": pool.in_use_count(), "contract_reason": batch.contract_reason,
			"pool_first_index": pool.get_child(0).get_index(),
			"runtime_reason": batch.runtime_reason,
			"image_format": screenshot.get_format()})


func _lifecycle_pair(action: String) -> void:
	for actor: ShadowEnemy in enemies:
		actor.sprite.visible = false
	hero.visual.visible = false
	batch.enabled = false
	batch.sync()
	await _save_lifecycle("lifecycle_" + action, "reference")
	batch.enabled = true
	batch.sync()
	assert(batch.counts[0] + batch.counts[1] + batch.counts[2] == 4)
	match action:
		"enabled_false":
			batch.enabled = false
		"process_disabled":
			batch.process_mode = Node.PROCESS_MODE_DISABLED
		"hidden":
			batch.hide()
		"detached":
			remove_child(batch)
		"freed":
			batch.queue_free()
			await get_tree().process_frame
			batch = null
	for actor: ShadowEnemy in enemies:
		assert(actor.shadow.visibility_layer == 1)
	await _save_lifecycle("lifecycle_" + action, "candidate")
	match action:
		"process_disabled":
			batch.process_mode = Node.PROCESS_MODE_INHERIT
		"hidden":
			batch.show()
		"detached":
			add_child(batch)
			move_child(batch, 1)
	if batch != null:
		batch.enabled = true
		batch.audit_contract()
		batch.sync()
		assert(batch.contract_reason.is_empty())
		assert(batch.counts[0] + batch.counts[1] + batch.counts[2] == 4)


func _save_lifecycle(label: String, mode: String) -> void:
	for frame: int in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var screenshot: Image = get_viewport().get_texture().get_image()
	assert(screenshot.save_png(output + "/" + label + "_" + mode + ".png") == OK)
	results.append({"case": label, "mode": mode, "active_enemies": pool.in_use_count(),
		"pool_first_index": pool.get_child(0).get_index(), "original_layers": [
			enemies[0].shadow.visibility_layer, enemies[1].shadow.visibility_layer,
			enemies[2].shadow.visibility_layer, enemies[3].shadow.visibility_layer]})
