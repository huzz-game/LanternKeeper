class_name ShadowEnemy
extends Node2D
## 对象池影团。行为与伤害由世界协调，节点只维护自身状态。

const ANIMATIONS: Dictionary[String, SpriteFrames] = {
	"round": preload("res://entities/enemies/shadow/animations/frames.tres"),
	"bat": preload("res://entities/enemies/bat/animations/frames.tres"),
	"moth": preload("res://entities/enemies/moth/animations/frames.tres"),
	"worm": preload("res://entities/enemies/worm/animations/frames.tres"),
	"mist": preload("res://entities/enemies/mist/animations/frames.tres"),
	"elite": preload("res://entities/enemies/elite/animations/frames.tres"),
	"eye": preload("res://entities/enemies/eye/animations/frames.tres"),
	"witch": preload("res://entities/enemies/witch/animations/frames.tres"),
	"shield": preload("res://entities/enemies/shield/animations/frames.tres"),
	"scissors": preload("res://entities/enemies/scissors/animations/frames.tres"),
}

# 256×256 精灵空间下的精确施法/蓄力锚点像素坐标（自动按 offset/scale/flip_h 换算）
const CAST_ANCHOR_PX: Dictionary[String, Vector2] = {
	"eye": Vector2(124.1, 142.9),      # 夜魇·大眼睛：正瞳孔中心
	"witch": Vector2(219.8, 59.4),     # 夜魇·织雾婆：星月织雾法杖星晶尖端
	"mist": Vector2(128.0, 140.0),
	"elite": Vector2(198.0, 148.0),    # 熄灯精：灭烛钟
	"shield": Vector2(128.0, 136.0),
	"scissors": Vector2(204.0, 142.0), # 剪影匠：铜剪刃口
}

var data: Dictionary = {}
var hp: float = 20.0
var maximum_hp: float = 20.0
var alive: bool = false
var age: float = 0.0
var attack_left: float = 0.0
var behavior_left: float = 0.0
var crystal_probe_left: float = 0.0
var flash_left: float = 0.0
var knockback: Vector2 = Vector2.ZERO
var destination: Vector2 = Vector2.ZERO
var root_left: float = 0.0
var slow_factor: float = 1.0
var shield_broken: bool = false
var burn_left: float = 0.0
var cast_kind: String = ""
var cast_windup_left: float = 0.0
var cast_duration: float = 0.0
var cast_target: Vector2 = Vector2.ZERO
var dash_left: float = 0.0
var dash_just_started: bool = false
var dash_dir: Vector2 = Vector2.RIGHT
var boss_windup_left: float = 0.0
var boss_harass_left: float = 0.0
var boss_phase: int = 1
var boss_target: Vector2 = Vector2.ZERO
var boss_secondary_target: Vector2 = Vector2.ZERO
var boss_has_secondary: bool = false
var boss_ring_positions: PackedVector2Array = PackedVector2Array()
var boss_ring_kinds: PackedInt32Array = PackedInt32Array()
var _reveal: float = 0.0
var _was_lit: bool = false
var _rest_scale: float = 1.0
var _visual_height: float = 48.0
var _hurtbox_radius: float = 20.0
var _block_tag_cd: float = 0.0
var _entry_left: float = 0.0
var _previous_behavior_left: float = 2.0
var _avoidance_direction: Vector2 = Vector2.ZERO
var _avoidance_sign: float = 0.0
var _avoidance_probe_left: float = 0.0
var _hit_stun_left: float = 0.0
var _hit_tilt: float = 0.0
var _display_hp: float = 20.0
var _hp_bar_left: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var animator: SpriteFrameAnimator = $FrameAnimator
@onready var mover: WorldMover = $WorldMover
@onready var shadow: Polygon2D = $Shadow
@onready var charge_halo: Sprite2D = $ChargeHalo


