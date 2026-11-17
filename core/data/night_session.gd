class_name NightSession
extends RefCounted
## 单局数据与构筑规则，不写入永久存档。

var content: NightContent
var character: Dictionary = {}
var map_id: String = "meadow"
var depth: int = 1
var long_night: bool = false
var seed_value: int = 1
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var elapsed: float = 0.0
var dawn: float = 0.0
var health: float = 100.0
var fuel: float = 100.0
var charge: float = 0.0
var level: int = 1
var xp: int = 0
var pending_levels: int = 0
var kills: int = 0
var loops: int = 0
var max_bloom: float = 0.0
var revives: int = 0
var rerolls: int = 1
var boss_spawned: bool = false
var boss_defeated: bool = false
var bosses_defeated: int = 0
var settled: bool = false
var earned: int = 0
var arts: Dictionary[String, int] = {}
var wicks: Dictionary[String, int] = {}
var awakened: Dictionary[String, bool] = {}
var buildings: Dictionary = {}
var lens: String = ""


func setup(data: NightContent, hero: String, meta: Dictionary, run_seed: int) -> void:
	content = data
	character = data.find_entry(data.characters, hero)
	if character.is_empty():
		character = data.characters[0]
	buildings = meta.duplicate(true)
	seed_value = run_seed
	rng.seed = run_seed
	arts[str(character.art)] = 1
	health = max_health()
	fuel = max_fuel()
	rerolls = 1 + floori(float(building("clock")) / 3.0)


func building(id: String) -> int:
	return int(buildings.get(id, 0))


func rank(id: String) -> int:
	return wicks.get(id, 0)


func max_health() -> float:
	return float(character.get("health", 100.0)) + rank("hearth") * 20.0 + building("clinic") * 6.0


func max_fuel() -> float:
	return 100.0 + rank("oil") * 15.0 + building("oil") * 5.0


func radius() -> float:
	var lens_mult: float = 1.3 if lens == "wide" else (0.8 if lens == "focus" else 1.0)
	var base: float = float(character.get("radius", 200.0))
	return base * (0.4 + 0.6 * sqrt(clampf(fuel / max_fuel(), 0.0, 1.0))) * lens_mult \
		* (1.0 + rank("long_wick") * 0.08 + building("lamp") * 0.03)


func brightness() -> float:
	var lens_mult: float = 0.85 if lens == "wide" else (1.4 if lens == "focus" else 1.0)
	return float(character.get("brightness", 1.0)) * lens_mult \
		* (1.0 + rank("glass") * 0.1 + building("glass") * 0.03)


func speed() -> float:
	return float(character.get("speed", 180.0)) * (1.0 + rank("wind") * 0.06)


func bloom_speed() -> float:
	var hero_mult: float = 1.4 if str(character.id) == "hua_ling" else 1.0
	return brightness() * hero_mult * (1.0 + rank("shears") * 0.12 + building("flower") * 0.03)


func trail_duration() -> float:
	var hero_bonus: float = 1.5 if str(character.id) == "tong_hu" else 0.0
	return content.trail_seconds + rank("chart") * 0.4 + building("workshop") * 0.1 \
		+ hero_bonus - (0.5 if depth >= 7 else 0.0)


static func xp_required(for_level: int) -> int:
	return floori(5.0 + 8.0 * for_level + 0.6 * for_level * for_level)


func add_xp(amount: int) -> void:
	xp += maxi(0, roundi(amount * experience_multiplier()))
	while xp >= xp_required(level):
		xp -= xp_required(level)
		level += 1
		pending_levels += 1


func experience_multiplier() -> float:
	return 1.0 + rank("bottle") * content.bottle_experience_gain


func power_multiplier() -> float:
	return 1.0 + rank("ribbon") * content.ribbon_power_gain


func cooldown_multiplier() -> float:
	return 1.0 - rank("bell") * content.bell_cooldown_reduction


