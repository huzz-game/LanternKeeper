@tool
class_name BloomField
extends Node2D
## 网格只负责判定；连续遮罩和错位花簇负责表现，光照直接使用世界距离。

signal flowers_opened(count: int)

const GROUND: Texture2D = preload("res://stages/meadow/ground_atlas.png")
const FLOWER_FRAMES: Array[int] = [0, 1, 4, 5, 0, 1, 4, 5, 2, 3, 6]

@export var grid_width: int = 64
@export var cell_size: float = 32.0
@export var cave: bool = false
@export var flower_texture: Texture2D
@export var draw_half_extent: Vector2i = Vector2i(24, 15)
@export var flower_stride: int = 1
@export var flower_base_size: float = 42.0
@export var flower_size_variation: float = 14.0

var progress: PackedFloat32Array = PackedFloat32Array()
var freshness: PackedFloat32Array = PackedFloat32Array()
var flower_count: int = 0
var view_center: Vector2 = Vector2.ZERO
var _clock: float = 0.0
var visual_growth: PackedFloat32Array = PackedFloat32Array()
var bloom_due: PackedFloat32Array = PackedFloat32Array()
var light_position: Vector2 = Vector2.ZERO
var light_radius: float = 200.0
var _mask: Image
var _mask_texture: ImageTexture
var _mask_values: PackedFloat32Array = PackedFloat32Array()
var _mask_upload_pending: bool = false
var _visual_clock: float = 0.0
var _meadow_hashes: PackedInt64Array = PackedInt64Array()
var _cave_hashes: PackedInt64Array = PackedInt64Array()
var _meadow_jitters: PackedVector2Array = PackedVector2Array()
var _cave_jitters: PackedVector2Array = PackedVector2Array()
var _flower_size_factors: PackedFloat64Array = PackedFloat64Array()
var _flower_frames: PackedInt32Array = PackedInt32Array()

@onready var _ground: Polygon2D = $Ground


func _process(delta: float) -> void:
	_visual_clock += delta
	if _ground != null:
		var ground_material: ShaderMaterial = _ground.material as ShaderMaterial
		ground_material.set_shader_parameter("lamp_position", light_position)
		ground_material.set_shader_parameter("lamp_radius", light_radius)
	queue_redraw()


func _ready() -> void:
	reset()


func reset() -> void:
	_cache_flower_metadata()
	progress.resize(grid_width * grid_width)
	progress.fill(0.0)
	freshness.resize(progress.size())
	freshness.fill(0.0)
	visual_growth.resize(progress.size())
	visual_growth.fill(0.0)
	bloom_due.resize(progress.size())
	bloom_due.fill(0.0)
	_mask = Image.create(grid_width, grid_width, false, Image.FORMAT_RF)
	_mask.fill(Color.BLACK)
	_mask_texture = ImageTexture.create_from_image(_mask)
	_mask_values.resize(progress.size())
	_mask_values.fill(0.0)
	_mask_upload_pending = false
	if _ground != null:
		var ground_material: ShaderMaterial = _ground.material as ShaderMaterial
		ground_material.set_shader_parameter("bloom_mask", _mask_texture)
		ground_material.set_shader_parameter("world_size", grid_width * cell_size)
		ground_material.set_shader_parameter("cave", 1.0 if cave else 0.0)
	flower_count = 0
	_clock = 0.0
	_visual_clock = 0.0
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
				var edge_distance: float = INF
				var point: Vector2 = center(Vector2i(x, y))
				for edge: int in range(polygon.size()):
					var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point,
						polygon[edge], polygon[(edge + 1) % polygon.size()])
					edge_distance = minf(edge_distance, point.distance_to(closest))
				bloom_due[index] = _clock + 0.06 + minf(0.4, edge_distance / 450.0)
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


func expand_flowers(rings: int) -> void:
	for ring: int in range(rings):
		var targets: PackedInt32Array = PackedInt32Array()
		for y: int in range(grid_width):
			for x: int in range(grid_width):
				var index: int = y * grid_width + x
				if progress[index] >= 1.0:
					continue
				if (x > 0 and progress[index - 1] >= 1.0) \
					or (x < grid_width - 1 and progress[index + 1] >= 1.0) \
					or (y > 0 and progress[index - grid_width] >= 1.0) \
					or (y < grid_width - 1 and progress[index + grid_width] >= 1.0):
					targets.append(index)
		for index: int in targets:
			progress[index] = 1.0
			bloom_due[index] = _clock + ring * 0.2
		_commit_flowers(targets.size())


func polygon_flower_fraction(polygon: PackedVector2Array) -> float:
	var total: int = 0
	var flowers: int = 0
	for y: int in range(grid_width):
		for x: int in range(grid_width):
			if Geometry2D.is_point_in_polygon(center(Vector2i(x, y)), polygon):
				total += 1
				if progress[y * grid_width + x] >= 1.0:
					flowers += 1
	return float(flowers) / maxi(1, total)


