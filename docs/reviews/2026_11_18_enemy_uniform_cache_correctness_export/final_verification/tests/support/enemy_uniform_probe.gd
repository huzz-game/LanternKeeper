extends RefCounted
## Shared controlled-state probe for BOTH frozen versions; never reads cache fields.

const WORLD: PackedScene = preload("res://game/night/night_world.tscn")
const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const SEED: int = 1117
const STEPS: Array[String] = [
	"setup", "dark_plateau", "light_entry", "light_plateau", "direct_reveal",
	"hit_peak", "settings_same_frame", "flash_reduced", "flash_normal",
	"hit_decay", "hit_zero", "light_exit", "shared_material_isolation",
	"death_no_tick", "same_frame_reuse", "reused_visible", "repeat_setup",
	"fixture_post_tick_assignment", "witch_far", "witch_near", "witch_recovered",
	"witch_reused", "moving_animation"
]

var world: NightWorld
var first: ShadowEnemy
var second: ShadowEnemy
var errors: Array[String] = []
var trace: Array[Dictionary] = []
var _saved_reduce_flashing: bool = false
var _previous_age: float = 0.0


func prepare(parent: Node) -> void:
	_saved_reduce_flashing = Settings.reduce_flashing
	Settings.reduce_flashing = false
	world = WORLD.instantiate() as NightWorld
	parent.add_child(world)
	_freeze_callbacks(world)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, SEED)
	world.start(model)
	world.hero.position = Vector2.ZERO
	world.hero.camera.position_smoothing_enabled = false
	world.hero.camera.force_update_scroll()
	world.field._process(0.0)
	first = world.spawn_enemy(0, true)
	second = world.spawn_enemy(0, true)
	_check(first != null and second != null, "two pooled enemies acquired")
	if first == null or second == null:
		return
	first.setup(CONTENT.enemies[0], Vector2(-120.0, 40.0), 1.0)
	second.setup(CONTENT.enemies[0], Vector2(120.0, 40.0), 1.0)
	_check(first.sprite.material == second.sprite.material, "material actually shared")


