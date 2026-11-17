extends "res://tests/test_case.gd"
## Real production scenes must select reviewed libraries and survive pooled reuse.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func test_all_heroes_animate_and_keep_their_feet_at_the_origin() -> void:
	var hero: LanternHero = add_scene("res://entities/player/ah_ying/lantern_hero.tscn") as LanternHero
	for id: String in ["ah_ying", "hua_ling", "xing_chuan", "tong_hu"]:
		hero.apply_character(id)
		hero.reset()
		assert_eq(str(hero.animator.library.get_meta(&"content_id")), id)
		var bounds: Rect2 = hero.animator.library.get_meta(&"visual_bounds")
		assert_almost_eq(bounds.size.y * hero._rest_scale, hero.visual_height)
		assert_almost_eq(bounds.end.y - 128.0 + hero.visual.offset.y, 0.0)
		var idle_texture: Texture2D = hero.visual.texture
		press_action(&"move_left")
		hero.step(0.1, 180.0, 1000.0, 200.0)
		Input.action_release(&"move_left")
		assert_true(hero.visual.flip_h)
		assert_ne(hero.visual.texture, idle_texture)
		hero.cast_feedback()
		assert_eq(hero.animator._animation, &"cast")
		hero.reset()
		assert_eq(hero.animator._animation, &"idle")
		assert_false(hero.animator._locked)
		assert_not_null(hero.visual.material)


func test_all_enemy_ids_select_distinct_libraries_and_pool_state_resets() -> void:
	var enemy: ShadowEnemy = add_scene(
		"res://entities/enemies/shadows/shadow_enemy.tscn") as ShadowEnemy
	var paths: Dictionary[String, bool] = {}
	for entry: Dictionary in CONTENT.enemies:
		enemy.setup(entry, Vector2(50, 0), 1.0)
		var path: String = enemy.animator.library.resource_path
		assert_false(paths.has(path))
		paths[path] = true
		assert_eq(str(enemy.animator.library.get_meta(&"content_id")), str(entry.id))
		assert_eq(enemy.is_boss(), str(entry.id) in ["eye", "witch"])
		enemy.tick(0.1, Vector2(-50, 0), true, false)
		assert_eq(enemy.animator._frame_index, 1)
		assert_true(enemy.sprite.flip_h)
		enemy.root_left = 4.0
		enemy.slow_factor = 0.2
		enemy.on_pool_released()
		assert_almost_eq(enemy.root_left, 0.0)
		assert_almost_eq(enemy.slow_factor, 1.0)
		assert_eq(enemy.animator._frame_index, 0)
		assert_false(enemy.visible)


func test_boss_cooldown_restart_selects_blink_or_cast_without_changing_damage() -> void:
	var enemy: ShadowEnemy = add_scene(
		"res://entities/enemies/shadows/shadow_enemy.tscn") as ShadowEnemy
	for entry: Dictionary in CONTENT.enemies:
		if not bool(entry.get("is_boss", false)):
			continue
		enemy.setup(entry, Vector2.ZERO, 1.0)
		enemy.behavior_left = 6.0
		enemy.tick(0.05, Vector2.ZERO, true, false)
		assert_eq(enemy.animator._animation, &"blink" if str(entry.id) == "eye" else &"cast")
		assert_almost_eq(enemy.hp, float(entry.health))


func test_projectile_reuse_switches_between_animation_and_static_star() -> void:
	var shot: GlimmerShot = add_scene(
		"res://entities/projectiles/glimmer_shot/glimmer_shot.tscn") as GlimmerShot
	for kind: String in ["firefly", "star", "dandelion", "star", "firefly"]:
		shot.setup(Vector2.ZERO, Vector2.RIGHT, 10.0, 100.0, kind)
		shot.tick(0.1, Vector2.ZERO)
		if kind == "star":
			assert_null(shot.animator.library)
			assert_eq(shot.art.frame, 3)
			assert_eq(shot.art.hframes, 4)
		else:
			assert_eq(str(shot.animator.library.get_meta(&"content_id")), kind)
			assert_eq(shot.art.hframes, 1)
			assert_eq(shot.animator._frame_index, 1)
		shot.on_pool_released()
		assert_false(shot.visible)


func test_lamp_animates_only_after_lighting_and_reset_returns_first_frame() -> void:
	var lamp: StreetLamp = add_scene(
		"res://entities/pickups/street_lamp/street_lamp.tscn") as StreetLamp
	lamp.reset()
	lamp.tick(0.2, Vector2(1000, 0))
	assert_eq(lamp.animator._frame_index, 0)
	assert_true(lamp.tick(1.1, Vector2.ZERO))
	lamp.tick(0.1, Vector2.ZERO)
	assert_eq(lamp.animator._frame_index, 1)
	lamp.reset()
	assert_eq(lamp.animator._frame_index, 0)
	assert_false(lamp.glow.visible)
