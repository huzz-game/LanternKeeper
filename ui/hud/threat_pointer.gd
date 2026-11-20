class_name ThreatPointer
extends Control
## 屏幕边缘精英怪 / 首领方位指示器：无状态视图，显示目标真实头像剪影、旋转猩红箭头与蓄力警示。

var _cached_id: String = ""
var _pulse_time: float = 0.0

@onready var _bg: ColorRect = $PointerBg
@onready var _portrait: TextureRect = $Portrait
@onready var _tag: Label = $TagLabel


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func present(marker: Dictionary, edge_pos: Vector2, angle_rad: float, delta: float) -> void:
	visible = true
	_pulse_time += maxf(0.0, delta)
	var eid: String = str(marker.get("id", "elite"))
	var is_boss: bool = bool(marker.get("is_boss", false))
	var casting: bool = bool(marker.get("casting", false))
	var scale_v: float = (1.16 if is_boss else 0.96) * (1.0 + (0.09 if casting else 0.0) \
		* absf(sin(_pulse_time * 10.0)))
	scale = Vector2.ONE * scale_v
	position = edge_pos - pivot_offset
	if eid != _cached_id:
		_cached_id = eid
		_portrait.texture = _portrait_texture_for(eid)
	var mat: ShaderMaterial = _bg.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"pointer_angle", angle_rad)
		mat.set_shader_parameter(&"is_boss", 1.0 if is_boss else 0.0)
		mat.set_shader_parameter(&"casting", 1.0 if casting else 0.0)
		mat.set_shader_parameter(&"pulse_time", _pulse_time)
	if casting:
		_tag.text = "首领·蓄力" if is_boss else "精英·蓄力"
	else:
		_tag.text = "首领" if is_boss else "精英"


func dismiss() -> void:
	visible = false


func _portrait_texture_for(eid: String) -> Texture2D:
	var frames: SpriteFrames = ShadowEnemy.ANIMATIONS.get(eid, null) as SpriteFrames
	if frames == null or not frames.has_animation(&"move") \
			or frames.get_frame_count(&"move") <= 0:
		return null
	return frames.get_frame_texture(&"move", 0)