func tick(delta: float) -> void:
	_clock += delta
	for i: int in range(progress.size()):
		if progress[i] > 0.0 and progress[i] < 1.0 and _clock - freshness[i] > 3.0:
			progress[i] = maxf(0.0, progress[i] - delta * 0.2)
		if _clock >= bloom_due[i]:
			visual_growth[i] = move_toward(visual_growth[i], progress[i], delta * 3.4)
		var mask_value: float = visual_growth[i]
		if mask_value != _mask_values[i]:
			_mask.set_pixel(i % grid_width, floori(float(i) / grid_width),
				Color(mask_value, 0.0, 0.0))
			_mask_values[i] = mask_value
			_mask_upload_pending = true
	if _mask_texture != null and _mask_upload_pending:
		_mask_texture.update(_mask)
		_mask_upload_pending = false
	queue_redraw()


func _commit_flowers(count: int) -> void:
	flower_count += count
	if count > 0:
		flowers_opened.emit(count)
	queue_redraw()


func _cache_flower_metadata() -> void:
	var count: int = grid_width * grid_width
	_meadow_hashes.resize(count)
	_cave_hashes.resize(count)
	_meadow_jitters.resize(count)
	_cave_jitters.resize(count)
	_flower_size_factors.resize(count)
	_flower_frames.resize(count)
	for y: int in range(grid_width):
		for x: int in range(grid_width):
			var index: int = y * grid_width + x
			var cave_hash: int = absi((x * 73856093) ^ (y * 19349663))
			var meadow_hash: int = ((cave_hash ^ (cave_hash >> 13)) * 1274126177) & 0x7fffffff
			_cave_hashes[index] = cave_hash
			_meadow_hashes[index] = meadow_hash
			_cave_jitters[index] = Vector2(cave_hash % 23 - 11,
				floori(cave_hash / 23.0) % 23 - 11)
			_meadow_jitters[index] = Vector2(meadow_hash % 23 - 11,
				floori(meadow_hash / 23.0) % 23 - 11)
			var variation: int = absi((x * 83492791) ^ (y * 2971215073))
			var size_roll: int = floori(variation / 17.0)
			_flower_size_factors[index] = float(size_roll % 22) / 21.0
			var frame_roll: int = floori(variation / 97.0) % FLOWER_FRAMES.size()
			_flower_frames[index] = FLOWER_FRAMES[frame_roll]


func _draw() -> void:
	if flower_texture == null:
		return
	var origin: Vector2i = world_cell(view_center)
	var frame_size: Vector2 = flower_texture.get_size() / Vector2(4.0, 2.0)
	var drawn: int = 0
	for y: int in range(maxi(0, origin.y - draw_half_extent.y),
			mini(grid_width, origin.y + draw_half_extent.y + 1)):
		for x: int in range(maxi(0, origin.x - draw_half_extent.x),
				mini(grid_width, origin.x + draw_half_extent.x + 1)):
			var index: int = y * grid_width + x
			if index % maxi(1, flower_stride) != 0:
				continue
			if index >= visual_growth.size() or visual_growth[index] < 0.2:
				continue
			if drawn >= 600:
				break
			var hash_value: int = _cave_hashes[index] if cave else _meadow_hashes[index]
			if (cave and hash_value % 3 != 0) or (not cave and hash_value % 5 >= 4):
				continue
			var jitter: Vector2 = _cave_jitters[index] if cave else _meadow_jitters[index]
			var pos: Vector2 = center(Vector2i(x, y)) + jitter
			var amount: float = smoothstep(0.18, 1.0, visual_growth[index])
			var size: float = (flower_base_size + _flower_size_factors[index]
				* flower_size_variation) * amount * (1.2 if cave else 1.0)
			var frame: int = 7 if cave else _flower_frames[index]
			var lit: float = 1.0 - smoothstep(light_radius * 0.7, light_radius * 1.1,
				pos.distance_to(light_position))
			var shade: Color = Color(0.65, 0.80, 0.90) if cave else Color(0.75, 0.88, 0.96)
			var tint: Color = shade.lerp(Color(1.0, 0.98, 0.81), lit)
			tint.a = amount
			var sway: float = sin(_visual_clock * 5.0 + float(hash_value % 31)) * 0.045
			draw_set_transform(pos, sway + float(hash_value % 15 - 7) * 0.018)
			draw_texture_rect_region(flower_texture,
				Rect2(Vector2(-size * 0.5, -size * 0.7), Vector2.ONE * size),
				Rect2(Vector2(frame % 4, floori(frame / 4.0)) * frame_size, frame_size), tint)
			drawn += 1
	draw_set_transform(Vector2.ZERO)
