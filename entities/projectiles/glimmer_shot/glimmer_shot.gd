class_name GlimmerShot
extends Node2D
## 萤弹、回旋星、星絮、定位桩与敌方暗影弹共用的池化弹体。

const ICONS: Texture2D = preload("res://assets/vfx/ability_icons.png")
const BEACON_ICON: Texture2D = preload("res://assets/vfx/icons/beacon.tres")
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
var enemy_shot: bool = false
var pierce_left: int = 0
var has_target: bool = false
var target_pos: Vector2 = Vector2.ZERO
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
	enemy_shot = type == "shadow_bolt"
	pierce_left = 0
	has_target = false
	target_pos = Vector2.ZERO
	if kind == "star":
		life = 1.8
	elif kind == "shadow_bolt":
		life = 2.4
	elif kind == "beacon":
		life = 0.65
	else:
		life = 1.0
	age = 0.0
	hits.clear()
	visible = true
	evolved = false
	_returning = false
	_history.resize(14)
	_history.fill(pos)
	trail.top_level = true
	trail.position = Vector2.ZERO
	trail.rotation = 0.0
	trail.default_color = Color(0.62, 0.24, 0.96, 0.52) if enemy_shot \
		else Color(1.0, 0.78, 0.4, 0.35)
	if enemy_shot:
		animator.set_library(null)
		art.visible = false
		sprite.visible = true
		sprite.color = Color(0.76, 0.32, 1.0, 1.0)
		sprite.scale = Vector2.ONE * 1.15
	elif kind == "beacon":
		animator.set_library(null)
		art.visible = true
		sprite.visible = false
		art.texture = BEACON_ICON
		art.hframes = 1
		art.vframes = 1
		art.frame = 0
		art.offset = Vector2.ZERO
		art.scale = Vector2.ONE * 28.0 / maxf(1.0, BEACON_ICON.get_width())
	elif kind == "star":
		animator.set_library(null)
		art.visible = true
		sprite.visible = false
		art.texture = ICONS
		art.hframes = 4
		art.vframes = 2
		art.frame = 3
		art.offset = Vector2.ZERO
		art.scale = Vector2.ONE * 24.0 / (ICONS.get_width() / 4.0)
	else:
		art.visible = true
		sprite.visible = false
		var frames: SpriteFrames = DANDELION if kind == "dandelion" else FIREFLY
		animator.set_library(frames, &"float" if kind == "dandelion" else &"flutter")
		var bounds: Rect2 = frames.get_meta(&"visual_bounds")
		art.offset = Vector2(128.0, 128.0) - bounds.get_center()
		art.scale = Vector2.ONE * 19.0 / maxf(1.0, bounds.size.y)
	art.rotation = 0.0


func tick(delta: float, hero_pos: Vector2) -> void:
	age += delta
	life -= delta
	animator.advance(delta)
	if kind == "beacon" and has_target:
		var step: float = speed * delta
		if position.distance_to(target_pos) <= step:
			position = target_pos
			life = 0.0
		else:
			direction = position.direction_to(target_pos)
			position += direction * step
	else:
		if kind == "star" and age > 0.7:
			if not _returning:
				hits.clear()
				_returning = true
			direction = position.direction_to(hero_pos)
		position += direction * speed * delta
	if enemy_shot:
		sprite.rotation += delta * 8.0
	elif kind == "star":
		art.rotation += delta * 10.0
	elif kind != "beacon":
		art.rotation = direction.angle() + PI * 0.5
	for i: int in range(_history.size() - 1):
		_history[i] = _history[i + 1]
	_history[-1] = position
	trail.points = _history
	trail.width = 4.0 if evolved else (3.0 if enemy_shot else 2.0)


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	visible = false
	enemy_shot = false
	pierce_left = 0
	has_target = false
	hits.clear()
	trail.clear_points()
	animator.reset()
