class_name SeededRng
extends RefCounted
## 确定性随机工具类与核心数值纯函数。

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(initial_seed: int = 1) -> void:
	init_with_seed(initial_seed)


func init_with_seed(seed_value: int) -> void:
	_rng.seed = seed_value


## Keep the factory free of self-typed references: compiled exports otherwise
## retain this script at shutdown. Callers cast the returned instance to SeededRng.
func derive(salt: String) -> RefCounted:
	var factory: GDScript = get_script() as GDScript
	var child: RefCounted = factory.new() as RefCounted
	var combined: int = hash(str(_rng.seed) + ":" + salt)
	child.init_with_seed(combined)
	return child


func randf() -> float:
	return _rng.randf()


func randf_range(low: float, high: float) -> float:
	return _rng.randf_range(low, high)


func randi_range(low: int, high: int) -> int:
	return _rng.randi_range(low, high)


func pick_weighted_index(weights: PackedFloat32Array) -> int:
	if weights.is_empty():
		return -1
	var total: float = 0.0
	for w in weights:
		if w > 0.0:
			total += w
	if total <= 0.0:
		return 0
	var roll: float = _rng.randf() * total
	var accum: float = 0.0
	for i in range(weights.size()):
		var w: float = weights[i]
		if w <= 0.0:
			continue
		accum += w
		if roll <= accum:
			return i
	return weights.size() - 1


static func xp_for_level(level: int) -> int:
	return maxi(1, 15 + (level - 1) * 12)


static func compute_effective_radius(
		fuel: float,
		max_fuel: float,
		min_radius: float,
		base_radius: float,
		radius_multiplier: float
) -> float:
	var ratio: float = clampf(fuel / maxf(max_fuel, 0.001), 0.0, 1.0)
	var upper: float = maxf(min_radius, base_radius * radius_multiplier)
	return lerpf(min_radius, upper, ratio)
