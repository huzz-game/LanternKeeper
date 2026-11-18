class_name NightSession
extends RefCounted
## 单局数据与构筑规则，不写入永久存档。

const MAX_ACTIVE_ARTS: int = 4
const MAX_SYNERGY_WICKS: int = 4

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


func wick_max_rank(id: String) -> int:
	var entry: Dictionary = content.find_entry(content.wicks, id) if content != null else {}
	return int(entry.get("max_rank", 3)) if not entry.is_empty() else 5


func max_health() -> float:
	return float(character.get("health", 100.0)) + rank("hearth") * 20.0 + building("clinic") * 6.0


func max_fuel() -> float:
	return 100.0 + rank("oil") * 15.0 + building("oil") * 5.0


func scope_bonus() -> float:
	return rank("scope") * 0.18 + rank("long_wick") * 0.08


func radius() -> float:
	var lens_mult: float = 1.3 if lens == "wide" else (0.8 if lens == "focus" else 1.0)
	var base: float = float(character.get("radius", 200.0))
	var scope_mult: float = 1.0 if str(character.get("id", "")) == "xing_chuan" \
		else (1.0 + scope_bonus())
	return base * (0.4 + 0.6 * sqrt(clampf(fuel / max_fuel(), 0.0, 1.0))) * lens_mult \
		* scope_mult * (1.0 + building("lamp") * 0.03)


func skill_area_multiplier(has_tong_hu_shield: bool = false) -> float:
	var mult: float = 1.0 if str(character.get("id", "")) == "xing_chuan" \
		else (1.0 + scope_bonus())
	if str(character.get("id", "")) == "tong_hu" and has_tong_hu_shield:
		mult *= 1.15
	return mult


func brightness() -> float:
	var lens_mult: float = 0.85 if lens == "wide" else (1.4 if lens == "focus" else 1.0)
	return float(character.get("brightness", 1.0)) * lens_mult \
		* (1.0 + rank("glass") * 0.1 + building("glass") * 0.03)


func speed() -> float:
	return float(character.get("speed", 180.0)) * (1.0 + rank("wind") * 0.06)


func bloom_speed() -> float:
	return brightness() * (1.0 + rank("shears") * 0.12 + building("flower") * 0.03)


func trail_duration() -> float:
	var hero_bonus: float = 1.5 if str(character.get("id", "")) == "tong_hu" else 0.0
	return content.trail_seconds + rank("chart") * 0.4 + building("workshop") * 0.1 \
		+ hero_bonus - (0.5 if depth >= 7 else 0.0)


func beacon_duration() -> float:
	return content.beacon_lifetime + building("workshop") * 0.2


func extra_projectiles() -> int:
	var r: int = rank("split")
	return (1 if r >= 1 else 0) + (1 if r >= 3 else 0)


func beacon_limit(art_rank: int = 1) -> int:
	var base: int = content.beacon_base_limit if content != null else 3
	return base + (1 if art_rank >= 3 else 0) + (1 if art_rank >= 5 else 0) + extra_projectiles()


func pierce_bonus() -> int:
	return 1 if rank("scope") > 0 else 0


func burn_chance() -> float:
	var r: int = rank("burn")
	return 0.0 if r <= 0 else minf(0.5, 0.10 + 0.10 * r)


func pull_bonus() -> float:
	return 0.25 * rank("pull")


func haste_bonus() -> float:
	var r: int = rank("haste")
	return 0.0 if r <= 0 else (0.12 + 0.10 * (r - 1))


func haste_refund_chance() -> float:
	var r: int = rank("haste")
	return 0.0 if r <= 0 else (0.05 + 0.10 * r)


func guard_shield_amount() -> float:
	var r: int = rank("guard")
	return 0.0 if r <= 0 else (12.0 + 8.0 * (r - 1))


func ah_ying_proc_chance() -> float:
	return minf(0.55, 0.18 + 0.015 * maxi(0, level - 1))


func ah_ying_spark_damage() -> float:
	return (10.0 + 3.0 * level) * brightness()


func hua_ling_wave_damage() -> float:
	return (22.0 + 4.5 * level) * brightness()


func xing_chuan_crit_chance() -> float:
	return minf(0.65, 0.20 + 0.02 * maxi(0, level - 1))


func xing_chuan_crit_multiplier() -> float:
	return 1.6 + maxf(0.0, scope_bonus()) * 1.5


func tong_hu_max_shield() -> float:
	return 25.0 + 5.0 * maxi(0, level - 1)


func active_synergy_tags() -> Array[String]:
	var seen: Dictionary[String, bool] = {}
	var ordered: Array[String] = []
	for wid: String in wicks:
		var entry: Dictionary = content.find_entry(content.wicks, wid)
		var raw_tags: Variant = entry.get("tags", [])
		if raw_tags is Array:
			for item: Variant in raw_tags:
				var tag: String = str(item)
				if not tag.is_empty() and not seen.has(tag):
					seen[tag] = true
					ordered.append(tag)
	return ordered


