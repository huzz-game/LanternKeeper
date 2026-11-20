class_name LanternHero
extends Node2D
## 玩家角色表现节点：维护脚底移动碰撞与躯干受击判定分离、武器关键帧锚点、同柱右侧灰白护盾血条与独立受击反馈。

const ANIMATIONS: Dictionary[String, SpriteFrames] = {
	"ah_ying": preload("res://entities/player/ah_ying/animations/frames.tres"),
	"hua_ling": preload("res://entities/player/hua_ling/animations/frames.tres"),
	"xing_chuan": preload("res://entities/player/xing_chuan/animations/frames.tres"),
	"tong_hu": preload("res://entities/player/tong_hu/animations/frames.tres"),
}

# 256×256 精灵空间下的默认武器锚点（像素坐标）与按帧关键帧偏移
const WEAPON_DEFAULT_PX: Dictionary[String, Vector2] = {
	"ah_ying": Vector2(169.7, 152.4),
	"hua_ling": Vector2(174.0, 142.0),
	"xing_chuan": Vector2(176.0, 134.0),
	"tong_hu": Vector2(178.0, 138.0),
}

const WEAPON_CAST_KEYFRAMES_PX: Dictionary[String, Array] = {
	"ah_ying": [
		Vector2(169.5, 145.9),
		Vector2(181.3, 141.1),
		Vector2(183.2, 136.8),
		Vector2(155.2, 146.6),
		Vector2(129.6, 141.3),
		Vector2(125.2, 132.3),
		Vector2(136.8, 137.9),
		Vector2(151.9, 146.4),
	],
}

@export var visual_height: float = 110.0
@export var hurtbox_radius: float = 18.0

var facing: Vector2 = Vector2.RIGHT
var _character_id: String = "ah_ying"
var _phase: float = 0.0
var _hurt_left: float = 0.0
var _hurt_tint_left: float = 0.0
var _shield_hit_left: float = 0.0
var _dodge_left: float = 0.0
var _cast_left: float = 0.0
var _rest_scale: float = 0.49773756
var _light_radius: float = 200.0
var _hp_trail: float = 1.0

@onready var visual: Sprite2D = $Visuals/Sprite2D
@onready var aura: Sprite2D = $Aura
@onready var shield_aura: Sprite2D = $ShieldAura
@onready var overhead_hp: Sprite2D = $OverheadHealth
@onready var weapon_anchor: Marker2D = $WeaponAnchor
@onready var body_center: Marker2D = $BodyCenter
@onready var hurtbox_center: Marker2D = $HurtboxCenter
@onready var sun_embers: CPUParticles2D = $SunEmbers
@onready var camera: Camera2D = $Camera2D
@onready var animator: SpriteFrameAnimator = $FrameAnimator
@onready var mover: WorldMover = $WorldMover


func _ready() -> void:
	apply_character("ah_ying")


func step(delta: float, speed: float, bounds: float, radius: float) -> void:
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
	_hurt_tint_left = maxf(0.0, _hurt_tint_left - delta)
	_shield_hit_left = maxf(0.0, _shield_hit_left - delta)
	_dodge_left = maxf(0.0, _dodge_left - delta)
	_cast_left = maxf(0.0, _cast_left - delta)
	var hop: float = sin(_phase * 2.0) * 0.025 if direction.length_squared() > 0.01 else 0.0
	var cast_sq: float = sin(_cast_left * PI / 0.3) * 0.08
	var hurt_sq: float = sin(clampf(_hurt_tint_left / 0.24, 0.0, 1.0) * PI) * 0.14
	visual.scale = Vector2(1.0 + hop + cast_sq + hurt_sq, 1.0 - hop - cast_sq - hurt_sq) * _rest_scale
	# 玩家独立受击反应：暖红闪痛（区别于怪物纯白闪白）+ 护盾抵挡银蓝微闪 + 无敌帧柔和闪烁
	var v_mat: ShaderMaterial = visual.material as ShaderMaterial
	if v_mat != null:
		if _hurt_tint_left > 0.0:
			var h_norm: float = clampf(_hurt_tint_left / 0.24, 0.0, 1.0)
			v_mat.set_shader_parameter("flash_color", Color(1.0, 0.22, 0.20, 1.0))
			v_mat.set_shader_parameter("flash_amount",
				h_norm * (0.20 if Settings.reduce_flashing else 0.68))
		elif _shield_hit_left > 0.0:
			var s_norm: float = clampf(_shield_hit_left / 0.20, 0.0, 1.0)
			v_mat.set_shader_parameter("flash_color", Color(0.74, 0.94, 1.0, 1.0))
			v_mat.set_shader_parameter("flash_amount",
				s_norm * (0.16 if Settings.reduce_flashing else 0.45))
		else:
			v_mat.set_shader_parameter("flash_amount", 0.0)
	if _dodge_left > 0.0:
		visual.modulate = Color(0.72, 0.96, 1.0, 0.62)
	elif _hurt_tint_left > 0.0:
		visual.modulate = Color(1.0, 0.72, 0.72, 1.0)
	elif _hurt_left > 0.0:
		var blink_a: float = 0.68 + 0.28 * sin(_hurt_left * 34.0)
		visual.modulate = Color(1.0, 0.95, 0.95, blink_a)
	else:
		visual.modulate = Color.WHITE
	_sync_anchors()


