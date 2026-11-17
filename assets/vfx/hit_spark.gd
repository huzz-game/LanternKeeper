class_name HitSpark
extends Node2D
## 受击/击杀粒子爆裂特效：基于 CPUParticles2D（兼容 gl_compatibility），支持对象池自动回收。

const SPARK_LIFETIME: float = 0.34

var _pool: ObjectPool = null
var _life_left: float = 0.0
var _active: bool = false

@onready var _particles: CPUParticles2D = $BurstParticles


func _ready() -> void:
	set_process(false)


func setup(
		world_pos: Vector2,
		spark_color: Color,
		is_big: bool = false,
		pool: ObjectPool = null
) -> void:
	_pool = pool
	global_position = world_pos
	scale = Vector2.ONE * (1.45 if is_big else 1.0)
	_life_left = SPARK_LIFETIME
	_active = true
	if _particles != null:
		_particles.color = spark_color
		_particles.restart()
		_particles.emitting = true
	set_process(true)


func _process(delta: float) -> void:
	if not _active:
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
	_life_left -= real_dt
	if _life_left <= 0.0:
		_finish()


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	_active = false
	if _particles != null:
		_particles.emitting = false
	set_process(false)


func _finish() -> void:
	_active = false
	if _particles != null:
		_particles.emitting = false
	set_process(false)
	if _pool != null and is_instance_valid(_pool):
		_pool.release(self)
		return
	queue_free()
