class_name FramedPanel
extends PanelContainer
## 通用自适应九宫格边框容器：宽高完全由内部子容器最小尺寸驱动，杜绝长文本穿框溢出。

@export var min_panel_width: float = 268.0
@export var max_panel_width: float = 460.0
@export var min_panel_height: float = 128.0


func fit_to_content() -> Vector2:
	custom_minimum_size = Vector2(min_panel_width, min_panel_height)
	reset_size()
	var needed: Vector2 = get_combined_minimum_size()
	var final_size: Vector2 = Vector2(
		clampf(maxf(min_panel_width, needed.x), min_panel_width, max_panel_width),
		maxf(min_panel_height, needed.y)
	)
	size = final_size
	return final_size


func fit_and_place(anchor_rect: Rect2, bounds: Vector2 = Vector2(1280.0, 720.0)) -> void:
	var panel_size: Vector2 = fit_to_content()
	var target_x: float = clampf(
		anchor_rect.get_center().x - panel_size.x * 0.5,
		16.0,
		maxf(16.0, bounds.x - panel_size.x - 16.0)
	)
	var above_y: float = anchor_rect.position.y - panel_size.y - 8.0
	var below_y: float = anchor_rect.end.y + 8.0
	var target_y: float = above_y if above_y >= 12.0 \
		else minf(below_y, maxf(12.0, bounds.y - panel_size.y - 12.0))
	position = Vector2(target_x, target_y)
