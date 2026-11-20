class_name EnemyDeathFx
extends Node2D
## 怪物逐帧消亡动画节点（对象池复用）：直接播放 PixelLab 生成的真逐帧 SpriteFrames 死亡动画，按小怪/精英/Boss 分级演出。

const VOLATILE_FUSE: float = 0.22

var _pool: ObjectPool = null
var _active: bool = false
var _age: float = 0.0
var _duration: float = 0.48
var _anim_duration: float = 0.44
var _enemy_id: String = "round"
var _frames: SpriteFrames = null
var _frame_count: int = 0
var _base_offset: Vector2 = Vector2.ZERO
var _is_boss: bool = false
var _climax_emitted: bool = false
var _fade_tail: bool = false

@onready var _puddle: Sprite2D = $Puddle
@onready var _body: Sprite2D = $BodySprite
@onready var _particles: CPUParticles2D = $Particles


func _ready() -> void:
	set_process(false)


func setup(
		enemy_id: String,
		world_pos: Vector2,
		sprite_tex: Texture2D,
		sprite_offset: Vector2,
		rest_scale: float,
		flip_h: bool,
		_hit_dir: Vector2,
		pool: ObjectPool
) -> void:
	_pool = pool
	_enemy_id = enemy_id
	_is_boss = enemy_id in ["eye", "witch"]
	process_mode = Node.PROCESS_MODE_INHERIT
	global_position = world_pos
	z_index = 12 if _is_boss else 6
	visible = true
	_active = true
	_age = 0.0
	_climax_emitted = false
	_base_offset = sprite_offset
	_puddle.visible = false
	_body.visible = true
	_body.position = Vector2.ZERO
	_body.offset = sprite_offset
	_body.scale = Vector2.ONE * rest_scale
	_body.rotation = 0.0
	_body.flip_h = flip_h
	_body.modulate = Color.WHITE

	_frames = ShadowEnemy.ANIMATIONS.get(enemy_id, ShadowEnemy.ANIMATIONS["round"]) as SpriteFrames
	_frame_count = _frames.get_frame_count(&"death") \
		if _frames != null and _frames.has_animation(&"death") else 0
	if _frame_count > 0:
		var fps: float = maxf(1.0, _frames.get_animation_speed(&"death"))
		_anim_duration = float(_frame_count) / fps
		_body.texture = _frames.get_frame_texture(&"death", 0)
	else:
		_anim_duration = 0.45
		_body.texture = sprite_tex

	_fade_tail = enemy_id in ["shield", "elite", "scissors"]
	_duration = _anim_duration + (0.28 if _fade_tail else 0.06)

	if enemy_id == "round":
		# 团团融化后留下一小滩柔和渐隐的墨渍
		_duration = maxf(_anim_duration, 0.95)
		var seed_v: float = fmod(absf(world_pos.x * 0.17 + world_pos.y * 0.23), 31.0)
		_puddle.visible = true
		_puddle.position = Vector2(0.0, 2.0)
		_puddle.scale = Vector2.ONE * 0.88
		var p_mat: ShaderMaterial = _puddle.material as ShaderMaterial
		if p_mat != null:
			p_mat.set_shader_parameter(&"progress", 0.0)
			p_mat.set_shader_parameter(&"seed_offset", seed_v)
			p_mat.set_shader_parameter(&"puddle_color", Color(0.16, 0.08, 0.28, 0.72))
			p_mat.set_shader_parameter(&"rim_color", Color(0.56, 0.32, 0.86, 0.62))

	if _particles != null:
		_particles.emitting = false
	set_process(true)


func _emit_particles(col: Color, amount: int, speed: float, grav_y: float) -> void:
	if _particles == null:
		return
	_particles.color = col
	_particles.amount = amount
	_particles.initial_velocity_min = speed * 0.45
	_particles.initial_velocity_max = speed * 1.15
	_particles.gravity = Vector2(0.0, grav_y)
	_particles.restart()
	_particles.emitting = true


func _process(delta: float) -> void:
	if not _active:
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
	_age += real_dt

	if _frame_count > 0:
		var anim_t: float = clampf(_age / maxf(0.05, _anim_duration), 0.0, 1.0)
		var idx: int = mini(_frame_count - 1, int(floor(anim_t * float(_frame_count))))
		_body.texture = _frames.get_frame_texture(&"death", idx)
		if _age >= _anim_duration and not _fade_tail:
			_body.visible = false
		elif _fade_tail and _age >= _anim_duration * 0.82:
			var fade_span: float = maxf(0.05, _duration - _anim_duration * 0.82)
			_body.modulate.a = clampf(1.0 - (_age - _anim_duration * 0.82) / fade_span, 0.0, 1.0)

	# Boss 前置闭眼挣扎期微幅高频震颤 + 高潮爆裂期释放金色光尘
	if _is_boss:
		var boss_t: float = clampf(_age / maxf(0.1, _anim_duration), 0.0, 1.0)
		if boss_t < 0.48:
			var amp: float = lerpf(1.8, 5.5, boss_t / 0.48)
			_body.position = Vector2(sin(_age * 72.0) * amp, cos(_age * 61.0) * amp * 0.6)
		else:
			_body.position = Vector2.ZERO
			if not _climax_emitted:
				_climax_emitted = true
				_emit_particles(Color(1.0, 0.90, 0.52, 0.95), 24, 185.0, -75.0)
	elif _enemy_id == "moth" and not _climax_emitted and _age >= VOLATILE_FUSE:
		_climax_emitted = true
		_emit_particles(Color(1.0, 0.62, 0.22, 0.95), 14, 145.0, -35.0)

	if _puddle.visible:
		var puddle_t: float = clampf((_age - _anim_duration * 0.35) / maxf(0.1, _duration - _anim_duration * 0.35), 0.0, 1.0)
		var p_mat: ShaderMaterial = _puddle.material as ShaderMaterial
		if p_mat != null:
			p_mat.set_shader_parameter(&"progress", puddle_t)

	if _age >= _duration:
		_finish()


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	_active = false
	_frames = null
	_frame_count = 0
	_puddle.visible = false
	_body.visible = false
	_body.position = Vector2.ZERO
	_body.modulate = Color.WHITE
	if _particles != null:
		_particles.emitting = false
	set_process(false)


func _finish() -> void:
	on_pool_released()
	if _pool != null and is_instance_valid(_pool):
		_pool.release(self)
		return
	queue_free()
