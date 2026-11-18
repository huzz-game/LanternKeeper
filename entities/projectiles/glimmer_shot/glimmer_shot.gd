class_name GlimmerShot
extends Node2D
## 友方灯术弹体与敌方二级弹幕（可击碎浅紫【虚影轻弹】shadow_bolt vs 不可击碎黑红金边【黯核重弹】abyss_orb）池化节点。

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
var destructible: bool = false
var empowered: bool = false
var pierce_left: int = 0
var has_target: bool = false
var target_pos: Vector2 = Vector2.ZERO
var _history: PackedVector2Array = PackedVector2Array()
var _returning: bool = false

@onready var outer_ring: Polygon2D = $OuterRing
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
	enemy_shot = type in ["shadow_bolt", "abyss_orb"]
	destructible = type == "shadow_bolt"
	empowered = false
	pierce_left = 0
	has_target = false
	target_pos = Vector2.ZERO
	if kind == "star":
		life = 2.1
	elif kind == "abyss_orb":
		life = 4.2
	elif kind == "shadow_bolt":
		life = 2.4
	elif kind == "beacon":
		life = 0.65
	else:
		life = 1.15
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
	outer_ring.visible = false
	if kind == "abyss_orb":
		trail.default_color = Color(0.95, 0.22, 0.16, 0.68)
		animator.set_library(null)
		art.visible = false
		outer_ring.visible = true
		outer_ring.color = Color(1.0, 0.32, 0.14, 0.92)
		outer_ring.scale = Vector2.ONE * 1.18
		sprite.visible = true
		sprite.color = Color(0.14, 0.02, 0.08, 0.98)
		sprite.scale = Vector2.ONE * 1.25
	elif kind == "shadow_bolt":
		trail.default_color = Color(0.76, 0.58, 1.0, 0.36)
		animator.set_library(null)
		art.visible = false
		sprite.visible = true
		sprite.color = Color(0.82, 0.66, 1.0, 0.76)
		sprite.scale = Vector2.ONE * 0.92
	elif kind == "sig_xing":
		trail.default_color = Color(0.58, 0.92, 1.0, 0.72)
		animator.set_library(null)
		art.visible = false
		sprite.visible = true
		sprite.color = Color(0.82, 0.97, 1.0, 1.0)
		sprite.scale = Vector2(1.75, 0.85)
		sprite.rotation = direction.angle() + PI * 0.5
	elif kind == "beacon":
		trail.default_color = Color(1.0, 0.86, 0.42, 0.55)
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
		trail.default_color = Color(1.0, 0.88, 0.46, 0.5)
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
		trail.default_color = Color(1.0, 0.78, 0.4, 0.38)
		art.visible = true
		sprite.visible = false
		var frames: SpriteFrames = DANDELION if kind == "dandelion" else FIREFLY
		animator.set_library(frames, &"float" if kind == "dandelion" else &"flutter")
		var bounds: Rect2 = frames.get_meta(&"visual_bounds")
		art.offset = Vector2(128.0, 128.0) - bounds.get_center()
		art.scale = Vector2.ONE * 19.0 / maxf(1.0, bounds.size.y)
	art.rotation = 0.0


func apply_evolved_visual() -> void:
	if kind == "star" and evolved:
		art.scale *= 1.55
		trail.default_color = Color(1.0, 0.92, 0.48, 0.75)
	elif kind in ["firefly", "sig_ying"] and evolved:
		art.scale *= 1.32
		trail.default_color = Color(1.0, 0.88, 0.42, 0.65)
	elif kind == "dandelion" and evolved:
		art.scale *= 1.45


func empower_from_leyline() -> void:
	if empowered or enemy_shot:
		return
	empowered = true
	damage *= 1.45
	speed *= 1.35
	if art.visible:
		art.scale *= 1.35
	if sprite.visible:
		sprite.scale *= 1.35
	trail.default_color = Color(1.0, 0.95, 0.58, 0.85)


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
		if kind == "star":
			if evolved and age > 0.42 and age <= 1.05:
				direction = direction.rotated(delta * 3.4)
			elif age > (1.05 if evolved else 0.7):
				if not _returning:
					hits.clear()
					_returning = true
				direction = position.direction_to(hero_pos)
		position += direction * speed * delta
	if kind == "abyss_orb":
		outer_ring.rotation -= delta * 4.5
		sprite.rotation += delta * 3.0
	elif enemy_shot:
		sprite.rotation += delta * 8.0
	elif kind == "sig_xing":
		sprite.rotation = direction.angle() + PI * 0.5
	elif kind == "star":
		art.rotation += delta * (16.0 if evolved else 10.0)
	elif kind != "beacon":
		art.rotation = direction.angle() + PI * 0.5
	for i: int in range(_history.size() - 1):
		_history[i] = _history[i + 1]
	_history[-1] = position
	trail.points = _history
	trail.width = 5.5 if kind == "abyss_orb" else (4.5 if (evolved or empowered) \
		else (2.5 if enemy_shot else 2.2))


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	visible = false
	enemy_shot = false
	destructible = false
	empowered = false
	pierce_left = 0
	has_target = false
	outer_ring.visible = false
	hits.clear()
	trail.clear_points()
	animator.reset()