func setup(entry: Dictionary, pos: Vector2, multiplier: float) -> void:
	data = entry
	position = pos
	maximum_hp = float(data.health) * multiplier
	hp = maximum_hp
	_display_hp = maximum_hp
	_hp_bar_left = 0.0
	_hit_stun_left = 0.0
	_hit_tilt = 0.0
	alive = true
	age = 0.0
	attack_left = 0.55
	behavior_left = 0.85 if (is_boss() or is_elite()) else 1.2
	crystal_probe_left = 2.0
	flash_left = 0.0
	root_left = 0.0
	slow_factor = 1.0
	shield_broken = false
	burn_left = 0.0
	_reset_cast_state()
	_reset_boss_cast()
	boss_harass_left = 1.6 if is_boss() else 0.0
	_reveal = 0.0
	_was_lit = false
	_entry_left = 0.0
	_previous_behavior_left = behavior_left
	knockback = Vector2.ZERO
	_hit_stun_left = 0.0
	_hit_tilt = 0.0
	_hp_bar_left = 0.0
	_avoidance_direction = Vector2.ZERO
	_avoidance_sign = 0.0
	_avoidance_probe_left = 0.0
	destination = pos
	var frames: SpriteFrames = ANIMATIONS.get(str(data.id), ANIMATIONS["round"]) as SpriteFrames
	animator.set_library(frames, &"move")
	var bounds: Rect2 = frames.get_meta(&"visual_bounds")
	var height_ratio: float = float(frames.get_meta(&"legacy_height_ratio", 1.0))
	_rest_scale = float(data.size) * height_ratio / maxf(1.0, bounds.size.y)
	_visual_height = maxf(28.0, bounds.size.y * _rest_scale)
	_hurtbox_radius = clampf(bounds.size.x * _rest_scale * 0.42, 16.0, 68.0)
	_block_tag_cd = 0.0
	sprite.offset = Vector2(128.0 - bounds.get_center().x, 128.0 - bounds.end.y)
	sprite.position = Vector2.ZERO
	sprite.flip_h = false
	mover.set_radius(collision_radius_for(data))
	shadow.scale = Vector2.ONE * float(data.size) / 48.0
	sprite.scale = Vector2.ONE * _rest_scale
	sprite.rotation = 0.0
	sprite.modulate = Color(0.42, 0.38, 0.65, 0.9)
	sprite.set_instance_shader_parameter("flash_amount", 0.0)
	sprite.set_instance_shader_parameter("edge_light", 0.0)
	if charge_halo != null:
		charge_halo.visible = false
	visible = true
	queue_redraw()


func play_cast(duration: float = 0.0) -> void:
	if animator == null or animator.library == null or not animator.library.has_animation(&"cast"):
		return
	var scale_v: float = 1.0
	if duration > 0.05:
		var count: int = animator.library.get_frame_count(&"cast")
		var base_fps: float = maxf(1.0, animator.library.get_animation_speed(&"cast"))
		var base_dur: float = float(count) / base_fps
		scale_v = clampf(base_dur / duration, 0.55, 2.2)
	animator.trigger(&"cast", scale_v)


func get_cast_anchor_local() -> Vector2:
	if sprite == null:
		return Vector2(0.0, -float(data.get("size", 80.0)) * 0.5)
	var eid: String = str(data.get("id", "round"))
	var px: Vector2 = CAST_ANCHOR_PX.get(eid, Vector2(128.0, 128.0)) as Vector2
	var local_px: Vector2 = Vector2(px.x - 128.0, px.y - 128.0) + sprite.offset
	if sprite.flip_h:
		local_px.x = -local_px.x
	return sprite.position + local_px * sprite.scale


func get_cast_anchor_world() -> Vector2:
	return position + get_cast_anchor_local()


func get_hurtbox_center_world() -> Vector2:
	return position + Vector2(0.0, -_visual_height * 0.44)


func get_hurtbox_radius() -> float:
	return _hurtbox_radius


