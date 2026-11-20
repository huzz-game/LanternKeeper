class_name HitSpark
extends Node2D
## 受击火花特效：基于专用 FBM 光芒着色器（vfx_hit_spark.gdshader）与 Additive 柔光火星粒子，无裸几何线条。

const SPARK_LIFETIME: float = 0.30
const FLARE_DURATION: float = 0.20
const FLASH_DURATION: float = 0.10

var _pool: ObjectPool = null
var _life_left: float = 0.0
var _age: float = 0.0
var _active: bool = false
var _flash_scale: float = 0.72

@onready var _flare: Sprite2D = $Flare
@onready var _flash: Sprite2D = $Flash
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
	process_mode = Node.PROCESS_MODE_INHERIT
	global_position = world_pos
	scale = Vector2.ONE * (1.28 if is_big else 0.92)
	_life_left = SPARK_LIFETIME
	_age = 0.0
	_active = true
	_flash_scale = 0.92 if is_big else 0.62
	var seed_ang: float = fmod(world_pos.x * 0.13 + world_pos.y * 0.17, TAU)
	var intensity_a: float = 0.45 if Settings.reduce_flashing else 0.95
	if _flare != null:
		_flare.visible = true
		_flare.scale = Vector2.ONE * (1.25 if is_big else 0.95)
		var mat: ShaderMaterial = _flare.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"progress", 0.0)
			mat.set_shader_parameter(&"seed_offset", seed_ang)
			mat.set_shader_parameter(&"primary_color", Color(
				spark_color.r, spark_color.g, spark_color.b, intensity_a))
			mat.set_shader_parameter(&"core_color", Color(1.0, 0.99, 0.92, intensity_a))
	if _flash != null:
		_flash.visible = true
		_flash.scale = Vector2.ONE * _flash_scale
		_flash.modulate = Color(spark_color.r, spark_color.g, spark_color.b,
			0.35 if Settings.reduce_flashing else 0.78)
	if _particles != null:
		_particles.color = spark_color
		_particles.restart()
		_particles.emitting = true
	set_process(true)


func _process(delta: float) -> void:
	if not _active:
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
	_age += real_dt
	_life_left -= real_dt
	if _flare != null and _flare.visible:
		var t: float = clampf(_age / FLARE_DURATION, 0.0, 1.0)
		var mat: ShaderMaterial = _flare.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"progress", t)
		if t >= 1.0:
			_flare.visible = false
	if _flash != null and _flash.visible:
		var ft: float = clampf(_age / FLASH_DURATION, 0.0, 1.0)
		_flash.modulate.a = pow(1.0 - ft, 2.0) * (0.35 if Settings.reduce_flashing else 0.78)
		_flash.scale = Vector2.ONE * _flash_scale * (0.7 + 0.55 * ft)
		if ft >= 1.0:
			_flash.visible = false
	if _life_left <= 0.0:
		_finish()


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	_active = false
	if _flare != null:
		_flare.visible = false
	if _flash != null:
		_flash.visible = false
	if _particles != null:
		_particles.emitting = false
	set_process(false)


func _finish() -> void:
	_active = false
	if _flare != null:
		_flare.visible = false
	if _flash != null:
		_flash.visible = false
	if _particles != null:
		_particles.emitting = false
	set_process(false)
	if _pool != null and is_instance_valid(_pool):
		_pool.release(self)
		return
	queue_free()
