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
var boss_phase: int = 1
var boss_target: Vector2 = Vector2.ZERO
var boss_secondary_target: Vector2 = Vector2.ZERO
var boss_has_secondary: bool = false
var boss_ring_positions: PackedVector2Array = PackedVector2Array()
var boss_ring_kinds: PackedInt32Array = PackedInt32Array()
var _reveal: float = 0.0
var _was_lit: bool = false
var _rest_scale: float = 1.0
var _entry_left: float = 0.0
var _previous_behavior_left: float = 2.0
var _avoidance_direction: Vector2 = Vector2.ZERO
var _avoidance_sign: float = 0.0
var _avoidance_probe_left: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var animator: SpriteFrameAnimator = $FrameAnimator
@onready var mover: WorldMover = $WorldMover
@onready var shadow: Polygon2D = $Shadow


func setup(entry: Dictionary, pos: Vector2, multiplier: float) -> void:
	data = entry
	position = pos
	maximum_hp = float(data.health) * multiplier
	hp = maximum_hp
	alive = true
	age = 0.0
	attack_left = 0.6
	behavior_left = 2.0
	crystal_probe_left = 2.0
	flash_left = 0.0
	root_left = 0.0
	slow_factor = 1.0
	shield_broken = false
	burn_left = 0.0
	_reset_cast_state()
	_reset_boss_cast()
	_reveal = 0.0
	_was_lit = false
	_entry_left = 0.0
	_previous_behavior_left = behavior_left
	knockback = Vector2.ZERO
	_avoidance_direction = Vector2.ZERO
	_avoidance_sign = 0.0
	_avoidance_probe_left = 0.0
	destination = pos
	var frames: SpriteFrames = ANIMATIONS.get(str(data.id), ANIMATIONS["round"]) as SpriteFrames
	animator.set_library(frames, &"move")
	var bounds: Rect2 = frames.get_meta(&"visual_bounds")
	var height_ratio: float = float(frames.get_meta(&"legacy_height_ratio", 1.0))
	_rest_scale = float(data.size) * height_ratio / maxf(1.0, bounds.size.y)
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
	visible = true
	queue_redraw()


static func collision_radius_for(entry: Dictionary) -> float:
	return clampf(float(entry.size) * 0.16, 7.0, 22.0)


func is_boss() -> bool:
	return bool(data.get("is_boss", false))


func tick(delta: float, target: Vector2, lit: bool, slowed_ground: bool,
		dash_speed: float = 420.0) -> void:
	if not alive:
		return
	if behavior_left > _previous_behavior_left + 0.5:
		if str(data.id) == "eye":
			animator.trigger(&"blink")
		elif str(data.id) == "witch":
			animator.trigger(&"cast")
	age += delta
	attack_left -= delta
	behavior_left -= delta
	crystal_probe_left -= delta
	burn_left = maxf(0.0, burn_left - delta)
	_previous_behavior_left = behavior_left
	animator.advance(delta)
	flash_left = maxf(0.0, flash_left - delta)
	root_left = maxf(0.0, root_left - delta)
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
			speed *= 1.35
		if slowed_ground:
			speed *= 0.75
		speed *= slow_factor
		if root_left > 0.0 or cast_windup_left > 0.0:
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
	knockback = knockback.move_toward(Vector2.ZERO, 500.0 * delta)
	sprite.position.y = sin(age * 4.0 + float(get_index())) * 2.0
	sprite.flip_h = target.x < position.x
	var base_tint: Color = Color(1.0, 0.62, 0.42, 1.0) if burn_left > 0.0 \
		else Color(0.76, 0.74, 0.94, 1.0).lerp(Color(1.0, 0.91, 0.83), _reveal)
	sprite.modulate = base_tint
	sprite.set_instance_shader_parameter("edge_light", _reveal)
	var squash: float = sin(age * 8.0) * 0.035 + flash_left * 1.4
	var pop: float = smoothstep(0.0, 0.22, age)
	sprite.scale = Vector2(1.0 + squash, 1.0 - squash) * _rest_scale * pop
	sprite.set_instance_shader_parameter("flash_amount",
		flash_left / 0.09 * (0.18 if Settings.reduce_flashing else 0.85))
	if _entry_left > 0.0 or had_entry:
		queue_redraw()


func _draw() -> void:
	if not alive or _entry_left <= 0.0:
		return
	var top: float = -float(data.get("size", 48.0)) * 0.65
	var tint: Color = Color(1.0, 0.83, 0.38, minf(1.0, _entry_left * 4.0))
	for index: int in range(3):
		var direction: Vector2 = Vector2.from_angle(-PI * 0.5 + (index - 1) * 0.5)
		draw_line(Vector2(0, top) + direction * 5.0,
			Vector2(0, top) + direction * 13.0, tint, 2.5, true)


func hit(amount: float, origin: Vector2) -> bool:
	if not alive:
		return false
	hp -= amount
	flash_left = 0.09
	knockback = origin.direction_to(position) * (30.0 if is_boss() else 95.0)
	if hp <= 0.0:
		alive = false
		return true
	return false


func interrupt_cast() -> void:
	cast_kind = ""
	cast_windup_left = 0.0
	cast_duration = 0.0


func on_pool_acquired() -> void:
	alive = true


func on_pool_released() -> void:
	crystal_probe_left = 0.0
	alive = false
	visible = false
	knockback = Vector2.ZERO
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
	boss_phase = 1
	boss_target = Vector2.ZERO
	boss_secondary_target = Vector2.ZERO
	boss_has_secondary = false
	boss_ring_positions.clear()
	boss_ring_kinds.clear()