func step(index: int) -> void:
	var label: String = STEPS[index]
	match label:
		"setup":
			_expect_uniform(first, &"edge_light", 0.0)
			_expect_uniform(first, &"flash_amount", 0.0)
		"dark_plateau":
			_tick(first, 0.3, false)
			_previous_age = first.age
			for iteration: int in range(8):
				_tick(first, 0.02, false)
			_check(first.age > _previous_age, "plateau continues age and animation")
			_expect_uniform(first, &"edge_light", 0.0)
		"light_entry":
			_tick(first, 0.05, true)
			_expect_uniform(first, &"edge_light", 0.25)
		"light_plateau":
			_tick(first, 0.2, true)
			_tick(first, 0.1, true)
			_expect_uniform(first, &"edge_light", 1.0)
			_check(first.visible and first.sprite.visible, "lit enemy actually visible")
			_check(first.sprite.scale.x * first.sprite.get_rect().size.x > 40.0,
				"spawn animation has reached readable size")
		"direct_reveal":
			first._reveal = 0.375
			_tick(first, 0.0, true)
			_expect_uniform(first, &"edge_light", 0.375)
			_record("direct_reveal_zero_delta")
			_tick(first, 0.025, true)
			_expect_uniform(first, &"edge_light", 0.5)
		"hit_peak":
			_check(not first.hit(1.0, first.position - Vector2.RIGHT), "nonlethal hit")
			_tick(first, 0.0, true)
			_expect_uniform(first, &"flash_amount", 0.85)
		"settings_same_frame":
			var frame: int = Engine.get_process_frames()
			var timer: float = first.flash_left
			for reduced: bool in [true, false, true]:
				Settings.reduce_flashing = reduced
				_tick(first, 0.0, true)
				_expect_uniform(first, &"flash_amount", 0.18 if reduced else 0.85)
				_check(first.flash_left == timer, "zero delta retains flash timer")
				_record("same_frame_reduced_" + str(reduced))
			_check(Engine.get_process_frames() == frame, "settings toggles share frame")
		"flash_reduced":
			Settings.reduce_flashing = true
			_tick(first, 0.0, true)
			_expect_uniform(first, &"flash_amount", 0.18)
		"flash_normal":
			Settings.reduce_flashing = false
			_tick(first, 0.0, true)
			_expect_uniform(first, &"flash_amount", 0.85)
		"hit_decay":
			_tick(first, 0.03, true)
			_expect_uniform(first, &"flash_amount", 0.85 * 2.0 / 3.0)
		"hit_zero":
			_tick(first, 0.2, true)
			_tick(first, 0.0, true)
			_expect_uniform(first, &"flash_amount", 0.0)
		"light_exit":
			_tick(first, 0.05, false)
			_expect_uniform(first, &"edge_light", 0.75)
			_record("exit_transition")
			_tick(first, 0.3, false)
			_expect_uniform(first, &"edge_light", 0.0)
		"shared_material_isolation":
			_tick(first, 0.3, true)
			first.hit(1.0, first.position - Vector2.RIGHT)
			_tick(first, 0.0, true)
			_tick(second, 0.3, false)
			_expect_uniform(first, &"edge_light", 1.0)
			_expect_uniform(first, &"flash_amount", 0.85)
			_expect_uniform(second, &"edge_light", 0.0)
			_expect_uniform(second, &"flash_amount", 0.0)
			_check(first.sprite.material == second.sprite.material, "shared after updates")
		"death_no_tick":
			_check(first.hit(first.hp + 1.0, first.position), "lethal hit")
			var before: Dictionary = enemy_state(first)
			_tick(first, 0.3, false)
			_check(enemy_state(first) == before, "dead tick leaves all observed state intact")
		"same_frame_reuse":
			var released: ShadowEnemy = first
			var frame: int = Engine.get_process_frames()
			world._remove_enemy(first)
			_check(not released.visible and not released.alive, "release hides enemy")
			first = world.spawn_enemy(0, true)
			_check(first == released, "LIFO pool reuses exact node")
			_check(Engine.get_process_frames() == frame, "reuse happens in same frame")
			first.position = Vector2(-120.0, 40.0)
			_expect_uniform(first, &"edge_light", 0.0)
			_expect_uniform(first, &"flash_amount", 0.0)
			_expect_uniform(second, &"edge_light", 0.0)
		"reused_visible":
			_check(first.process_mode == Node.PROCESS_MODE_INHERIT, "latest deferred mode wins")
			_check(first.visible and first.alive, "reused node remains active")
			_tick(first, 0.3, true)
			_expect_uniform(first, &"edge_light", 1.0)
		"repeat_setup":
			first.setup(CONTENT.enemies[0], Vector2(-120.0, 40.0), 1.0)
			# External contamination proves setup really writes, even with cached zeros.
			first.sprite.set_instance_shader_parameter(&"edge_light", 0.6)
			first.sprite.set_instance_shader_parameter(&"flash_amount", 0.7)
			first.setup(CONTENT.enemies[0], Vector2(-120.0, 40.0), 1.0)
			_expect_uniform(first, &"edge_light", 0.0)
			_expect_uniform(first, &"flash_amount", 0.0)
		"fixture_post_tick_assignment":
			_tick(first, 0.3, true)
			first._reveal = 1.0
			_expect_uniform(first, &"edge_light", 1.0)
			first._reveal = 0.375
			_expect_uniform(first, &"edge_light", 1.0)
			_record("post_tick_assignment_has_no_immediate_render_side_effect")
			_tick(first, 0.0, true)
			_expect_uniform(first, &"edge_light", 0.375)
		"witch_far":
			first.setup(_entry("witch"), Vector2(160.0, 0.0), 1.0)
			_tick(first, 0.3, false)
			first.hp = first.maximum_hp * 0.4
			world._tick_enemies(0.0, 200.0)
			_check(absf(first.sprite.modulate.a - 0.22) < 0.000001, "world witch far alpha")
		"witch_near":
			first.position = Vector2(80.0, 0.0)
			world._tick_enemies(0.0, 200.0)
			_check(first.sprite.modulate.a == 1.0, "world witch near alpha")
		"witch_recovered":
			first.position = Vector2(160.0, 0.0)
			world._tick_enemies(0.0, 200.0)
			first.hp = first.maximum_hp
			world._tick_enemies(0.0, 200.0)
			_check(first.sprite.modulate.a == 1.0, "tick restores healed witch alpha")
		"witch_reused":
			first.setup(CONTENT.enemies[0], Vector2(-120.0, 40.0), 1.0)
			_tick(first, 0.3, false)
			_check(first.sprite.modulate.a == 1.0, "setup removes witch alpha")
		"moving_animation":
			first.root_left = 0.0
			first.slow_factor = 0.75
			first.knockback = Vector2(12.0, 0.0)
			first.tick(0.05, first.position + Vector2(45.0, 0.0), true, false)
	_record(label)


