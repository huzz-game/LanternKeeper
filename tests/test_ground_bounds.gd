extends "res://tests/test_case.gd"
## 验证装饰地面扩展至 ±1160 后覆盖全部 135 组相机可视组合，且保留原 1.15 缩放与 ±1152 相机边界。

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const HERO_AXES: Array[float] = [-1000.0, 0.0, 1000.0]
const SHAKE_OFFSETS: Array[Vector2] = [
	Vector2.ZERO,
	Vector2(-7.0, -7.0),
	Vector2(7.0, -7.0),
	Vector2(7.0, 7.0),
	Vector2(-7.0, 7.0),
]
const VIEWPORTS: Array[Vector2] = [
	Vector2(1280.0, 720.0),
	Vector2(1920.0, 1080.0),
	Vector2(2560.0, 1080.0),
]


func test_ground_polygon_covers_135_camera_shake_and_viewport_combinations() -> void:
	var world: NightWorld = add_scene("res://game/night/night_world.tscn") as NightWorld
	world.set_physics_process(false)
	var session: NightSession = NightSession.new()
	session.setup(CONTENT, "ah_ying", {}, 1117)
	world.start(session)
	var ground: Polygon2D = world.field.get_node("Ground") as Polygon2D
	if not assert_not_null(ground):
		return
	var poly: PackedVector2Array = ground.polygon
	assert_eq(poly.size(), 4)
	var ground_rect: Rect2 = _polygon_bounds(poly)
	assert_eq(ground_rect, Rect2(Vector2(-1160.0, -1160.0), Vector2(2320.0, 2320.0)))

	var camera: Camera2D = world.hero.camera
	assert_almost_eq(camera.zoom.x, 1.15, 0.0001)
	assert_almost_eq(camera.zoom.y, 1.15, 0.0001)
	assert_eq(camera.limit_left, -1152)
	assert_eq(camera.limit_top, -1152)
	assert_eq(camera.limit_right, 1152)
	assert_eq(camera.limit_bottom, 1152)
	assert_eq(world.field.grid_width, 64)
	assert_almost_eq(world.field.cell_size, 32.0, 0.0001)

	var combinations: int = 0
	for viewport_size: Vector2 in VIEWPORTS:
		# stretch_mode=canvas_items + aspect=expand keeps base 720 height or expands width/height.
		var scale_factor: float = minf(viewport_size.x / 1280.0, viewport_size.y / 720.0)
		var canvas_size: Vector2 = viewport_size / scale_factor
		var half_visible: Vector2 = (canvas_size / camera.zoom) * 0.5
		for hx: float in HERO_AXES:
			for hy: float in HERO_AXES:
				for shake: Vector2 in SHAKE_OFFSETS:
					combinations += 1
					var raw_center: Vector2 = Vector2(hx, hy) + camera.position
					var clamped_x: float = clampf(
						raw_center.x,
						float(camera.limit_left) + half_visible.x,
						float(camera.limit_right) - half_visible.x
					)
					var clamped_y: float = clampf(
						raw_center.y,
						float(camera.limit_top) + half_visible.y,
						float(camera.limit_bottom) - half_visible.y
					)
					var visible_center: Vector2 = Vector2(clamped_x, clamped_y) + shake
					var visible_rect: Rect2 = Rect2(
						visible_center - half_visible,
						half_visible * 2.0
					)
					assert_true(
						ground_rect.encloses(visible_rect),
						"Ground must enclose visible camera rect: " + str(visible_rect)
					)
	assert_eq(combinations, 135)


func test_out_of_grid_shader_masks_bloom_clamp_sampling() -> void:
	var shader_code: String = FileAccess.get_file_as_string(
		"res://assets/shaders/living_meadow.gdshader"
	)
	assert_string_contains(shader_code, "sample_bloom(")
	assert_string_contains(shader_code, "inside_grid")
	var field: BloomField = add_scene("res://game/bloom/bloom_field.tscn") as BloomField
	field.set_process(false)
	# Bloom grid cells stay strictly 64x64 (±1024); decorative Ground beyond ±1024 cannot bloom.
	assert_false(field.valid(field.world_cell(Vector2(-1030.0, 0.0))))
	assert_false(field.valid(field.world_cell(Vector2(1030.0, 0.0))))
	assert_false(field.valid(field.world_cell(Vector2(0.0, -1030.0))))
	assert_false(field.valid(field.world_cell(Vector2(0.0, 1030.0))))
	assert_false(field.is_flower(Vector2(-1100.0, -1100.0)))


func _polygon_bounds(points: PackedVector2Array) -> Rect2:
	var bounds: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		bounds = bounds.expand(point)
	return bounds
