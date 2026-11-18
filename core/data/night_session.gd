class_name NightSession
extends RefCounted
## 单局数据与构筑规则（1 本命灯技 + 4 主动灯术 + 6 被动有限牌库 + 觉醒契机 + 慢热高爽曲线）。

const MAX_ACTIVE_ARTS: int = 4
const MAX_SYNERGY_WICKS: int = 6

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
var pending_catalysts: int = 0
var opening_catalyst: bool = false
var pinnacle_power: int = 0
var pinnacle_haste: int = 0
var bonus_stardust: int = 0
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
var signature_id: String = ""
var signature_rank: int = 1
var signature_awakened: bool = false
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
	signature_id = str(character.get("signature", "sig_ying"))
	signature_rank = 1
	signature_awakened = false
	arts.clear()
	wicks.clear()
	awakened.clear()
	health = max_health()
	fuel = max_fuel()
	rerolls = 1 + floori(float(building("clock")) / 3.0)


func signature_entry() -> Dictionary:
	return content.find_entry(content.signatures, signature_id) if content != null else {}


func signature_power(sig_rank: int, evolved: bool) -> float:
	var sig: Dictionary = signature_entry()
	var base_dmg: float = float(sig.get("damage", 16.0))
	var power: float = base_dmg * (1.0 + (sig_rank - 1) * content.art_rank_power_gain) \
		* brightness() * power_multiplier()
	return power * 1.95 if evolved else power


func signature_cooldown(sig_rank: int, evolved: bool) -> float:
	if signature_id == "sig_ying" and evolved:
		return 0.16
	var sig: Dictionary = signature_entry()
	var base_cd: float = float(sig.get("cooldown", 1.0))
	var rank_scale: float = maxf(0.68, 1.0 - 0.07 * maxi(0, sig_rank - 1))
	var evo_scale: float = content.awakened_cooldown_multiplier if evolved else 1.0
	return base_cd * rank_scale * evo_scale * cooldown_multiplier()


func can_awaken_signature() -> bool:
	if signature_rank < 5 or signature_awakened:
		return false
	var sig: Dictionary = signature_entry()
	if sig.is_empty():
		return false
	var paired_wick: String = str(sig.get("wick", ""))
	if not paired_wick.is_empty() and rank(paired_wick) > 0:
		return true
	var owned_tags: Array[String] = active_synergy_tags()
	var sig_tags: Variant = sig.get("tags", [])
	if sig_tags is Array:
		for item: Variant in sig_tags:
			if owned_tags.has(str(item)):
				return true
	return false


func building(id: String) -> int:
	return int(buildings.get(id, 0))


func rank(id: String) -> int:
	return wicks.get(id, 0)


func wick_max_rank(id: String) -> int:
	var entry: Dictionary = content.find_entry(content.wicks, id) if content != null else {}
	return int(entry.get("max_rank", 5)) if not entry.is_empty() else 5


func max_health() -> float:
	return float(character.get("health", 100.0)) \
		+ (rank("hearth") + rank("regen")) * 20.0 + building("clinic") * 6.0


func health_regen() -> float:
	return 0.8 * rank("regen")


func lifesteal_heal() -> float:
	return 1.5 * rank("lifesteal")


func lifesteal_boss_chance() -> float:
	return minf(0.5, 0.08 * rank("lifesteal"))


func armor_reduction() -> float:
	var r: int = rank("armor")
	return 0.0 if r <= 0 else minf(0.55, 0.10 + 0.08 * (r - 1))


func thorns_damage() -> float:
	return 18.0 * rank("armor") * brightness()


func barrier_max_shield() -> float:
	var r: int = rank("barrier")
	return 0.0 if r <= 0 else (18.0 + 14.0 * (r - 1))


func barrier_recharge_delay() -> float:
	var base: float = content.barrier_recharge_delay if content != null else 6.0
	return maxf(3.5, base - 0.5 * maxi(0, rank("barrier") - 1))