func snapshot() -> Dictionary:
	return {"first": enemy_state(first), "second": enemy_state(second),
		"reduce_flashing": Settings.reduce_flashing,
		"shared_material": first.sprite.material == second.sprite.material,
		"pool_in_use": world._enemy_pool.in_use_count(),
		"pool_free": world._enemy_pool.free_count()}


func enemy_state(enemy: ShadowEnemy) -> Dictionary:
	var result: Dictionary = {}
	for key: String in ["hp", "maximum_hp", "alive", "age", "attack_left", "behavior_left",
		"flash_left", "root_left", "slow_factor", "boss_windup_left", "boss_phase",
		"boss_has_secondary", "_reveal", "_was_lit", "_rest_scale", "_entry_left",
		"_previous_behavior_left", "_avoidance_sign", "_avoidance_probe_left", "visible"]:
		result[key] = enemy.get(key)
	for key: String in ["position", "knockback", "destination", "boss_target",
		"boss_secondary_target", "_avoidance_direction"]:
		var value: Vector2 = enemy.get(key)
		result[key] = [value.x, value.y]
	result["edge_light"] = enemy.sprite.get_instance_shader_parameter(&"edge_light")
	result["flash_amount"] = enemy.sprite.get_instance_shader_parameter(&"flash_amount")
	result["sprite_position"] = [enemy.sprite.position.x, enemy.sprite.position.y]
	result["sprite_scale"] = [enemy.sprite.scale.x, enemy.sprite.scale.y]
	result["sprite_rotation"] = enemy.sprite.rotation
	result["sprite_flip_h"] = enemy.sprite.flip_h
	var color: Color = enemy.sprite.modulate
	result["sprite_modulate"] = [color.r, color.g, color.b, color.a]
	result["texture"] = enemy.sprite.texture.resource_path
	result["animation"] = str(enemy.animator._animation)
	result["frame_index"] = enemy.animator._frame_index
	result["animation_elapsed"] = enemy.animator._elapsed
	result["animation_locked"] = enemy.animator._locked
	return result


func cleanup() -> void:
	Settings.reduce_flashing = _saved_reduce_flashing
	if is_instance_valid(world):
		world.stop()
		world.queue_free()


func _tick(enemy: ShadowEnemy, delta: float, lit: bool) -> void:
	enemy.tick(delta, enemy.position, lit, false)


func _record(label: String) -> void:
	trace.append({"label": label, "state": snapshot()})


func _check(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)


func _expect_uniform(enemy: ShadowEnemy, parameter: StringName, expected: float) -> void:
	var actual: Variant = enemy.sprite.get_instance_shader_parameter(parameter)
	_check(actual is float, str(parameter) + " returns a real float")
	if actual is float:
		_check(absf(float(actual) - expected) < 0.000001,
			"%s expected %.9f got %.9f" % [parameter, expected, float(actual)])


func _entry(id: String) -> Dictionary:
	for entry: Dictionary in CONTENT.enemies:
		if str(entry.id) == id:
			return entry
	return {}


func _freeze_callbacks(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children():
		_freeze_callbacks(child)