func can_awaken_art(art: Dictionary) -> bool:
	var id: String = str(art.get("id", ""))
	if arts.get(id, 0) < 5 or awakened.has(id):
		return false
	var paired_wick: String = str(art.get("wick", ""))
	if not paired_wick.is_empty() and rank(paired_wick) > 0:
		return true
	var owned_tags: Array[String] = active_synergy_tags()
	var art_tags: Variant = art.get("tags", [])
	if art_tags is Array:
		for item: Variant in art_tags:
			if owned_tags.has(str(item)):
				return true
	return false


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
	var split_r: int = rank("split")
	var split_bonus: float = 0.08 * maxi(0, split_r - 1)
	return 1.0 + rank("ribbon") * content.ribbon_power_gain + split_bonus


func cooldown_multiplier() -> float:
	var haste_mult: float = 1.0 / (1.0 + haste_bonus())
	return maxf(0.35, (1.0 - rank("bell") * content.bell_cooldown_reduction) * haste_mult)


## Base weapon power before temporary ultimate bonuses.
func weapon_power(art: Dictionary, art_rank: int, evolved: bool) -> float:
	var power: float = float(art.damage) * (1.0 + (art_rank - 1) * content.art_rank_power_gain) \
		* brightness() * power_multiplier()
	if str(art.get("id", "")) == "beacon":
		power *= 1.0 + building("flower") * 0.04
	return power * content.awakened_power_multiplier if evolved else power


func weapon_cooldown(art: Dictionary, evolved: bool) -> float:
	if str(art.id) == "firefly" and evolved:
		return content.river_interval
	return float(art.cooldown) * cooldown_multiplier()


func advance_dawn(delta: float, bonus_ratio: float = 0.0) -> void:
	elapsed += delta
	max_bloom = maxf(max_bloom, bonus_ratio)
	if boss_spawned and not boss_defeated:
		return
	var duration: float = content.night_seconds * (2.0 if long_night else 1.0)
	var limit: float = 1.0 if boss_defeated else 0.8
	if long_night and bosses_defeated == 0:
		limit = 0.4
	dawn = minf(limit, dawn + delta * (1.0 + 1.5 * bonus_ratio) / duration)


func choices() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var weights: PackedFloat32Array = PackedFloat32Array()
	var result: Array[Dictionary] = []
	for art: Dictionary in content.arts:
		if can_awaken_art(art):
			var evolution: Dictionary = art.duplicate(true)
			evolution["kind"] = "awaken"
			evolution["description"] = str(art.get("awaken_description", art.description))
			result.append(evolution)
	var owned_tags: Array[String] = active_synergy_tags()
	for art: Dictionary in content.arts:
		var id: String = str(art.id)
		if arts.get(id, 0) < 5 and (arts.has(id) or arts.size() < MAX_ACTIVE_ARTS):
			var card: Dictionary = art.duplicate(true)
			card["kind"] = "art"
			var weight: float = 1.45 if arts.has(id) else 1.15
			var art_tags: Variant = art.get("tags", [])
			if art_tags is Array:
				for t: Variant in art_tags:
					if owned_tags.has(str(t)):
						weight += 0.25
			pool.append(card)
			weights.append(weight)
	for wick: Dictionary in content.wicks:
		var id: String = str(wick.id)
		var cap: int = int(wick.get("max_rank", 3))
		if rank(id) < cap and (wicks.has(id) or wicks.size() < MAX_SYNERGY_WICKS):
			var card: Dictionary = wick.duplicate(true)
			card["kind"] = "wick"
			var weight: float = 1.1 if wicks.has(id) else 0.95
			for aid: String in arts:
				var art_entry: Dictionary = content.find_entry(content.arts, aid)
				if str(art_entry.get("wick", "")) == id:
					weight += 0.35
			pool.append(card)
			weights.append(weight)
	while result.size() < 3 and not pool.is_empty():
		var index: int = _pick_weighted_index(weights)
		result.append(pool[index])
		pool.remove_at(index)
		weights.remove_at(index)
	if result.size() < 3:
		result.append({"id": "heal", "name": "暖光", "icon": "♥",
			"kind": "restore", "tags": ["guard"], "description": "回复 30 生命与灯火"})
	return result.slice(0, 3)


func _pick_weighted_index(weights: PackedFloat32Array) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += maxf(0.01, w)
	var roll: float = rng.randf_range(0.0, total)
	var accum: float = 0.0
	for i: int in range(weights.size()):
		accum += maxf(0.01, weights[i])
		if roll <= accum:
			return i
	return maxi(0, weights.size() - 1)


func apply_choice(card: Dictionary) -> void:
	var id: String = str(card.get("id", ""))
	match str(card.get("kind", "")):
		"art":
			if arts.has(id) or arts.size() < MAX_ACTIVE_ARTS:
				arts[id] = mini(5, arts.get(id, 0) + 1)
		"wick":
			var cap: int = wick_max_rank(id)
			if wicks.has(id) or wicks.size() < MAX_SYNERGY_WICKS:
				wicks[id] = mini(cap, rank(id) + 1)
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
	var loop_bonus: float = mini(40, loops * 4)
	var base: float = 10.0 + 0.3 * pow(float(kills), 0.8) + maxf(40.0 * max_bloom, loop_bonus)
	base += 30.0 if victory else 0.0
	return maxi(1, roundi(base * (1.0 + 0.2 * (depth - 1)) \
		* (2.2 if long_night else 1.0) * (1.0 if victory else maxf(0.15, dawn * 0.6))))
