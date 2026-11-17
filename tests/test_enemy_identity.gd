extends "res://tests/test_case.gd"
## Changing an enemy's artwork must never change its combat identity.

const CONTENT: NightContent = preload("res://core/data/night_content.tres")


func test_all_enemy_identities_are_independent_of_sprite_frame() -> void:
	var enemy: ShadowEnemy = add_scene("res://entities/enemies/shadows/shadow_enemy.tscn") \
		as ShadowEnemy
	assert_eq(CONTENT.enemies.size(), 10)
	for entry: Dictionary in CONTENT.enemies:
		enemy.data = entry.duplicate(true)
		var expected: bool = str(entry.id) in ["eye", "witch"]
		assert_eq(enemy.is_boss(), expected, str(entry.id))
		enemy.data["frame"] = 999
		assert_eq(enemy.is_boss(), expected, str(entry.id) + " after artwork replacement")
		enemy.data["frame"] = 0
		assert_eq(enemy.is_boss(), expected, str(entry.id) + " on first atlas frame")
		enemy.data.erase("frame")
		assert_eq(enemy.is_boss(), expected, str(entry.id) + " without atlas")
	enemy.data = {}
	assert_false(enemy.is_boss())
