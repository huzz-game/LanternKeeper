class_name MeadowScenery
extends Node2D
## Scene-authored landmarks; runtime only adjusts visibility and illumination.

var light_position: Vector2 = Vector2.ZERO
var light_radius: float = 200.0
var _sprites: Array[Sprite2D] = []
var _anchors: Array[Node2D] = []
var _refresh: float = 0.0


func _ready() -> void:
	for child: Node in get_children():
		if child is Sprite2D:
			_sprites.append(child as Sprite2D)
			_anchors.append(child as Node2D)
		elif child is Node2D and child.has_node("Artwork"):
			_sprites.append(child.get_node("Artwork") as Sprite2D)
			_anchors.append(child as Node2D)


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.05
	for index: int in range(_sprites.size()):
		var sprite: Sprite2D = _sprites[index]
		var anchor: Node2D = _anchors[index]
		var offset: Vector2 = anchor.global_position - light_position
		anchor.visible = absf(offset.x) < 900.0 and absf(offset.y) < 700.0
		if anchor.visible:
			var light: float = 1.0 - smoothstep(light_radius * 0.65, light_radius * 1.2,
				offset.length())
			sprite.modulate = Color(0.78, 0.80, 0.94).lerp(Color(1.0, 0.96, 0.86), light)
