class_name StreetLamp
extends Node2D
## 地图上的永久光源，靠近停留点亮。

@export var visual_height: float = 94.25

var lit: bool = false
var charge: float = 0.0

@onready var glow: Sprite2D = $Glow
@onready var glass: Polygon2D = $Glass
@onready var artwork: Sprite2D = $Artwork
@onready var animator: SpriteFrameAnimator = $FrameAnimator


func _ready() -> void:
	var bounds: Rect2 = animator.library.get_meta(&"visual_bounds")
	artwork.scale = Vector2.ONE * visual_height / maxf(1.0, bounds.size.y)
	artwork.offset = Vector2(128.0 - bounds.get_center().x, 128.0 - bounds.end.y)


func reset() -> void:
	lit = false
	charge = 0.0
	glow.visible = false
	glass.color = Color(0.25, 0.3, 0.42)
	artwork.modulate = Color(0.4, 0.4, 0.62)
	animator.reset()


func tick(delta: float, player_pos: Vector2) -> bool:
	if lit:
		animator.advance(delta)
		return false
	if position.distance_squared_to(player_pos) < 8100.0:
		charge += delta
	else:
		charge = maxf(0.0, charge - delta)
	glass.color = Color(0.25, 0.3, 0.42).lerp(Color(1, 0.82, 0.4), charge)
	artwork.modulate = Color(0.4, 0.4, 0.62).lerp(Color.WHITE, charge)
	if charge >= 1.0:
		lit = true
		glow.visible = true
		var tween: Tween = create_tween()
		tween.tween_property(glow, "scale", Vector2(1.2, 1.2), 0.18)
		tween.tween_property(glow, "scale", Vector2.ONE, 0.3)
		return true
	return false
