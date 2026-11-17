@tool
class_name BloomField
extends Node2D
## 稠密网格负责逻辑，绘制只提交相机附近可见格；不创建每格节点。

signal flowers_opened(count: int)

const GROUND: Texture2D = preload("res://stages/meadow/ground_atlas.png")

@export var grid_width: int = 64
@export var cell_size: float = 32.0
@export var cave: bool = false

var progress: PackedFloat32Array = PackedFloat32Array()
var freshness: PackedFloat32Array = PackedFloat32Array()
var flower_count: int = 0
var view_center: Vector2 = Vector2.ZERO
var _clock: float = 0.0


func _ready() -> void:
	reset()


func reset() -> void:
	progress.resize(grid_width * grid_width)
	progress.fill(0.0)
	freshness.resize(progress.size())
	freshness.fill(0.0)
	flower_count = 0
	_clock = 0.0
	queue_redraw()


func ratio() -> float:
	return float(flower_count) / float(grid_width * grid_width)


func world_cell(pos: Vector2) -> Vector2i:
	var half: float = grid_width * cell_size * 0.5
	return Vector2i(floori((pos.x + half) / cell_size), floori((pos.y + half) / cell_size))


func center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size \
		- Vector2.ONE * grid_width * cell_size * 0.5


func valid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_width and cell.y < grid_width


func is_flower(pos: Vector2) -> bool:
	var cell: Vector2i = world_cell(pos)
	return valid(cell) and progress[cell.y * grid_width + cell.x] >= 1.0


func illuminate(pos: Vector2, radius: float, amount: float) -> int:
	var low: Vector2i = world_cell(pos - Vector2.ONE * radius).clamp(Vector2i.ZERO,
		Vector2i.ONE * (grid_width - 1))
	var high: Vector2i = world_cell(pos + Vector2.ONE * radius).clamp(Vector2i.ZERO,
		Vector2i.ONE * (grid_width - 1))
	var added: int = 0
	for y: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var index: int = y * grid_width + x
			var distance: float = center(Vector2i(x, y)).distance_to(pos)
			if distance > radius:
				continue
			freshness[index] = _clock
			if progress[index] >= 1.0:
				continue
			progress[index] = minf(1.0, progress[index] + amount \
				* (1.0 if distance <= radius * 0.5 else 0.4))
			if progress[index] >= 1.0:
				added += 1
	_commit_flowers(added)
	return added


func fill_polygon(polygon: PackedVector2Array) -> int:
	if polygon.size() < 3:
		return 0
	var bounds: Rect2 = Rect2(polygon[0], Vector2.ZERO)
	for point: Vector2 in polygon:
		bounds = bounds.expand(point)
	var low: Vector2i = world_cell(bounds.position).clamp(Vector2i.ZERO,
		Vector2i.ONE * (grid_width - 1))
	var high: Vector2i = world_cell(bounds.end).clamp(Vector2i.ZERO,
		Vector2i.ONE * (grid_width - 1))
	var added: int = 0
	for y: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var index: int = y * grid_width + x
			if progress[index] < 1.0 and Geometry2D.is_point_in_polygon(center(Vector2i(x, y)), polygon):
				progress[index] = 1.0
				freshness[index] = _clock
				added += 1
	_commit_flowers(added)
	return added


func erode(pos: Vector2, radius: float) -> void:
	var low: Vector2i = world_cell(pos - Vector2.ONE * radius).clamp(Vector2i.ZERO,
		Vector2i.ONE * (grid_width - 1))
	var high: Vector2i = world_cell(pos + Vector2.ONE * radius).clamp(Vector2i.ZERO,
		Vector2i.ONE * (grid_width - 1))
	for y: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var index: int = y * grid_width + x
			if center(Vector2i(x, y)).distance_squared_to(pos) <= radius * radius:
				if progress[index] >= 1.0:
					flower_count -= 1
				progress[index] = 0.0
	queue_redraw()


func erode_edges() -> void:
	var targets: PackedInt32Array = PackedInt32Array()
	for y: int in range(1, grid_width - 1):
		for x: int in range(1, grid_width - 1):
			var i: int = y * grid_width + x
			if progress[i] >= 1.0 and (progress[i - 1] < 1.0 or progress[i + 1] < 1.0 \
				or progress[i - grid_width] < 1.0 or progress[i + grid_width] < 1.0):
				targets.append(i)
	for index: int in targets:
		progress[index] = 0.0
		flower_count -= 1
	queue_redraw()


func nearest_flower(pos: Vector2, search_radius: int = 8) -> Vector2:
	var origin: Vector2i = world_cell(pos)
	for ring: int in range(search_radius + 1):
		for y: int in range(-ring, ring + 1):
			for x: int in range(-ring, ring + 1):
				if absi(x) != ring and absi(y) != ring:
					continue
				var cell: Vector2i = origin + Vector2i(x, y)
				if valid(cell) and progress[cell.y * grid_width + cell.x] >= 1.0:
					return center(cell)
	return pos


func tick(delta: float) -> void:
	_clock += delta
	for i: int in range(progress.size()):
		if progress[i] > 0.0 and progress[i] < 1.0 and _clock - freshness[i] > 3.0:
			progress[i] = maxf(0.0, progress[i] - delta * 0.2)
	queue_redraw()


func _commit_flowers(count: int) -> void:
	flower_count += count
	if count > 0:
		flowers_opened.emit(count)
	queue_redraw()


func _draw() -> void:
	var origin: Vector2i = world_cell(view_center)
	var half_tex: Vector2 = GROUND.get_size() * 0.5
	var row: float = half_tex.y if cave else 0.0
	for y: int in range(maxi(0, origin.y - 15), mini(grid_width, origin.y + 16)):
		for x: int in range(maxi(0, origin.x - 24), mini(grid_width, origin.x + 25)):
			var index: int = y * grid_width + x
			var amount: float = progress[index] if index < progress.size() else 0.0
			var rect: Rect2 = Rect2(center(Vector2i(x, y)) - Vector2.ONE * cell_size * 0.5,
				Vector2.ONE * (cell_size + 0.2))
			var tile_uv: Vector2 = Vector2(x % 8, y % 8) * half_tex / 8.0
			draw_texture_rect_region(GROUND, rect,
				Rect2(tile_uv + Vector2(0, row), half_tex / 8.0), Color(0.55, 0.6, 0.8))
			if amount > 0.0:
				var tint: Color = Color(1, 1, 1, amount * 0.86)
				draw_texture_rect_region(GROUND, rect,
					Rect2(tile_uv + Vector2(half_tex.x, row), half_tex / 8.0), tint)
	var half: float = grid_width * cell_size * 0.5
	draw_rect(Rect2(-Vector2.ONE * half, Vector2.ONE * half * 2.0),
		Color(0.5, 0.45, 0.8, 0.65), false, 5.0)
