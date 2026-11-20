class_name GlimmerShot
extends Node2D
## 友方暖光灯术弹体与敌方暗危弹幕池化节点：
## - 形靠手绘/PixelLab 精致贴图（杜绝裸几何圆球）；
## - 动靠共享 Shader 尾焰（友方加法暖光 vs 敌方 Alpha 遮蔽黑芯危红，零 resource_local_to_scene）；
## - 严格阵营色域隔离：我方暖金/月白亮芯 vs 敌方吞光漆黑核 + 猩红/暗蚀描边。

const ICONS: Texture2D = preload("res://assets/vfx/ability_icons.png")
const BEACON_ICON: Texture2D = preload("res://assets/vfx/icons/beacon.tres")
const FIREFLY: SpriteFrames = preload("res://entities/projectiles/firefly/animations/frames.tres")
const DANDELION: SpriteFrames = preload(
	"res://entities/projectiles/dandelion/animations/frames.tres")
const SHADOW_BOLT_TEX: Texture2D = preload(
	"res://entities/projectiles/glimmer_shot/art/shadow_bolt.png")
const ABYSS_ORB_TEX: Texture2D = preload(
	"res://entities/projectiles/glimmer_shot/art/abyss_orb.png")
const STAR_LANCE_TEX: Texture2D = preload(
	"res://entities/projectiles/glimmer_shot/art/star_lance.png")

const MAT_ALLY_GOLD: ShaderMaterial = preload(
	"res://entities/projectiles/glimmer_shot/materials/trail_ally_gold.tres")
const MAT_ALLY_GOLD_EVOLVED: ShaderMaterial = preload(
	"res://entities/projectiles/glimmer_shot/materials/trail_ally_gold_evolved.tres")
const MAT_ALLY_MOON: ShaderMaterial = preload(
	"res://entities/projectiles/glimmer_shot/materials/trail_ally_moon.tres")
const MAT_ENEMY_SHADOW: ShaderMaterial = preload(
	"res://entities/projectiles/glimmer_shot/materials/trail_enemy_shadow.tres")
const MAT_ENEMY_ABYSS: ShaderMaterial = preload(
	"res://entities/projectiles/glimmer_shot/materials/trail_enemy_abyss.tres")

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
var _base_outer_width: float = 12.0
var _base_core_width: float = 3.6
var _base_halo_scale: float = 0.65

@onready var outer_trail: Line2D = $OuterTrail
@onready var core_trail: Line2D = $CoreTrail
@onready var glow_halo: Sprite2D = $GlowHalo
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
		life = 4.6
	elif kind == "shadow_bolt":
		life = 3.6
	elif kind == "beacon":
		life = 0.65
	else:
		life = 1.15
	age = 0.0
	hits.clear()
	visible = true
	evolved = false
	_returning = false
	var trail_len: int = 16 if kind in ["star", "abyss_orb", "sig_xing"] else 12
	_history.resize(trail_len)
	_history.fill(pos)
	outer_trail.top_level = true
	outer_trail.position = Vector2.ZERO
	outer_trail.rotation = 0.0
	core_trail.top_level = true
	core_trail.position = Vector2.ZERO
	core_trail.rotation = 0.0
	art.visible = true
	art.modulate = Color.WHITE
	art.hframes = 1
	art.vframes = 1
	art.frame = 0
	art.offset = Vector2.ZERO
	art.rotation = 0.0
	glow_halo.visible = true
	_configure_visuals()