func pickup_magnet_multiplier() -> float:
	return 1.0 + 0.12 * rank("bottle")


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


func skill_area_multiplier(has_tong_hu_shield: bool = false,
		has_radiant_shield: bool = false) -> float:
	var mult: float = 1.0 if str(character.get("id", "")) == "xing_chuan" \
		else (1.0 + scope_bonus())
	if str(character.get("id", "")) == "tong_hu" and has_tong_hu_shield:
		mult *= 1.15
	if has_radiant_shield:
		mult *= 1.30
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
	return (1 if r >= 1 else 0) + (1 if r >= 3 else 0) + (1 if r >= 5 else 0)


func beacon_limit(art_rank: int = 1) -> int:
	var base: int = content.beacon_base_limit if content != null else 3
	return base + (1 if art_rank >= 3 else 0) + (1 if art_rank >= 5 else 0) + extra_projectiles()


func pierce_bonus() -> int:
	var r: int = rank("scope")
	return (1 if r >= 1 else 0) + (1 if r >= 3 else 0) + (1 if r >= 5 else 0)


func burn_chance() -> float:
	var r: int = rank("burn")
	return 0.0 if r <= 0 else minf(0.65, 0.10 + 0.10 * r)


func burn_damage_multiplier() -> float:
	return 1.0 + 0.20 * maxi(0, rank("burn") - 1)


func pull_bonus() -> float:
	return 0.25 * rank("pull")


func haste_bonus() -> float:
	var r: int = rank("haste")
	var base_haste: float = 0.0 if r <= 0 else (0.12 + 0.10 * (r - 1))
	return base_haste + 0.06 * pinnacle_haste


func haste_refund_chance() -> float:
	var r: int = rank("haste")
	return 0.0 if r <= 0 else (0.05 + 0.10 * r)


func guard_shield_amount() -> float:
	var r: int = rank("guard")
	return 0.0 if r <= 0 else (12.0 + 8.0 * (r - 1))


func guard_speed_duration() -> float:
	var r: int = rank("guard")
	return 0.0 if r <= 0 else (2.5 + 0.5 * (r - 1))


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


func enemy_health_multiplier(is_boss: bool = false) -> float:
	var p: float = clampf(dawn / 0.8, 0.0, 1.25)
	var curve: float = 1.0 + 1.1 * p + 2.7 * p * p
	var boss_mult: float = 1.55 if is_boss else 1.0
	return curve * boss_mult * (1.0 + float(depth - 1) * 0.22)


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
	if for_level <= 1:
		return 18
	if for_level <= 6:
		var d1: float = float(for_level - 1)
		return floori(18.0 + 22.0 * d1 + 6.0 * d1 * d1)
	if for_level <= 14:
		var d2: float = float(for_level - 6)
		return floori(278.0 + 68.0 * d2 + 14.0 * d2 * d2)
	return floori(1718.0 * pow(1.22, float(for_level - 14)))


func add_xp(amount: int) -> void:
	xp += maxi(0, roundi(amount * experience_multiplier()))
	while xp >= xp_required(level):
		xp -= xp_required(level)
		level += 1
		pending_levels += 1


func experience_multiplier() -> float:
	var gain: float = content.bottle_experience_gain if content != null else 0.18
	return 1.0 + rank("bottle") * gain


