class_name LightRadius
extends Area2D
## 守夜提灯核心组件：管理灯油消耗、有效光圈半径、视野点光源与光暗易伤判定。

signal fuel_changed(current_fuel: float, max_fuel: float, current_radius: float)
signal radius_changed(new_radius: float)

const RING_SEGMENTS: int = 36
const LIGHT_TEXTURE_RADIUS: float = 128.0

@export var base_radius: float = 220.0
@export var min_radius: float = 90.0
@export var max_fuel: float = 100.0
@export var fuel_decay_per_sec: float = 1.8
@export var auto_decay: bool = true

var current_fuel: float = 100.0
var radius_multiplier: float = 1.0
var decay_multiplier: float = 1.0

var _effective_radius: float = 220.0
var _lit_enemies: Dictionary[int, Node] = {}

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _point_light: PointLight2D = $PointLight2D
@onready var _ring_line: Line2D = $RingLine


func _ready() -> void:
	current_fuel = max_fuel
	_recompute_radius(true)


func _process(delta: float) -> void:
	if auto_decay:
		step_decay(delta)


func configure(base_rad: float, min_rad: float, max_fuel_val: float, decay_rate: float) -> void:
	base_radius = maxf(20.0, base_rad)
	min_radius = clampf(min_rad, 16.0, base_radius)
	max_fuel = maxf(1.0, max_fuel_val)
	fuel_decay_per_sec = maxf(0.0, decay_rate)
	current_fuel = max_fuel
	_recompute_radius(true)


func step_decay(delta: float) -> void:
	if delta <= 0.0 or fuel_decay_per_sec <= 0.0:
		return
	var prev_fuel: float = current_fuel
	current_fuel = maxf(0.0, current_fuel - fuel_decay_per_sec * decay_multiplier * delta)
	if not is_equal_approx(prev_fuel, current_fuel):
		_recompute_radius(true)


func add_fuel(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var raw_next: float = current_fuel + amount
	var overflow: float = maxf(0.0, raw_next - max_fuel)
	current_fuel = clampf(raw_next, 0.0, max_fuel)
	_recompute_radius(true)
	return overflow


func set_modifiers(rad_mult: float, decay_mult: float) -> void:
	radius_multiplier = maxf(0.5, rad_mult)
	decay_multiplier = maxf(0.25, decay_mult)
	_recompute_radius(true)


func get_effective_radius() -> float:
	return _effective_radius


func is_point_lit(world_pos: Vector2) -> bool:
	return global_position.distance_to(world_pos) <= _effective_radius


func _recompute_radius(emit_signals: bool) -> void:
	var prev_radius: float = _effective_radius
	_effective_radius = SeededRng.compute_effective_radius(
		current_fuel, max_fuel, min_radius, base_radius, radius_multiplier
	)
	if _collision_shape != null and _collision_shape.shape is CircleShape2D:
		(_collision_shape.shape as CircleShape2D).radius = _effective_radius
	if _point_light != null:
		_point_light.texture_scale = _effective_radius / LIGHT_TEXTURE_RADIUS
	_update_ring_points(_effective_radius)
	if emit_signals:
		fuel_changed.emit(current_fuel, max_fuel, _effective_radius)
		if absf(_effective_radius - prev_radius) > 0.05:
			radius_changed.emit(_effective_radius)


func _update_ring_points(radius: float) -> void:
	if _ring_line == null:
		return
	var pts := PackedVector2Array()
	pts.resize(RING_SEGMENTS + 1)
	for i in range(RING_SEGMENTS + 1):
		var angle: float = TAU * float(i) / float(RING_SEGMENTS)
		pts[i] = Vector2(cos(angle) * radius, sin(angle) * radius)
	_ring_line.points = pts


func _on_area_entered(area: Area2D) -> void:
	var hurtbox := area as Hurtbox
	if hurtbox == null or hurtbox.team != &"enemy":
		return
	var enemy: Node = area.get_parent()
	if enemy == null or not enemy.has_method(&"set_lit"):
		return
	_lit_enemies[enemy.get_instance_id()] = enemy
	enemy.call(&"set_lit", true)


func _on_area_exited(area: Area2D) -> void:
	var hurtbox := area as Hurtbox
	if hurtbox == null or hurtbox.team != &"enemy":
		return
	var enemy: Node = area.get_parent()
	if enemy == null:
		return
	_lit_enemies.erase(enemy.get_instance_id())
	if is_instance_valid(enemy) and enemy.has_method(&"set_lit"):
		enemy.call(&"set_lit", false)