func is_hit_by_circle(point: Vector2, extra_radius: float) -> bool:
	var seg_a: Vector2 = position + Vector2(0.0, -minf(10.0, _visual_height * 0.2))
	var seg_b: Vector2 = position + Vector2(0.0, -maxf(14.0, _visual_height - 14.0))
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, seg_a, seg_b)
	var total_r: float = _hurtbox_radius + extra_radius
	return point.distance_squared_to(closest) <= total_r * total_r


func block_feedback(origin: Vector2) -> bool:
	flash_left = maxf(flash_left, 0.09)
	var kb_dir: Vector2 = origin.direction_to(position) \
		if position.distance_squared_to(origin) > 0.1 else Vector2.RIGHT
	var side: float = signf(kb_dir.x)
	_hit_tilt = (side if not is_zero_approx(side) else 1.0) * 0.10
	if sprite != null:
		sprite.rotation = _hit_tilt
		sprite.scale = Vector2(1.12, 0.88) * _rest_scale
		sprite.set_instance_shader_parameter("flash_amount",
			0.18 if Settings.reduce_flashing else 0.72)
	var show_tag: bool = _block_tag_cd <= 0.0
	if show_tag:
		_block_tag_cd = 0.28
	return show_tag


func set_charge_halo(active: bool, progress: float = 0.0, radius_px: float = 195.0,
		ring_col: Color = Color(0.92, 0.28, 1.0, 1.0),
		core_col: Color = Color(1.0, 0.94, 0.72, 1.0),
		halo_mode: int = 0) -> void:
	if charge_halo == null:
		return
	charge_halo.visible = active
	if not active:
		return
	charge_halo.position = get_cast_anchor_local()
	var quad_scale: float = (radius_px * 2.0) / 64.0
	charge_halo.scale = Vector2.ONE * quad_scale
	var mat: ShaderMaterial = charge_halo.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"halo_mode", halo_mode)
		mat.set_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
		mat.set_shader_parameter(&"ring_color", ring_col)
		mat.set_shader_parameter(&"core_color", core_col)
		mat.set_shader_parameter(&"intensity", 0.65 if Settings.reduce_flashing else 1.2)


static func collision_radius_for(entry: Dictionary) -> float:
	return clampf(float(entry.size) * 0.16, 7.0, 22.0)


func is_boss() -> bool:
	return bool(data.get("is_boss", false))


func is_elite() -> bool:
	return str(data.get("id", "")) in ["elite", "shield", "scissors"]


func separation_radius() -> float:
	return clampf(float(data.get("size", 48.0)) * 0.34, 14.0, 46.0)


func separation_mass() -> float:
	if is_boss():
		return 25.0
	if is_elite():
		return 4.0
	if str(data.get("id", "")) == "mist":
		return 2.2
	return 1.0


