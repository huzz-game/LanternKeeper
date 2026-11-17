@tool
extends "res://game/bloom/bloom_field.gd"
## Cartographic overview: sample real flower cells without modulo-grid striping.
## Uses canonical terrain/flower textures, the entire snapshot and no new progression.


func _draw() -> void:
	if flower_texture == null:
		return
	var frame_size: Vector2 = flower_texture.get_size() / Vector2(4.0, 2.0)
	for y: int in range(grid_width):
		for x: int in range(grid_width):
			var index: int = y * grid_width + x
			if index >= visual_growth.size() or visual_growth[index] < 0.2:
				continue
			var hash_value: int = absi((x * 73856093) ^ (y * 19349663))
			hash_value = ((hash_value ^ (hash_value >> 13)) * 1274126177) & 0x7fffffff
			if hash_value % 7 != 0:
				continue
			var jitter: Vector2 = Vector2(hash_value % 23 - 11,
				floori(hash_value / 23.0) % 23 - 11)
			var amount: float = smoothstep(0.18, 1.0, visual_growth[index])
			var marker_size: float = (flower_base_size + float(hash_value % 22)
				/ 21.0 * flower_size_variation) * amount
			var frame: int = 7 if cave else FLOWER_FRAMES[hash_value % FLOWER_FRAMES.size()]
			draw_set_transform(center(Vector2i(x, y)) + jitter, 0.0)
			draw_texture_rect_region(flower_texture,
				Rect2(Vector2(-0.5, -0.7) * marker_size, Vector2.ONE * marker_size),
				Rect2(Vector2(frame % 4, floori(float(frame) / 4.0)) * frame_size, frame_size),
				Color(1.0, 0.98, 0.9, amount))
	draw_set_transform(Vector2.ZERO)