func _sync_anchors() -> void:
	if visual == null:
		return
	var px: Vector2 = WEAPON_DEFAULT_PX.get(_character_id, Vector2(170.0, 148.0)) as Vector2
	if animator != null and animator._animation == &"cast" \
			and WEAPON_CAST_KEYFRAMES_PX.has(_character_id):
		var keys: Array = WEAPON_CAST_KEYFRAMES_PX[_character_id]
		if not keys.is_empty():
			var idx: int = clampi(animator._frame_index, 0, keys.size() - 1)
			px = keys[idx] as Vector2
	var local_px: Vector2 = Vector2(px.x - 128.0, px.y - 128.0) + visual.offset
	if visual.flip_h:
		local_px.x = -local_px.x
	if weapon_anchor != null:
		weapon_anchor.position = visual.position + local_px * visual.scale
	var body_y: float = -visual_height * 0.40
	if body_center != null:
		body_center.position = Vector2(0.0, body_y)
	if hurtbox_center != null:
		hurtbox_center.position = Vector2(0.0, body_y + 2.0)


func get_weapon_anchor_world() -> Vector2:
	_sync_anchors()
	if weapon_anchor != null:
		return position + weapon_anchor.position
	return position + Vector2(20.0 * (-1.0 if visual != null and visual.flip_h else 1.0), -42.0)


func get_body_center_world() -> Vector2:
	if body_center != null:
		return position + body_center.position
	return position + Vector2(0.0, -visual_height * 0.40)


func get_hurtbox_center_world() -> Vector2:
	if hurtbox_center != null:
		return position + hurtbox_center.position
	return position + Vector2(0.0, -visual_height * 0.38)


func set_health_visual(current_hp: float, max_hp: float, shield_hp: float, delta: float) -> void:
	if overhead_hp == null:
		return
	var safe_max: float = maxf(1.0, max_hp)
	var clamped_hp: float = maxf(0.0, current_hp)
	var clamped_sh: float = maxf(0.0, shield_hp)
	var total_pool: float = maxf(safe_max, clamped_hp + clamped_sh)
	var hp_r: float = clampf(clamped_hp / total_pool, 0.0, 1.0)
	var sh_r: float = clampf(clamped_sh / total_pool, 0.0, 1.0 - hp_r)
	var eff_r: float = clampf(hp_r + sh_r, 0.0, 1.0)
	if eff_r > _hp_trail:
		_hp_trail = eff_r
	else:
		_hp_trail = lerpf(_hp_trail, eff_r, 1.0 - exp(-delta * 6.0))
	var mat: ShaderMaterial = overhead_hp.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"hp_ratio", hp_r)
		mat.set_shader_parameter(&"trail_ratio", _hp_trail)
		mat.set_shader_parameter(&"shield_ratio", sh_r)


func set_shield_visual(active: bool, radiant_mix: float = 0.0, fill_ratio: float = 1.0) -> void:
	if shield_aura == null:
		return
	shield_aura.visible = active
	if not active:
		return
	var mat: ShaderMaterial = shield_aura.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"radiant_mix", clampf(radiant_mix, 0.0, 1.0))
		mat.set_shader_parameter(&"fill_ratio", clampf(fill_ratio, 0.05, 1.0))


func set_sun_aura(active: bool) -> void:
	if sun_embers != null:
		sun_embers.emitting = active


func cast_feedback() -> void:
	_cast_left = 0.3
	animator.trigger(&"cast")
	_sync_anchors()


func move_in_world(motion: Vector2, bounds: float = 990.0) -> void:
	var bounded: Vector2 = (position + motion).clamp(-Vector2.ONE * bounds,
		Vector2.ONE * bounds) - position
	position += mover.resolve_motion(bounded)
	mover.force_update_transform()


func hurt_feedback(shielded: bool = false) -> void:
	if shielded:
		_shield_hit_left = 0.22
	else:
		_hurt_left = 0.7
		_hurt_tint_left = 0.26


func dodge_feedback() -> void:
	_dodge_left = 0.32


func apply_character(id: String) -> void:
	_character_id = id
	var frames: SpriteFrames = ANIMATIONS.get(id, ANIMATIONS["ah_ying"]) as SpriteFrames
	animator.set_library(frames)
	var bounds: Rect2 = frames.get_meta(&"visual_bounds")
	_rest_scale = visual_height / maxf(1.0, bounds.size.y)
	visual.offset = Vector2(128.0 - bounds.get_center().x, 128.0 - bounds.end.y)
	visual.position = Vector2.ZERO
	visual.scale = Vector2.ONE * _rest_scale
	_sync_anchors()


func reset() -> void:
	position = Vector2.ZERO
	facing = Vector2.RIGHT
	_hurt_left = 0.0
	_hurt_tint_left = 0.0
	_shield_hit_left = 0.0
	_dodge_left = 0.0
	_cast_left = 0.0
	_light_radius = 200.0
	_phase = 0.0
	_hp_trail = 1.0
	animator.set_locomotion(&"idle")
	animator.reset()
	visual.position = Vector2.ZERO
	visual.rotation = 0.0
	visual.scale = Vector2.ONE * _rest_scale
	(visual.material as ShaderMaterial).set_shader_parameter("flash_amount", 0.0)
	visual.modulate = Color.WHITE
	visual.flip_h = false
	set_shield_visual(false)
	set_sun_aura(false)
	set_health_visual(100.0, 100.0, 0.0, 1.0)
	_sync_anchors()
	camera.reset_smoothing()