func tick(delta: float, target: Vector2, lit: bool, slowed_ground: bool,
		dash_speed: float = 420.0) -> void:
	if not alive:
		return
	if behavior_left > _previous_behavior_left + 0.5:
		if str(data.id) == "eye" and boss_windup_left <= 0.0:
			animator.trigger(&"blink")
	age += delta
	attack_left -= delta
	behavior_left -= delta
	crystal_probe_left -= delta
	burn_left = maxf(0.0, burn_left - delta)
	_previous_behavior_left = behavior_left
	animator.advance(delta)
	flash_left = maxf(0.0, flash_left - delta)
	_block_tag_cd = maxf(0.0, _block_tag_cd - delta)
	root_left = maxf(0.0, root_left - delta)
	_hit_stun_left = maxf(0.0, _hit_stun_left - delta)
	_hit_tilt = move_toward(_hit_tilt, 0.0, 2.2 * delta)
	var had_bar: bool = _hp_bar_left > 0.0
	_hp_bar_left = maxf(0.0, _hp_bar_left - delta)
	_display_hp = move_toward(_display_hp, hp, maximum_hp * 1.45 * delta)
	var had_entry: bool = _entry_left > 0.0
	_entry_left = maxf(0.0, _entry_left - delta)
	if lit and not _was_lit:
		_entry_left = 0.55
	if lit and not _was_lit and str(data.get("id", "")) == "bat":
		root_left = maxf(root_left, 0.35)
	_was_lit = lit
	_reveal = move_toward(_reveal, 1.0 if lit else 0.0, delta * 5.0)
	var motion_vec: Vector2 = Vector2.ZERO
	if dash_just_started:
		dash_just_started = false
		motion_vec = knockback * delta
	elif dash_left > 0.0:
		var dash_step: float = minf(delta, dash_left)
		dash_left = maxf(0.0, dash_left - delta)
		motion_vec = dash_dir * dash_speed * dash_step + knockback * delta
		if dash_left <= 0.0:
			root_left = maxf(root_left, 0.35)
	else:
		var speed: float = float(data.get("speed", 60.0))
		if str(data.get("id", "")) == "bat" and not lit:
			speed *= 1.18
		if slowed_ground:
			speed *= 0.75
		speed *= slow_factor
		if root_left > 0.0 or cast_windup_left > 0.0 or _hit_stun_left > 0.0:
			speed = 0.0
		var direction: Vector2 = position.direction_to(target)
		_avoidance_probe_left -= delta
		if _avoidance_direction != Vector2.ZERO:
			if _avoidance_probe_left <= 0.0:
				_avoidance_probe_left = 0.2
				var diameter: float = (mover.footprint.shape as CircleShape2D).radius * 2.0
				var distance: float = minf(position.distance_to(target), maxf(speed * 0.2, diameter))
				if mover.can_reach(global_position + direction * distance):
					_avoidance_direction = Vector2.ZERO
			if _avoidance_direction != Vector2.ZERO:
				direction = _avoidance_direction
		motion_vec = direction * speed * delta + knockback * delta
		if mover.blocked and speed > 0.0:
			var tangent: Vector2 = mover.wall_normal.orthogonal()
			if _avoidance_sign == 0.0:
				var alignment: float = tangent.dot(position.direction_to(target))
				_avoidance_sign = signf(alignment) if absf(alignment) > 0.05 \
					else (1.0 if get_index() % 2 == 0 else -1.0)
			_avoidance_direction = (tangent * _avoidance_sign + mover.wall_normal * 0.12).normalized()
	position += mover.resolve_motion(motion_vec)
	knockback = knockback.move_toward(Vector2.ZERO, 420.0 * delta)
	sprite.position.y = sin(age * 4.0 + float(get_index())) * 2.0
	sprite.flip_h = target.x < position.x
	sprite.rotation = _hit_tilt
	var base_tint: Color = Color(1.0, 0.62, 0.42, 1.0) if burn_left > 0.0 \
		else Color(0.76, 0.74, 0.94, 1.0).lerp(Color(1.0, 0.91, 0.83), _reveal)
	sprite.modulate = base_tint
	sprite.set_instance_shader_parameter("edge_light", _reveal)
	var flash_norm: float = clampf(flash_left / 0.12, 0.0, 1.0)
	var squash: float = sin(age * 8.0) * 0.035 + flash_norm * 0.26
	var pop: float = smoothstep(0.0, 0.22, age)
	sprite.scale = Vector2(1.0 + squash, 1.0 - squash) * _rest_scale * pop
	sprite.set_instance_shader_parameter("flash_amount",
		flash_norm * (0.24 if Settings.reduce_flashing else 0.95))
	if _entry_left > 0.0 or had_entry or _hp_bar_left > 0.0 or had_bar:
		queue_redraw()