func power_multiplier() -> float:
	var split_r: int = rank("split")
	var split_bonus: float = 0.08 * maxi(0, split_r - 1)
	return 1.0 + rank("ribbon") * content.ribbon_power_gain \
		+ split_bonus + 0.08 * pinnacle_power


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
	var evo_mult: float = content.awakened_cooldown_multiplier if evolved else 1.0
	return float(art.cooldown) * evo_mult * cooldown_multiplier()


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
	var owned_tags: Array[String] = active_synergy_tags()
	if signature_rank < 5:
		var sig_entry: Dictionary = signature_entry()
		if not sig_entry.is_empty():
			var sig_rem: int = 5 - signature_rank
			var sig_card: Dictionary = sig_entry.duplicate(true)
			sig_card["kind"] = "signature"
			sig_card["is_new"] = false
			pool.append(sig_card)
			weights.append(1.35 * (0.7 + 0.06 * sig_rem))
	for art: Dictionary in content.arts:
		var id: String = str(art.id)
		var current_rank: int = arts.get(id, 0)
		var remaining_cards: int = 5 - current_rank
		if remaining_cards > 0 and (arts.has(id) or arts.size() < MAX_ACTIVE_ARTS):
			var card: Dictionary = art.duplicate(true)
			card["kind"] = "art"
			card["is_new"] = not arts.has(id)
			var weight: float = (1.45 if arts.has(id) else 1.10) \
				* (0.7 + 0.06 * remaining_cards)
			var art_tags: Variant = art.get("tags", [])
			if art_tags is Array:
				for t: Variant in art_tags:
					if owned_tags.has(str(t)):
						weight += 0.25
			pool.append(card)
			weights.append(weight)
	for wick: Dictionary in content.wicks:
		var id: String = str(wick.id)
		var cap: int = int(wick.get("max_rank", 5))
		var remaining_cards: int = cap - rank(id)
		if remaining_cards > 0 and (wicks.has(id) or wicks.size() < MAX_SYNERGY_WICKS):
			var card: Dictionary = wick.duplicate(true)
			card["kind"] = "wick"
			card["is_new"] = not wicks.has(id)
			var weight: float = (1.15 if wicks.has(id) else 0.95) \
				* (0.7 + 0.06 * remaining_cards)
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
	_append_pinnacle_fallbacks(result)
	return result.slice(0, 3)


func catalyst_choices() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if can_awaken_signature():
		var sig: Dictionary = signature_entry().duplicate(true)
		sig["kind"] = "sig_awaken"
		sig["is_new"] = false
		sig["description"] = str(sig.get("awaken_description", sig.get("description", "")))
		result.append(sig)
	for art: Dictionary in content.arts:
		if can_awaken_art(art):
			var evolution: Dictionary = art.duplicate(true)
			evolution["kind"] = "awaken"
			evolution["is_new"] = false
			evolution["description"] = str(art.get("awaken_description", art.description))
			result.append(evolution)
	if result.size() < 3:
		var skill_pool: Array[Dictionary] = []
		var skill_weights: PackedFloat32Array = PackedFloat32Array()
		if signature_rank < 5:
			var sig_up: Dictionary = signature_entry()
			if not sig_up.is_empty():
				var scard: Dictionary = sig_up.duplicate(true)
				scard["kind"] = "signature"
				scard["is_new"] = false
				skill_pool.append(scard)
				skill_weights.append(2.2)
		for art: Dictionary in content.arts:
			var id: String = str(art.id)
			if arts.has(id) and arts[id] < 5:
				var card: Dictionary = art.duplicate(true)
				card["kind"] = "art"
				card["is_new"] = false
				skill_pool.append(card)
				skill_weights.append(2.5)
			elif not arts.has(id) and arts.size() < MAX_ACTIVE_ARTS:
				var new_card: Dictionary = art.duplicate(true)
				new_card["kind"] = "art"
				new_card["is_new"] = true
				skill_pool.append(new_card)
				skill_weights.append(1.1)
		while result.size() < 3 and not skill_pool.is_empty():
			var idx: int = _pick_weighted_index(skill_weights)
			result.append(skill_pool[idx])
			skill_pool.remove_at(idx)
			skill_weights.remove_at(idx)
	if result.size() < 3:
		var wick_pool: Array[Dictionary] = []
		var wick_weights: PackedFloat32Array = PackedFloat32Array()
		for wick: Dictionary in content.wicks:
			var wid: String = str(wick.id)
			var cap: int = int(wick.get("max_rank", 5))
			if rank(wid) < cap and (wicks.has(wid) or wicks.size() < MAX_SYNERGY_WICKS):
				var wcard: Dictionary = wick.duplicate(true)
				wcard["kind"] = "wick"
				wcard["is_new"] = not wicks.has(wid)
				var w: float = 1.2 if wicks.has(wid) else 0.9
				for aid: String in arts:
					if arts[aid] >= 5 and not awakened.has(aid):
						var a_entry: Dictionary = content.find_entry(content.arts, aid)
						if str(a_entry.get("wick", "")) == wid:
							w += 3.0
				wick_pool.append(wcard)
				wick_weights.append(w)
		while result.size() < 3 and not wick_pool.is_empty():
			var widx: int = _pick_weighted_index(wick_weights)
			result.append(wick_pool[widx])
			wick_pool.remove_at(widx)
			wick_weights.remove_at(widx)
	_append_pinnacle_fallbacks(result)
	return result.slice(0, 3)


