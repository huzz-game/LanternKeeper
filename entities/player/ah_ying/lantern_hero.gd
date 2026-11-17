class_name LanternHero
extends Node2D
## 只负责移动与表现。生命、资源和构筑由单局模型持有。

const HERO: Texture2D = preload("res://entities/player/ah_ying/ah_ying.png")
const FRIENDS: Texture2D = preload("res://entities/player/ah_ying/lantern_friends.png")

var facing: Vector2 = Vector2.RIGHT
var _phase: float = 0.0
var _hurt_left: float = 0.0
var _cast_left: float = 0.0
var _rest_scale: float = 0.065
var _light_radius: float = 200.0

@onready var visual: Sprite2D = $Visuals/Sprite2D
@onready var aura: Sprite2D = $Aura
@onready var camera: Camera2D = $Camera2D


func step(delta: float, speed: float, bounds: float, radius: float) -> void:
	var direction: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if direction.length_squared() > 0.01:
		facing = direction
	position += direction * speed * delta
	position = position.clamp(-Vector2.ONE * bounds, Vector2.ONE * bounds)
	_phase += delta * (11.0 if direction.length_squared() > 0.01 else 2.5)
	visual.position.y = -60.0 - absf(sin(_phase)) * (4.0 if direction.length_squared() > 0.01 else 1.5)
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


func hurt_feedback() -> void:
	_hurt_left = 0.7


func apply_character(id: String) -> void:
	visual.texture = HERO if id == "ah_ying" else FRIENDS
	visual.hframes = 1 if id == "ah_ying" else 3
	var index: int = ["hua_ling", "xing_chuan", "tong_hu"].find(id)
	visual.frame = maxi(0, index)
	_rest_scale = 130.0 / float(visual.texture.get_height())
	visual.scale = Vector2.ONE * _rest_scale


func reset() -> void:
	position = Vector2.ZERO
	facing = Vector2.RIGHT
	_hurt_left = 0.0
	_cast_left = 0.0
	_light_radius = 200.0
	_phase = 0.0
	visual.rotation = 0.0
	visual.scale = Vector2.ONE * _rest_scale
	(visual.material as ShaderMaterial).set_shader_parameter("flash_amount", 0.0)
	visual.modulate = Color.WHITE
	visual.flip_h = false
	camera.reset_smoothing()
