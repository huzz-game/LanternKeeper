class_name MeadowScenery
extends Node2D
## Scene-authored landmarks; runtime only adjusts visibility and illumination.

var light_position: Vector2 = Vector2.ZERO
var light_radius: float = 200.0
var _sprites: Array[Sprite2D] = []
var _refresh: float = 0.0


func _ready() -> void:
	for child: Node in get_children():
		if child is Sprite2D:
			_sprites.append(child as Sprite2D)


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.05
	for sprite: Sprite2D in _sprites:
		var offset: Vector2 = sprite.position - light_position
		sprite.visible = absf(offset.x) < 850.0 and absf(offset.y) < 550.0
		if sprite.visible:
			var light: float = 1.0 - smoothstep(light_radius * 0.65, light_radius * 1.2,
				offset.length())
			sprite.modulate = Color(0.60, 0.62, 0.82).lerp(Color(0.95, 0.90, 0.73), light)