func _configure_visuals() -> void:
	if kind == "abyss_orb":
		# 不可切碎致命重弹：漆黑吞光核心 + 刺目猩红尖刺环 + 遮蔽黑红尾焰
		animator.set_library(null)
		art.texture = ABYSS_ORB_TEX
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.scale = Vector2.ONE * 0.56
		_set_trail_style(MAT_ENEMY_ABYSS, false, Color.WHITE, 18.0, 0.0)
		glow_halo.modulate = Color(0.95, 0.10, 0.16, 0.52)
		_base_halo_scale = 0.82
	elif kind == "shadow_bolt":
		# 可切碎虚影轻弹：锯齿黑蚀影刺 + 碎烟紫黑尾迹（直观可打散）
		animator.set_library(null)
		art.texture = SHADOW_BOLT_TEX
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.scale = Vector2.ONE * 0.44
		art.rotation = direction.angle()
		_set_trail_style(MAT_ENEMY_SHADOW, false, Color.WHITE, 11.0, 0.0)
		glow_halo.modulate = Color(0.72, 0.10, 0.28, 0.34)
		_base_halo_scale = 0.46
	elif kind == "sig_xing":
		# 观星贯矢：暖月白光枪 + 香槟金星辉尾焰
		animator.set_library(null)
		art.texture = STAR_LANCE_TEX
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.scale = Vector2.ONE * 0.52
		art.rotation = direction.angle()
		_set_trail_style(MAT_ALLY_MOON, true, Color(1.0, 0.99, 0.92, 0.95), 14.0, 4.0)
		glow_halo.modulate = Color(1.0, 0.95, 0.76, 0.58)
		_base_halo_scale = 0.70
	elif kind == "beacon":
		animator.set_library(null)
		art.texture = BEACON_ICON
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art.scale = Vector2.ONE * 28.0 / maxf(1.0, BEACON_ICON.get_width())
		_set_trail_style(MAT_ALLY_GOLD, true, Color(1.0, 0.97, 0.84, 0.95), 14.5, 4.2)
		glow_halo.modulate = Color(1.0, 0.84, 0.36, 0.62)
		_base_halo_scale = 0.74
	elif kind == "star":
		animator.set_library(null)
		art.texture = ICONS
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		art.hframes = 4
		art.vframes = 2
		art.frame = 3
		art.scale = Vector2.ONE * 24.0 / (ICONS.get_width() / 4.0)
		_set_trail_style(MAT_ALLY_GOLD, true, Color(1.0, 0.98, 0.88, 0.95), 13.5, 4.0)
		glow_halo.modulate = Color(1.0, 0.88, 0.48, 0.60)
		_base_halo_scale = 0.70
	elif kind == "dandelion":
		# 星絮：收拢至暖月白/香槟金柔和飘絮，不再使用刺眼荧光绿
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		animator.set_library(DANDELION, &"float")
		var d_bounds: Rect2 = DANDELION.get_meta(&"visual_bounds")
		art.offset = Vector2(128.0, 128.0) - d_bounds.get_center()
		art.scale = Vector2.ONE * 21.0 / maxf(1.0, d_bounds.size.y)
		_set_trail_style(MAT_ALLY_MOON, true, Color(1.0, 0.99, 0.90, 0.90), 11.5, 2.8)
		glow_halo.modulate = Color(1.0, 0.94, 0.72, 0.52)
		_base_halo_scale = 0.64
	else:
		# 流萤点星 / 萤弹：经典暖金蜂蜜灯火
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		animator.set_library(FIREFLY, &"flutter")
		var bounds: Rect2 = FIREFLY.get_meta(&"visual_bounds")
		art.offset = Vector2(128.0, 128.0) - bounds.get_center()
		art.scale = Vector2.ONE * 20.0 / maxf(1.0, bounds.size.y)
		_set_trail_style(MAT_ALLY_GOLD, true, Color(1.0, 0.98, 0.84, 0.95), 12.0, 3.4)
		glow_halo.modulate = Color(1.0, 0.80, 0.36, 0.60)
		_base_halo_scale = 0.64
	glow_halo.scale = Vector2.ONE * _base_halo_scale


func _set_trail_style(shared_mat: ShaderMaterial, show_core: bool, core_col: Color,
		outer_w: float, core_w: float) -> void:
	_base_outer_width = outer_w
	_base_core_width = core_w
	outer_trail.material = shared_mat
	outer_trail.width = outer_w
	outer_trail.default_color = Color(1.0, 1.0, 1.0, 0.94)
	core_trail.visible = show_core
	if show_core:
		core_trail.width = core_w
		core_trail.default_color = core_col


func apply_evolved_visual() -> void:
	if kind == "star" and evolved:
		art.scale *= 1.48
		_base_outer_width *= 1.42
		_base_core_width *= 1.32
		_base_halo_scale *= 1.35
		outer_trail.material = MAT_ALLY_GOLD_EVOLVED
	elif kind in ["firefly", "sig_ying"] and evolved:
		art.scale *= 1.30
		_base_outer_width *= 1.40
		_base_core_width *= 1.30
		_base_halo_scale *= 1.30
		outer_trail.material = MAT_ALLY_GOLD_EVOLVED
	elif kind == "dandelion" and evolved:
		art.scale *= 1.40
		_base_outer_width *= 1.35
		_base_halo_scale *= 1.30
		outer_trail.material = MAT_ALLY_GOLD_EVOLVED


func empower_from_leyline() -> void:
	if empowered or enemy_shot:
		return
	empowered = true
	damage *= 1.45
	speed *= 1.35
	art.scale *= 1.30
	_base_outer_width *= 1.42
	_base_core_width *= 1.32
	_base_halo_scale *= 1.32
	outer_trail.material = MAT_ALLY_GOLD_EVOLVED
	glow_halo.modulate = Color(1.0, 0.94, 0.56, 0.85)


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
				if position.distance_squared_to(hero_pos) <= 484.0:
					life = 0.0
		position += direction * speed * delta
	if kind == "abyss_orb":
		art.rotation += delta * 6.5
	elif kind in ["shadow_bolt", "sig_xing"]:
		art.rotation = direction.angle()
	elif kind == "star":
		art.rotation += delta * (16.0 if evolved else 10.0)
	elif kind != "beacon":
		art.rotation = direction.angle() + PI * 0.5
	var pulse: float = 0.92 + sin(age * 18.0) * 0.12
	glow_halo.scale = Vector2.ONE * _base_halo_scale * pulse
	for i: int in range(_history.size() - 1):
		_history[i] = _history[i + 1]
	_history[-1] = position
	outer_trail.points = _history
	outer_trail.width = _base_outer_width * (0.94 + sin(age * 16.0) * 0.08)
	if core_trail.visible:
		core_trail.points = _history
		core_trail.width = _base_core_width


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	visible = false
	enemy_shot = false
	destructible = false
	empowered = false
	pierce_left = 0
	has_target = false
	hits.clear()
	outer_trail.clear_points()
	core_trail.clear_points()
	animator.reset()
