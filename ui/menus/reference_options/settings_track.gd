extends HSlider
## Keep the visible endpoint grabber draggable when its center reaches the track edge.


func _has_point(point: Vector2) -> bool:
	if get_theme_constant("center_grabber") == 0:
		return Rect2(Vector2.ZERO, size).has_point(point)
	var grabber: Texture2D = get_theme_icon("grabber")
	var half_width: float = float(grabber.get_width()) * 0.5
	var hit_rect := Rect2(Vector2(-half_width, 0.0),
		Vector2(size.x + half_width * 2.0, size.y))
	return hit_rect.has_point(point)
