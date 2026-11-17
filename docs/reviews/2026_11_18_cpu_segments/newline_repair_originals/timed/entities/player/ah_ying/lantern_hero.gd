class_name LanternHero
extends Node2D

const CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")
## 只负责移动与表现。生命、资源和构筑由单局模型持有。

const ANIMATIONS: Dictionary[String, SpriteFrames] = {
	"ah_ying": preload("res://entities/player/ah_ying/animations/frames.tres"),
	"hua_ling": preload("res://entities/player/hua_ling/animations/frames.tres"),
	"xing_chuan": preload("res://entities/player/xing_chuan/animations/frames.tres"),
	"tong_hu": preload("res://entities/player/tong_hu/animations/frames.tres"),
}

@export var visual_height: float = 130.0

var facing: Vector2 = Vector2.RIGHT
var _phase: float = 0.0
var _hurt_left: float = 0.0
var _cast_left: float = 0.0
var _rest_scale: float = 0.065
var _light_radius: float = 200.0

@onready var visual: Sprite2D = $Visuals/Sprite2D
@onready var aura: Sprite2D = $Aura
@onready var camera: Camera2D = $Camera2D
@onready var animator: SpriteFrameAnimator = $FrameAnimator
@onready var mover: WorldMover = $WorldMover


func _ready() -> void:
	apply_character("ah_ying")


func step(delta: float, speed: float, bounds: float, radius: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body_step(delta, speed, bounds, radius)
	CPU_PROBE.finish(24, _cpu_started)


func _cpu_body_step(delta: float, speed: float, bounds: float, radius: float) -> void:
	var direction: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if direction.length_squared() > 0.01:
		facing = direction
	move_in_world(direction * speed * delta, bounds)
	_phase += delta * (11.0 if direction.length_squared() > 0.01 else 2.5)
	animator.set_locomotion(&"walk" if direction.length_squared() > 0.01 else &"idle")
	animator.advance(delta)
	visual.position.y = -absf(sin(_phase)) * 1.5
	visual.rotation = lerpf(visual.rotation, direction.x * 0.08, minf(1.0, delta * 10.0))
	if absf(direction.x) > 0.05:
		visual.flip_h = direction.x < 0.0
	_light_radius = lerpf(_light_radius, radius, 1.0 - exp(-delta * 10.0))
	aura.scale = Vector2.ONE * _light_radius / 225.0
	(aura.material as ShaderMaterial).set_shader_parameter("pulse", _phase)
	_hurt_left = maxf(0.0, _hurt_left - delta)
	_cast_left = maxf(0.0, _cast_left - delta)
	var hop: float = sin(_phase * 2.0) * 0.025 if direction.length_squared() > 0.01 else 0.0
	var cast: float = sin(_cast_left * PI / 0.3) * 0.14
	visual.scale = Vector2(1.0 + hop + cast, 1.0 - hop - cast) * _rest_scale
	var flash: float = minf(1.0, _hurt_left * 3.0) if _hurt_left > 0.55 else 0.0
	(visual.material as ShaderMaterial).set_shader_parameter("flash_amount",
		flash * (0.18 if Settings.reduce_flashing else 0.8))
	visual.modulate.a = 0.75 if _hurt_left > 0.0 else 1.0


func cast_feedback() -> void:
	_cast_left = 0.3
	animator.trigger(&"cast")


func move_in_world(motion: Vector2, bounds: float = 990.0) -> void:
	var bounded: Vector2 = (position + motion).clamp(-Vector2.ONE * bounds,
		Vector2.ONE * bounds) - position
	position += mover.resolve_motion(bounded)
	mover.force_update_transform()


func hurt_feedback() -> void:
	_hurt_left = 0.7


func apply_character(id: String) -> void:
	var frames: SpriteFrames = ANIMATIONS.get(id, ANIMATIONS["ah_ying"]) as SpriteFrames
	animator.set_library(frames)
	var bounds: Rect2 = frames.get_meta(&"visual_bounds")
	_rest_scale = visual_height / maxf(1.0, bounds.size.y)
	visual.offset = Vector2(128.0 - bounds.get_center().x, 128.0 - bounds.end.y)
	visual.position = Vector2.ZERO
	visual.scale = Vector2.ONE * _rest_scale


func reset() -> void:
	position = Vector2.ZERO
	facing = Vector2.RIGHT
	_hurt_left = 0.0
	_cast_left = 0.0
	_light_radius = 200.0
	_phase = 0.0
	animator.set_locomotion(&"idle")
	animator.reset()
	visual.position = Vector2.ZERO
	visual.rotation = 0.0
	visual.scale = Vector2.ONE * _rest_scale
	(visual.material as ShaderMaterial).set_shader_parameter("flash_amount", 0.0)
	visual.modulate = Color.WHITE
	visual.flip_h = false
	camera.reset_smoothing()
