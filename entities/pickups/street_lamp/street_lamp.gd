class_name StreetLamp
extends Node2D
## 地图上的永久光源，靠近停留点亮。

var lit: bool = false
var charge: float = 0.0

@onready var glow: Sprite2D = $Glow
@onready var glass: Polygon2D = $Glass


func reset() -> void:
	lit = false
	charge = 0.0
	glow.visible = false
	glass.color = Color(0.25, 0.3, 0.42)


func tick(delta: float, player_pos: Vector2) -> bool:
	if lit:
		return false
	if position.distance_squared_to(player_pos) < 8100.0:
		charge += delta
	else:
		charge = maxf(0.0, charge - delta)
	glass.color = Color(0.25, 0.3, 0.42).lerp(Color(1, 0.82, 0.4), charge)
	if charge >= 1.0:
		lit = true
		glow.visible = true
		return true
	return false
