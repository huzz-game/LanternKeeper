class_name BloomBurst
extends Node2D
## 池化多模式程序化特效节点：支持冲击波 Shader、蒲公英绽放、暗影消散、灯桩符文、日耀爆燃、
## 弯月斩击、折线折射光棱与多边形圈光净化，零裸几何圆圈。

var age: float = 0.0
var duration: float = 0.55
var radius: float = 100.0
var pool: ObjectPool
var _is_line_fx: bool = false
var _tint: Color = Color.WHITE
var _mode: String = "wave"
var _seed_counter: float = 0.0
var _base_arc_width: float = 16.0
var _base_core_width: float = 3.5
var _core_base_scale: float = 1.0

@onready var wave_sprite: Sprite2D = $WaveSprite
@onready var core_flash: Sprite2D = $CoreFlash
@onready var arc_outer: Line2D = $ArcOuter
@onready var arc_core: Line2D = $ArcCore
@onready var sparks: CPUParticles2D = $Sparks


func setup(pos: Vector2, size: float, tint: Color, source: ObjectPool,
		polygon: PackedVector2Array = PackedVector2Array(), mode: String = "wave",
		arc_angle: float = 0.0, arc_span: float = TAU) -> void:
	position = pos
	pool = source
	age = 0.0
	radius = maxf(24.0, size)
	_tint = tint
	if Settings.reduce_flashing:
		_tint.a *= 0.5
	_mode = mode
	_seed_counter = fmod(_seed_counter + 1.6180339, 37.0)
	modulate = Color.WHITE
	scale = Vector2.ONE
	visible = true

	var wave_mat: ShaderMaterial = wave_sprite.material as ShaderMaterial
	var arc_mat: ShaderMaterial = arc_outer.material as ShaderMaterial

	if polygon.size() == 2:
		# Jagged prismatic lightning bolt between two points + endpoint impact flash.
		_is_line_fx = true
		duration = 0.30
		var jagged: PackedVector2Array = _build_jagged_bolt(polygon[0], polygon[1], 9, 13.0)
		arc_outer.visible = true
		arc_core.visible = true
		arc_outer.points = jagged
		arc_core.points = jagged
		_base_arc_width = 16.0
		_base_core_width = 3.6
		arc_outer.width = _base_arc_width
		arc_core.width = _base_core_width
		arc_core.default_color = Color(
			lerpf(_tint.r, 1.0, 0.55), lerpf(_tint.g, 1.0, 0.55), lerpf(_tint.b, 1.0, 0.55), 0.95)
		if arc_mat != null:
			arc_mat.set_shader_parameter(&"core_color", Color(
				lerpf(_tint.r, 1.0, 0.45), lerpf(_tint.g, 1.0, 0.45), lerpf(_tint.b, 1.0, 0.45), 1.0))
			arc_mat.set_shader_parameter(&"outer_color", Color(_tint.r, _tint.g, _tint.b, 0.95))
			arc_mat.set_shader_parameter(&"flow_speed", 11.0)
			arc_mat.set_shader_parameter(&"intensity", 1.05)
		wave_sprite.visible = true
		wave_sprite.position = polygon[1] - pos
		wave_sprite.scale = Vector2.ONE * (76.0 / 64.0)
		if wave_mat != null:
			wave_mat.set_shader_parameter(&"effect_mode", 6)
			wave_mat.set_shader_parameter(&"progress", 0.0)
			wave_mat.set_shader_parameter(&"primary_color", _tint)
			wave_mat.set_shader_parameter(&"core_color", Color(
				lerpf(_tint.r, 1.0, 0.5), lerpf(_tint.g, 1.0, 0.5), lerpf(_tint.b, 1.0, 0.5), 1.0))
			wave_mat.set_shader_parameter(&"seed_offset", _seed_counter)
		core_flash.visible = true
		core_flash.position = polygon[1] - pos
		_core_base_scale = 0.65
		core_flash.scale = Vector2.ONE * _core_base_scale
		core_flash.modulate = Color(_tint.r, _tint.g, _tint.b, 0.55)
		_emit_sparks(polygon[1] - pos, _tint, 8, 110.0)
	elif polygon.size() >= 3:
		# Closed purification loop: blazing golden flame border + central solar bloom!
		_is_line_fx = true
		duration = 0.68
		var closed: PackedVector2Array = PackedVector2Array()
		var centroid: Vector2 = Vector2.ZERO
		for pt: Vector2 in polygon:
			closed.append(pt)
			centroid += pt
		closed.append(polygon[0])
		centroid /= float(polygon.size())
		var max_dist: float = 64.0
		for pt: Vector2 in polygon:
			max_dist = maxf(max_dist, centroid.distance_to(pt))
		arc_outer.visible = true
		arc_core.visible = true
		arc_outer.points = closed
		arc_core.points = closed
		_base_arc_width = 24.0
		_base_core_width = 5.5
		arc_outer.width = _base_arc_width
		arc_core.width = _base_core_width
		arc_core.default_color = Color(1.0, 0.98, 0.88, 1.0)
		if arc_mat != null:
			arc_mat.set_shader_parameter(&"core_color", Color(1.0, 0.98, 0.86, 1.0))
			arc_mat.set_shader_parameter(&"outer_color", Color(_tint.r, _tint.g, _tint.b, 1.0))
			arc_mat.set_shader_parameter(&"flow_speed", 7.5)
			arc_mat.set_shader_parameter(&"intensity", 1.6)
		wave_sprite.visible = true
		wave_sprite.position = centroid - pos
		wave_sprite.scale = Vector2.ONE * (max_dist * 2.1 / 64.0)
		if wave_mat != null:
			wave_mat.set_shader_parameter(&"effect_mode", 4)
			wave_mat.set_shader_parameter(&"progress", 0.0)
			wave_mat.set_shader_parameter(&"primary_color", Color(_tint.r, _tint.g, _tint.b, 0.95))
			wave_mat.set_shader_parameter(&"core_color", Color(1.0, 0.98, 0.88, 1.0))
			wave_mat.set_shader_parameter(&"seed_offset", _seed_counter)
		core_flash.visible = true
		core_flash.position = centroid - pos
		_core_base_scale = max_dist * 1.4 / 64.0
		core_flash.scale = Vector2.ONE * _core_base_scale
		core_flash.modulate = Color(1.0, 0.95, 0.72, 0.85)
		_emit_sparks(centroid - pos, _tint, 18, minf(240.0, max_dist * 1.2))
	else:
		# Radial / directional shader burst (no bare circles!).
		_is_line_fx = false
		arc_outer.visible = false
		arc_core.visible = false
		wave_sprite.visible = true
		wave_sprite.position = Vector2.ZERO
		wave_sprite.scale = Vector2.ONE * (radius * 2.15 / 64.0)
		var shader_mode: int = 0
		var core_col: Color = Color(1.0, 0.98, 0.88, 1.0)
		match _mode:
			"dandelion":
				shader_mode = 1
				duration = 0.56
				core_col = Color(0.95, 1.0, 0.86, 1.0)
			"dissolve":
				shader_mode = 2
				duration = 0.42
				core_col = Color(1.0, 0.92, 0.72, 1.0)
			"beacon":
				shader_mode = 3
				duration = 0.50
				core_col = Color(1.0, 0.99, 0.88, 1.0)
			"nova", "flare":
				shader_mode = 4
				duration = 0.65
				core_col = Color(1.0, 1.0, 0.92, 1.0)
			"slash":
				shader_mode = 5
				duration = 0.24
				core_col = Color(1.0, 0.99, 0.94, 1.0)
			_:
				shader_mode = 0
				duration = 0.52
		if wave_mat != null:
			wave_mat.set_shader_parameter(&"effect_mode", shader_mode)
			wave_mat.set_shader_parameter(&"progress", 0.0)
			wave_mat.set_shader_parameter(&"primary_color", _tint)
			wave_mat.set_shader_parameter(&"core_color", core_col)
			wave_mat.set_shader_parameter(&"arc_angle", arc_angle)
			wave_mat.set_shader_parameter(&"arc_span", arc_span)
			wave_mat.set_shader_parameter(&"seed_offset", _seed_counter)
		core_flash.visible = _mode != "slash"
		core_flash.position = Vector2.ZERO
		_core_base_scale = clampf(radius * 0.72 / 64.0, 0.42, 2.4)
		core_flash.scale = Vector2.ONE * _core_base_scale
		core_flash.modulate = Color(_tint.r, _tint.g, _tint.b,
			0.48 if _mode in ["nova", "flare", "beacon"] else 0.34)
		var spark_count: int = 18 if _mode in ["nova", "flare"] else (
			10 if _mode in ["dissolve", "slash"] else 14)
		_emit_sparks(Vector2.ZERO, _tint, spark_count, clampf(radius * 1.45, 70.0, 240.0))


