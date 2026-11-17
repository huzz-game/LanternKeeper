class_name GlimmerShot
extends Node2D

const CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")
## 萤弹、回旋星、蒲公英共用的池化弹体。

const ICONS: Texture2D = preload("res://assets/vfx/ability_icons.png")
const FIREFLY: SpriteFrames = preload("res://entities/projectiles/firefly/animations/frames.tres")
const DANDELION: SpriteFrames = preload(
	"res://entities/projectiles/dandelion/animations/frames.tres")

var direction: Vector2 = Vector2.RIGHT
var damage: float = 10.0
var speed: float = 400.0
var life: float = 0.0
var age: float = 0.0
var kind: String = "firefly"
var hits: Dictionary[int, bool] = {}
var evolved: bool = false
var _history: PackedVector2Array = PackedVector2Array()
var _returning: bool = false

@onready var sprite: Polygon2D = $Sprite
@onready var trail: Line2D = $Trail
@onready var art: Sprite2D = $Art
@onready var animator: SpriteFrameAnimator = $FrameAnimator


func setup(pos: Vector2, dir: Vector2, amount: float, velocity: float, type: String) -> void:
	position = pos
	direction = dir
	damage = amount
	speed = velocity
	kind = type
	life = 1.8 if kind == "star" else 1.0
	age = 0.0
	hits.clear()
	sprite.color = Color(1, 0.82, 0.4) if kind != "dandelion" else Color(0.6, 1, 0.8)
	visible = true
	evolved = false
	_returning = false
	_history.resize(14)
	_history.fill(pos)
	trail.top_level = true
	trail.position = Vector2.ZERO
	trail.rotation = 0.0
	if kind == "star":
		animator.set_library(null)
		art.texture = ICONS
		art.hframes = 4
		art.vframes = 2
		art.frame = 3
		art.offset = Vector2.ZERO
		art.scale = Vector2.ONE * 24.0 / (ICONS.get_width() / 4.0)
	else:
		var frames: SpriteFrames = DANDELION if kind == "dandelion" else FIREFLY
		animator.set_library(frames, &"float" if kind == "dandelion" else &"flutter")
		var bounds: Rect2 = frames.get_meta(&"visual_bounds")
		art.offset = Vector2(128.0, 128.0) - bounds.get_center()
		art.scale = Vector2.ONE * 19.0 / maxf(1.0, bounds.size.y)
	art.rotation = 0.0
	sprite.visible = false


func tick(delta: float, hero_pos: Vector2) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body_tick(delta, hero_pos)
	CPU_PROBE.finish(23, _cpu_started)


func _cpu_body_tick(delta: float, hero_pos: Vector2) -> void:
	age += delta
	life -= delta
	animator.advance(delta)
	if kind == "star" and age > 0.7:
		if not _returning:
			hits.clear()
			_returning = true
		direction = position.direction_to(hero_pos)
	position += direction * speed * delta
	if kind == "star":
		art.rotation += delta * 10.0
	else:
		art.rotation = direction.angle() + PI * 0.5
	for i: int in range(_history.size() - 1):
		_history[i] = _history[i + 1]
	_history[-1] = position
	trail.points = _history
	trail.width = 4.0 if evolved else 2.0


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	visible = false
	hits.clear()
	trail.clear_points()
	animator.reset()