func _append_pinnacle_fallbacks(result: Array[Dictionary]) -> void:
	if result.size() < 3 and (health < max_health() - 1.0 or fuel < max_fuel() - 5.0):
		result.append({"id": "heal", "name": "暖光", "icon": "♥",
			"kind": "restore", "is_new": false, "tags": ["guard"],
			"description": "回复 35 生命与灯火"})
	var boons: Array[Dictionary] = [
		{"id": "boon_power", "name": "余烬增幅", "icon": "✦",
			"kind": "boon", "is_new": false, "tags": ["burn"], "description": "全伤害 +8%"},
		{"id": "boon_haste", "name": "星轨提速", "icon": "⚡",
			"kind": "boon", "is_new": false, "tags": ["haste"], "description": "技能急速 +6%"},
		{"id": "boon_dust", "name": "凝结星砂", "icon": "★",
			"kind": "boon", "is_new": false, "tags": ["link"], "description": "本局额外星砂 +12"},
	]
	var b_idx: int = 0
	while result.size() < 3 and b_idx < boons.size():
		result.append(boons[b_idx])
		b_idx += 1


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
		"signature":
			signature_rank = mini(5, signature_rank + 1)
		"sig_awaken":
			signature_awakened = true
		"art":
			if arts.has(id) or arts.size() < MAX_ACTIVE_ARTS:
				arts[id] = mini(5, arts.get(id, 0) + 1)
		"wick":
			var cap: int = wick_max_rank(id)
			if wicks.has(id) or wicks.size() < MAX_SYNERGY_WICKS:
				wicks[id] = mini(cap, rank(id) + 1)
				if id in ["hearth", "regen"]:
					health = minf(max_health(), health + 20.0)
		"awaken":
			awakened[id] = true
		"lens":
			lens = id
		"restore":
			health = minf(max_health(), health + 35.0)
			fuel = minf(max_fuel(), fuel + 35.0)
		"boon":
			match id:
				"boon_power":
					pinnacle_power += 1
				"boon_haste":
					pinnacle_haste += 1
				"boon_dust":
					bonus_stardust += 12
	if opening_catalyst:
		pending_catalysts = maxi(0, pending_catalysts - 1)
		opening_catalyst = false
	else:
		pending_levels = maxi(0, pending_levels - 1)


func reward(victory: bool) -> int:
	var loop_bonus: float = mini(40, loops * 4)
	var base: float = 10.0 + 0.3 * pow(float(kills), 0.8) + maxf(40.0 * max_bloom, loop_bonus)
	base += 30.0 if victory else 0.0
	var scaled: int = maxi(1, roundi(base * (1.0 + 0.2 * (depth - 1)) \
		* (2.2 if long_night else 1.0) * (1.0 if victory else maxf(0.15, dawn * 0.6))))
	return scaled + bonus_stardust
