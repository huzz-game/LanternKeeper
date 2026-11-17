extends "res://tests/test_case.gd"
## Verify playback switching and pooled reuse without replacing the existing Sprite2D.


func test_one_shot_returns_to_latest_locomotion_and_preserves_mirror() -> void:
	var sprite: Sprite2D = add_scene(
		"res://components/sprite_frame_animator/preview.tscn") as Sprite2D
	var animator: SpriteFrameAnimator = sprite.get_node("Animator") as SpriteFrameAnimator
	sprite.flip_h = true
	assert_true(animator.trigger(&"cast"))
	animator.set_locomotion(&"walk")
	animator.advance(1.0)
	assert_eq(sprite.texture, animator.library.get_frame_texture(&"walk", 0))
	assert_true(sprite.flip_h)
	animator.advance(0.09)
	assert_eq(sprite.texture, animator.library.get_frame_texture(&"walk", 1))
	animator.reset()
	assert_eq(sprite.texture, animator.library.get_frame_texture(&"walk", 0))
	assert_false(animator.trigger(&"missing_clip"))


func test_single_frame_one_shot_unlocks_and_zero_delta_does_not_advance() -> void:
	var sprite: Sprite2D = add_scene(
		"res://components/sprite_frame_animator/preview.tscn") as Sprite2D
	var animator: SpriteFrameAnimator = sprite.get_node("Animator") as SpriteFrameAnimator
	var frames: SpriteFrames = animator.library.duplicate() as SpriteFrames
	frames.add_animation(&"single")
	frames.set_animation_speed(&"single", 10.0)
	frames.set_animation_loop(&"single", false)
	frames.add_frame(&"single", frames.get_frame_texture(&"cast", 0))
	animator.set_library(frames)
	assert_true(animator.trigger(&"single"))
	animator.set_locomotion(&"walk")
	animator.advance(0.0)
	assert_eq(sprite.texture, frames.get_frame_texture(&"single", 0))
	animator.advance(0.11)
	assert_eq(sprite.texture, frames.get_frame_texture(&"walk", 0))