func _draw() -> void:
	if not alive:
		return
	var top: float = -float(data.get("size", 48.0)) * 0.65
	if _entry_left > 0.0:
		var tint: Color = Color(1.0, 0.83, 0.38, minf(1.0, _entry_left * 4.0))
		for index: int in range(3):
			var direction: Vector2 = Vector2.from_angle(-PI * 0.5 + (index - 1) * 0.5)
			draw_line(Vector2(0, top) + direction * 5.0,
				Vector2(0, top) + direction * 13.0, tint, 2.5, true)
	if not is_boss() and hp < maximum_hp and _hp_bar_left > 0.0:
		var is_elite_unit: bool = str(data.get("id", "")) in ["elite", "shield", "scissors"]
		var bw: float = 48.0 if is_elite_unit else 34.0
		var bh: float = 5.0 if is_elite_unit else 4.0
		var bar_pos: Vector2 = Vector2(-bw * 0.5, top - (26.0 if is_elite_unit else 14.0))
		var bar_alpha: float = clampf(_hp_bar_left / 0.35, 0.0, 1.0)
		var hp_ratio: float = clampf(hp / maxf(1.0, maximum_hp), 0.0, 1.0)
		var trail_ratio: float = clampf(_display_hp / maxf(1.0, maximum_hp), hp_ratio, 1.0)
		draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bw + 2.0, bh + 2.0)),
			Color(0.06, 0.03, 0.08, 0.82 * bar_alpha))
		if trail_ratio > hp_ratio + 0.005:
			draw_rect(Rect2(bar_pos, Vector2(bw * trail_ratio, bh)),
				Color(1.0, 0.94, 0.82, 0.9 * bar_alpha))
		draw_rect(Rect2(bar_pos, Vector2(bw * hp_ratio, bh)),
			Color(0.98, 0.34, 0.32, 0.96 * bar_alpha))


func hit(amount: float, origin: Vector2, heavy: bool = false,
		knockback_force: float = 0.0) -> bool:
	if not alive:
		return false
	hp -= amount
	flash_left = 0.14 if heavy else 0.11
	_hp_bar_left = 2.2
	var kb_dir: Vector2 = origin.direction_to(position) \
		if position.distance_squared_to(origin) > 0.1 else Vector2.RIGHT
	if knockback_force > 0.0 and not is_boss():
		var resist: float = 0.55 if is_elite() else 1.0
		knockback = kb_dir * (knockback_force * resist)
		if not is_elite():
			_hit_stun_left = maxf(_hit_stun_left, 0.08 if heavy else 0.05)
	var side: float = signf(kb_dir.x)
	if is_zero_approx(side):
		side = 1.0
	_hit_tilt = side * (0.28 if heavy else 0.19)
	if sprite != null:
		sprite.rotation = _hit_tilt
		var snap_sq: float = 0.30 if heavy else 0.22
		sprite.scale = Vector2(1.0 + snap_sq, 1.0 - snap_sq) * _rest_scale
		sprite.set_instance_shader_parameter("flash_amount",
			0.24 if Settings.reduce_flashing else 1.0)
	queue_redraw()
	if hp <= 0.0:
		alive = false
		return true
	return false


func interrupt_cast() -> void:
	cast_kind = ""
	cast_windup_left = 0.0
	cast_duration = 0.0
	set_charge_halo(false)


func on_pool_acquired() -> void:
	alive = true


func on_pool_released() -> void:
	crystal_probe_left = 0.0
	alive = false
	visible = false
	set_charge_halo(false)
	knockback = Vector2.ZERO
	_hit_stun_left = 0.0
	_hit_tilt = 0.0
	_hp_bar_left = 0.0
	_avoidance_direction = Vector2.ZERO
	_avoidance_sign = 0.0
	_avoidance_probe_left = 0.0
	root_left = 0.0
	slow_factor = 1.0
	shield_broken = false
	burn_left = 0.0
	_reset_cast_state()
	_reset_boss_cast()
	animator.reset()


func _reset_cast_state() -> void:
	cast_kind = ""
	cast_windup_left = 0.0
	cast_duration = 0.0
	cast_target = Vector2.ZERO
	dash_left = 0.0
	dash_just_started = false
	dash_dir = Vector2.RIGHT


func _reset_boss_cast() -> void:
	boss_windup_left = 0.0
	boss_harass_left = 0.0
	boss_phase = 1
	boss_target = Vector2.ZERO
	boss_secondary_target = Vector2.ZERO
	boss_has_secondary = false
	boss_ring_positions.clear()
	boss_ring_kinds.clear()