## Base weapon power before temporary ultimate and flower-ground bonuses.
func weapon_power(art: Dictionary, art_rank: int, evolved: bool) -> float:
	var power: float = float(art.damage) * (1.0 + (art_rank - 1) * content.art_rank_power_gain) \
		* brightness() * power_multiplier()
	return power * content.awakened_power_multiplier if evolved else power


func weapon_cooldown(art: Dictionary, evolved: bool) -> float:
	if str(art.id) == "firefly" and evolved:
		return content.river_interval
	return float(art.cooldown) * cooldown_multiplier()


func advance_dawn(delta: float, bloom_ratio: float) -> void:
	elapsed += delta
	max_bloom = maxf(max_bloom, bloom_ratio)
	if boss_spawned and not boss_defeated:
		return
	var duration: float = content.night_seconds * (2.0 if long_night else 1.0)
	var limit: float = 1.0 if boss_defeated else 0.8
	if long_night and bosses_defeated == 0:
		limit = 0.4
	dawn = minf(limit, dawn + delta * (1.0 + 1.5 * bloom_ratio) / duration)


func choices() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var result: Array[Dictionary] = []
	for art: Dictionary in content.arts:
		var id: String = str(art.id)
		var current: int = arts.get(id, 0)
		if current >= 5 and rank(str(art.wick)) > 0 and not awakened.has(id):
			var evolution: Dictionary = art.duplicate()
			evolution["kind"] = "awaken"
			evolution["description"] = str(art.get("awaken_description", art.description))
			result.append(evolution)
			break
	for art: Dictionary in content.arts:
		var id: String = str(art.id)
		if arts.get(id, 0) < 5 and (arts.has(id) or arts.size() < 4):
			var card: Dictionary = art.duplicate()
			card["kind"] = "art"
			pool.append(card)
	for wick: Dictionary in content.wicks:
		var id: String = str(wick.id)
		if rank(id) < 5 and (wicks.has(id) or wicks.size() < 4):
			var card: Dictionary = wick.duplicate()
			card["kind"] = "wick"
			pool.append(card)
	if level in [5, 15, 25]:
		for id: String in ["wide", "focus"]:
			if lens != id:
				pool.append({"id": id, "kind": "lens", "icon": "◇",
					"name": "散光镜" if id == "wide" else "聚光镜",
					"description": "光域 +30% / 亮度 -15%" if id == "wide" \
					else "光域 -20% / 亮度 +40%"})
	while result.size() < 3 and not pool.is_empty():
		var index: int = rng.randi_range(0, pool.size() - 1)
		result.append(pool[index])
		pool.remove_at(index)
	if result.size() < 3:
		result.append({"id": "heal", "name": "暖光", "icon": "♥",
			"kind": "restore", "description": "回复 30 生命与灯火"})
	return result


func apply_choice(card: Dictionary) -> void:
	var id: String = str(card.get("id", ""))
	match str(card.get("kind", "")):
		"art":
			if arts.has(id) or arts.size() < 4:
				arts[id] = mini(5, arts.get(id, 0) + 1)
		"wick":
			if wicks.has(id) or wicks.size() < 4:
				wicks[id] = mini(5, rank(id) + 1)
				if id == "hearth":
					health = minf(max_health(), health + 20.0)
		"awaken":
			awakened[id] = true
		"lens":
			lens = id
		"restore":
			health = minf(max_health(), health + 30.0)
			fuel = minf(max_fuel(), fuel + 30.0)
	pending_levels = maxi(0, pending_levels - 1)


func reward(victory: bool) -> int:
	var base: float = 10.0 + 0.3 * pow(float(kills), 0.8) + 40.0 * max_bloom
	base += 30.0 if victory else 0.0
	return maxi(1, roundi(base * (1.0 + 0.2 * (depth - 1)) \
		* (2.2 if long_night else 1.0) * (1.0 if victory else maxf(0.15, dawn * 0.6))))
