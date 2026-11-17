class_name PickupMagnet
extends Area2D
## 拾取磁吸区域：将进入范围的掉落火种牵引至父节点。

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D


func set_radius(new_radius: float) -> void:
	if _collision_shape != null and _collision_shape.shape is CircleShape2D:
		(_collision_shape.shape as CircleShape2D).radius = maxf(10.0, new_radius)


func _on_area_entered(area: Area2D) -> void:
	var target := get_parent() as Node2D
	if target == null:
		return
	if area.has_method(&"attract_to"):
		area.call(&"attract_to", target)
