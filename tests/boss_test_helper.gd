extends "res://tests/test_case.gd"
## Shared controlled Boss fixtures; no test methods in this helper.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")

var _profile_before: Dictionary = {}
var _guidance_before: bool = true


func before_each() -> void:
	_profile_before = NightProfile.payload().duplicate(true)
	_guidance_before = Settings.first_night_guidance


func after_each() -> void:
	get_tree().paused = false
	NightProfile.apply_payload(_profile_before)
	Settings.first_night_guidance = _guidance_before


func _world(scene_path: String = "res://game/night/night_world.tscn",
		map_id: String = "meadow") -> NightWorld:
	var world: NightWorld = add_scene(scene_path) as NightWorld
	world.set_physics_process(false)
	var model: NightSession = NightSession.new()
	model.setup(CONTENT, "ah_ying", {}, 8821)
	model.depth = 8
	model.map_id = map_id
	world.start(model)
	return world


func _boss(world: NightWorld, index: int = 6) -> ShadowEnemy:
	var enemy: ShadowEnemy = world.spawn_enemy(index, true)
	assert_not_null(enemy)
	enemy.hp = enemy.maximum_hp * 0.2
	enemy.behavior_left = 0.0
	return enemy


func _assert_cast_reset(enemy: ShadowEnemy) -> void:
	assert_almost_eq(enemy.boss_windup_left, 0.0)
	assert_eq(enemy.boss_phase, 1)
	assert_eq(enemy.boss_target, Vector2.ZERO)
	assert_eq(enemy.boss_secondary_target, Vector2.ZERO)
	assert_false(enemy.boss_has_secondary)


func _activate_both_effects(world: NightWorld) -> void:
	world.hero.position = Vector2(96, 144)
	world.lamps[0].position = Vector2(-160, 240)
	world.lamps[0].lit = true
	var witch: ShadowEnemy = _boss(world, 7)
	world._tick_boss_cast(witch, 0.0)
	world._tick_boss_cast(witch, 1.0)
	var eye: ShadowEnemy = _boss(world, 6)
	world._tick_boss_cast(eye, 0.0)
	world._tick_boss_cast(eye, 1.0)
	assert_gt(world._fog_left, 0.0)
	assert_gt(world.eclipse_left, 0.0)
	assert_true(world._fog_has_lamp)
	assert_ne(world._fog_center, Vector2.ZERO)
	assert_ne(world._fog_lamp_center, Vector2.ZERO)