func _emit_sparks(local_pos: Vector2, tint: Color, count: int, vel: float) -> void:
	if sparks == null:
		return
	sparks.position = local_pos
	sparks.amount = clampi(count, 6, 22)
	sparks.initial_velocity_min = vel * 0.45
	sparks.initial_velocity_max = vel
	sparks.color = Color(tint.r, tint.g, tint.b, 0.95)
	sparks.restart()
	sparks.emitting = true


func _build_jagged_bolt(a: Vector2, b: Vector2, segments: int, jitter: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var dir: Vector2 = b - a
	var length: float = maxf(1.0, dir.length())
	var ortho: Vector2 = (dir / length).orthogonal()
	var amp: float = minf(jitter, length * 0.14)
	pts.append(a)
	for i: int in range(1, segments):
		var frac: float = float(i) / float(segments)
		var envelope: float = sin(frac * PI)
		var hash_v: float = sin(float(i) * 12.9898 + _seed_counter * 78.233) * 43758.5453
		var offset: float = ((hash_v - floorf(hash_v)) * 2.0 - 1.0) * amp * envelope
		pts.append(a.lerp(b, frac) + ortho * offset)
	pts.append(b)
	return pts


func _process(delta: float) -> void:
	age += delta
	var t: float = clampf(age / maxf(0.05, duration), 0.0, 1.0)
	var wave_mat: ShaderMaterial = wave_sprite.material as ShaderMaterial
	if wave_mat != null:
		wave_mat.set_shader_parameter(&"progress", t)
	if core_flash.visible:
		var flash_t: float = clampf(t * 2.8, 0.0, 1.0)
		core_flash.modulate.a = pow(1.0 - flash_t, 2.0) * (0.24 if Settings.reduce_flashing else 0.42)
		core_flash.scale = Vector2.ONE * _core_base_scale * (0.72 + 0.48 * flash_t)
	if _is_line_fx:
		var fade: float = pow(1.0 - t, 1.5)
		arc_outer.width = lerpf(_base_arc_width, 1.5, t)
		arc_outer.modulate.a = fade
		arc_core.width = lerpf(_base_core_width, 0.4, t)
		arc_core.modulate.a = pow(1.0 - t, 2.0)
	if age >= duration and pool != null:
		pool.release(self)


func on_pool_released() -> void:
	visible = false
	pool = null
	arc_outer.visible = false
	arc_core.visible = false
	arc_outer.clear_points()
	arc_core.clear_points()
	if sparks != null:
		sparks.emitting = false
