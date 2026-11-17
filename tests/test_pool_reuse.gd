extends "res://tests/test_case.gd"
## A queued release must not disable an object that was reacquired in the same frame.

const BURST: PackedScene = preload("res://assets/vfx/bloom_burst.tscn")


func _pool() -> ObjectPool:
	var result: ObjectPool = ObjectPool.new()
	result.scene = BURST
	result.initial_size = 1
	result.grow = false
	add_child_autofree(result)
	return result


func test_prewarm_then_acquire_keeps_effect_processing() -> void:
	var pool: ObjectPool = _pool()
	var effect: BloomBurst = pool.acquire() as BloomBurst
	effect.setup(Vector2.ZERO, 40.0, Color.WHITE, pool)
	await wait_frames(3)
	assert_eq(effect.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_gt(effect.age, 0.0)
	assert_true(effect.visible)
	assert_eq(pool.in_use_count(), 1)


func test_release_then_reacquire_in_same_frame_uses_latest_state() -> void:
	var pool: ObjectPool = _pool()
	var first: BloomBurst = pool.acquire() as BloomBurst
	first.setup(Vector2.ZERO, 40.0, Color.WHITE, pool)
	await wait_frames(2)
	pool.release_all()
	var next: BloomBurst = pool.acquire() as BloomBurst
	next.setup(Vector2(50.0, 0.0), 50.0, Color.GOLD, pool)
	assert_eq(first, next)
	await wait_frames(3)
	assert_eq(next.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_gt(next.age, 0.0)
	assert_true(next.visible)
	assert_eq(pool.free_count(), 0)
	pool.release(next)
	await wait_frames(2)
	assert_eq(next.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_false(next.visible)
	assert_eq(pool.free_count(), 1)
