class_name NightSession
extends RefCounted
## 单局数据与构筑规则：
## - 18 项属性体系：3 基础属性（最大生命/攻击力/防御，随升级成长）+ 15 特质属性（仅靠卡牌/特性获取）
## - 三类局内卡牌：1 本命 + 4 主动灯术、6 槽机制灯芯、无槽位上限的特质属性卡
## - 全量战报统计：总伤害、分武器输出构成、承伤、治疗、护盾吸收。

const MAX_ACTIVE_ARTS: int = 4
const MAX_SYNERGY_WICKS: int = 6
const HP_PER_LEVEL: float = 15.0
const BASE_ATTACK: float = 20.0
const ATTACK_PER_LEVEL: float = 2.0
const BASE_DEFENSE: float = 5.0
const DEFENSE_PER_LEVEL: float = 1.5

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
var traits: Dictionary[String, int] = {}
var awakened: Dictionary[String, bool] = {}
var buildings: Dictionary = {}
var lens: String = ""

# 本局战报统计（驱动新版结算页「本夜战报」与「输出构成」）
var total_damage: float = 0.0
var damage_by_source: Dictionary[String, float] = {}
var damage_taken: float = 0.0
var total_healed: float = 0.0
var shield_absorbed: float = 0.0
var dodge_count: int = 0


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
	traits.clear()
	awakened.clear()
	total_damage = 0.0
	damage_by_source.clear()
	damage_taken = 0.0
	total_healed = 0.0
	shield_absorbed = 0.0
	dodge_count = 0
	health = max_health()
	fuel = energy_bar_cost()
	charge = energy_ratio() * (content.ultimate_charge if content != null else 300.0)
	rerolls = 1 + floori(float(building("clock")) / 3.0)


func signature_entry() -> Dictionary:
	return content.find_entry(content.signatures, signature_id) if content != null else {}


func is_trait_entry(entry: Dictionary) -> bool:
	return str(entry.get("category", "wick")) == "trait"


func is_trait_id(id: String) -> bool:
	var entry: Dictionary = content.find_entry(content.wicks, id) if content != null else {}
	return is_trait_entry(entry)


func signature_power(sig_rank: int, evolved: bool) -> float:
	var sig: Dictionary = signature_entry()
	var base_dmg: float = float(sig.get("damage", 16.0))
	var power: float = base_dmg * (1.0 + (sig_rank - 1) * content.art_rank_power_gain) \
		* attack_multiplier() * brightness() * power_multiplier()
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
	return signature_rank >= 5 and not signature_awakened and not signature_entry().is_empty()


func building(id: String) -> int:
	return int(buildings.get(id, 0))


func rank(id: String) -> int:
	return int(wicks.get(id, 0)) + int(traits.get(id, 0))


func wick_max_rank(id: String) -> int:
	var entry: Dictionary = content.find_entry(content.wicks, id) if content != null else {}
	return int(entry.get("max_rank", 5)) if not entry.is_empty() else 5


# ==================== 3 项基础属性（随等级自动成长） ====================

func max_health() -> float:
	return float(character.get("health", 100.0)) \
		+ HP_PER_LEVEL * float(maxi(0, level - 1)) \
		+ (rank("hearth") + rank("regen")) * 20.0 + building("clinic") * 6.0


func attack_power() -> float:
	return (BASE_ATTACK + ATTACK_PER_LEVEL * float(maxi(0, level - 1))) \
		* brightness() * power_multiplier()


func attack_multiplier() -> float:
	return (BASE_ATTACK + ATTACK_PER_LEVEL * float(maxi(0, level - 1))) / BASE_ATTACK


func defense_value() -> float:
	return BASE_DEFENSE + DEFENSE_PER_LEVEL * float(maxi(0, level - 1)) + rank("armor") * 16.0


func armor_reduction() -> float:
	var def_val: float = maxf(0.0, defense_value())
	return def_val / (def_val + 100.0)


# ==================== 15 项特质属性（不随等级自动成长） ====================

func crit_chance() -> float:
	return minf(0.85, 0.05 + 0.08 * float(rank("crit")))


func crit_damage() -> float:
	return 1.50 + 0.18 * float(rank("crit"))


func dodge_chance() -> float:
	return minf(0.60, 0.07 * float(rank("agile")))


func luck_value() -> float:
	return 15.0 * float(rank("fortune"))


func health_regen() -> float:
	return 0.8 * rank("regen")


func lifesteal_heal() -> float:
	return 1.5 * rank("lifesteal")


func lifesteal_boss_chance() -> float:
	return minf(0.5, 0.08 * rank("lifesteal"))


func thorns_damage() -> float:
	return 18.0 * rank("armor") * brightness()


func barrier_max_shield() -> float:
	var r: int = rank("barrier")
	return 0.0 if r <= 0 else (18.0 + 14.0 * (r - 1))


func barrier_recharge_delay() -> float:
	var base: float = content.barrier_recharge_delay if content != null else 6.0
	return maxf(3.5, base - 0.5 * maxi(0, rank("barrier") - 1))


func pickup_magnet_multiplier() -> float:
	return minf(3.0, 1.0 + 0.12 * rank("bottle"))


func max_fuel() -> float:
	return 100.0 + rank("oil") * 15.0 + building("oil") * 5.0


func energy_bar_cost() -> float:
	return max_fuel() / 3.0


func energy_bars() -> int:
	return clampi(floori((fuel + 0.01) / maxf(1.0, energy_bar_cost())), 0, 3)


func energy_ratio() -> float:
	return clampf(fuel / maxf(1.0, max_fuel()), 0.0, 1.0)


func can_use_active() -> bool:
	return fuel + 0.01 >= energy_bar_cost()


func is_ultimate_ready() -> bool:
	return fuel + 0.01 >= max_fuel()


func add_energy(amount: float) -> bool:
	if amount <= 0.0:
		return false
	var was_full: bool = is_ultimate_ready()
	var gain: float = amount * (1.0 + building("observatory") * 0.03)
	fuel = minf(max_fuel(), fuel + gain)
	if content != null:
		charge = energy_ratio() * content.ultimate_charge
	return not was_full and is_ultimate_ready()


func spend_active_bar() -> bool:
	if not can_use_active():
		return false
	fuel = maxf(0.0, fuel - energy_bar_cost())
	if content != null:
		charge = energy_ratio() * content.ultimate_charge
	return true


func spend_ultimate_bars() -> bool:
	if not is_ultimate_ready():
		return false
	fuel = 0.0
	charge = 0.0
	return true


func scope_bonus() -> float:
	return minf(1.5, rank("scope") * 0.18 + rank("long_wick") * 0.08)


func radius() -> float:
	var lens_mult: float = 1.3 if lens == "wide" else (0.8 if lens == "focus" else 1.0)
	var base: float = float(character.get("radius", 200.0))
	var scope_mult: float = 1.0 if str(character.get("id", "")) == "xing_chuan" \
		else (1.0 + scope_bonus())
	return base * lens_mult * minf(2.2, scope_mult * (1.0 + building("lamp") * 0.03))


func skill_area_multiplier(has_tong_hu_shield: bool = false,
		has_radiant_shield: bool = false) -> float:
	var mult: float = 1.0 if str(character.get("id", "")) == "xing_chuan" \
		else (1.0 + scope_bonus())
	if str(character.get("id", "")) == "tong_hu" and has_tong_hu_shield:
		mult *= 1.15
	if has_radiant_shield:
		mult *= 1.30
	return minf(2.5, mult)


func brightness() -> float:
	var lens_mult: float = 0.85 if lens == "wide" else (1.4 if lens == "focus" else 1.0)
	return float(character.get("brightness", 1.0)) * lens_mult \
		* (1.0 + rank("glass") * 0.1 + building("glass") * 0.03)


func speed_bonus() -> float:
	return minf(0.80, rank("wind") * 0.06 + rank("agile") * 0.08)


func speed() -> float:
	return float(character.get("speed", 180.0)) * (1.0 + speed_bonus())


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
	return mini(6, (1 if r >= 1 else 0) + (1 if r >= 3 else 0) + (1 if r >= 5 else 0))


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
	return minf(0.85, 0.20 + 0.02 * maxi(0, level - 1) + 0.08 * float(rank("crit")))


func xing_chuan_crit_multiplier() -> float:
	return 1.6 + maxf(0.0, scope_bonus()) * 1.5 + 0.18 * float(rank("crit"))


func tong_hu_max_shield() -> float:
	return 25.0 + 5.0 * maxi(0, level - 1)


func enemy_health_multiplier(is_boss: bool = false) -> float:
	var p: float = clampf(dawn / 0.8, 0.0, 1.25)
	var curve: float = 1.0 + 1.1 * p + 2.7 * p * p
	var boss_mult: float = 1.85 if is_boss else 1.0
	return curve * boss_mult * (1.0 + float(depth - 1) * 0.24)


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
	return arts.get(id, 0) >= 5 and not awakened.has(id)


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
		health = minf(max_health(), health + HP_PER_LEVEL)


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
		* attack_multiplier() * brightness() * power_multiplier()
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


# ==================== 战报统计记录与汇总 ====================

func record_damage(source: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var key: String = source if not source.is_empty() else "other"
	if key == "firefly" and not arts.has("firefly") and signature_id == "sig_ying":
		key = "sig_ying"
	elif key == "beacon_loop":
		key = "beacon"
	total_damage += amount
	damage_by_source[key] = damage_by_source.get(key, 0.0) + amount


func record_heal(amount: float) -> void:
	if amount > 0.0:
		total_healed += amount


func record_damage_taken(amount: float) -> void:
	if amount > 0.0:
		damage_taken += amount


func record_shield_absorbed(amount: float) -> void:
	if amount > 0.0:
		shield_absorbed += amount


func damage_breakdown() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var denom: float = maxf(1.0, total_damage)
	for src: String in damage_by_source:
		var dmg: float = damage_by_source[src]
		if dmg <= 0.5:
			continue
		rows.append({
			"id": src,
			"name": _source_display_name(src),
			"damage": dmg,
			"ratio": clampf(dmg / denom, 0.0, 1.0),
		})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["damage"]) > float(b["damage"]))
	return rows


func _source_display_name(src: String) -> String:
	if src == signature_id:
		var sig: Dictionary = signature_entry()
		if not sig.is_empty():
			return str(sig.awaken) if signature_awakened else str(sig.name)
	if content != null:
		var art: Dictionary = content.find_entry(content.arts, src)
		if not art.is_empty():
			return str(art.awaken) if awakened.has(src) else str(art.name)
	match src:
		"active": return str(character.get("active", "主动灯术"))
		"ultimate": return str(character.get("ultimate", "终极灯术"))
		"ah_ying_spark": return "拾光余烬"
		"burn": return "炽焰灼烧"
		"thorns": return "晶棘反伤"
		"core_blast": return "残核引爆"
		"radiant_nova": return "流光反震"
		"passive_wave": return "角色天赋"
	return "其他伤害"


func attribute_summary() -> Array[Dictionary]:
	var base_radius: float = maxf(1.0, float(character.get("radius", 200.0)))
	return [
		{"group": "基础属性", "id": "max_hp", "name": "最大生命", "value": "%.0f" % max_health(), "accent": "base"},
		{"group": "基础属性", "id": "attack", "name": "攻击力", "value": "%.0f" % attack_power(), "accent": "base"},
		{"group": "基础属性", "id": "defense", "name": "防御", "value": "%.0f (%.0f%%)" % [defense_value(), armor_reduction() * 100.0], "accent": "base"},
		{"group": "进攻特质", "id": "crit_chance", "name": "暴击率", "value": "%d%%" % roundi(crit_chance() * 100.0), "accent": "offense"},
		{"group": "进攻特质", "id": "crit_damage", "name": "暴击伤害", "value": "%d%%" % roundi(crit_damage() * 100.0), "accent": "offense"},
		{"group": "进攻特质", "id": "haste", "name": "技能急速", "value": "+%d%%" % roundi(haste_bonus() * 100.0), "accent": "offense"},
		{"group": "进攻特质", "id": "projectile_count", "name": "投射数量", "value": "+%d" % extra_projectiles(), "accent": "offense"},
		{"group": "进攻特质", "id": "pierce", "name": "穿透次数", "value": "+%d" % pierce_bonus(), "accent": "offense"},
		{"group": "生存特质", "id": "dodge", "name": "闪避率", "value": "%d%%" % roundi(dodge_chance() * 100.0), "accent": "defense"},
		{"group": "生存特质", "id": "hp_regen", "name": "生命回复", "value": "%.1f/秒" % health_regen(), "accent": "defense"},
		{"group": "生存特质", "id": "lifesteal", "name": "生命汲取", "value": "%.1f" % lifesteal_heal(), "accent": "defense"},
		{"group": "生存特质", "id": "max_shield", "name": "护盾上限", "value": "%.0f" % barrier_max_shield(), "accent": "defense"},
		{"group": "机动范围", "id": "move_speed", "name": "移动速度", "value": "%.0f (+%d%%)" % [speed(), roundi(speed_bonus() * 100.0)], "accent": "utility"},
		{"group": "机动范围", "id": "skill_area", "name": "技能范围", "value": "%d%%" % roundi(skill_area_multiplier() * 100.0), "accent": "utility"},
		{"group": "机动范围", "id": "light_radius", "name": "光域范围", "value": "%d%%" % roundi(radius() / base_radius * 100.0), "accent": "utility"},
		{"group": "成长运气", "id": "pickup_radius", "name": "拾取范围", "value": "%d%%" % roundi(pickup_magnet_multiplier() * 100.0), "accent": "growth"},
		{"group": "成长运气", "id": "xp_gain", "name": "经验获取", "value": "%d%%" % roundi(experience_multiplier() * 100.0), "accent": "growth"},
		{"group": "成长运气", "id": "luck", "name": "幸运", "value": "%.0f" % luck_value(), "accent": "growth"},
	]


# ==================== 三选一抽卡权重（前期主动灯术倾斜 + B2 幸运加成） ====================

func choices() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var weights: PackedFloat32Array = PackedFloat32Array()
	var result: Array[Dictionary] = []
	var owned_tags: Array[String] = active_synergy_tags()
	var early_game: bool = level <= 7 and arts.size() < MAX_ACTIVE_ARTS
	var art_phase_mult: float = 2.15 if early_game else 1.25
	var wick_phase_mult: float = 0.85 if early_game else 1.10
	var trait_phase_mult: float = 0.52 if early_game else 0.78
	var luck_owned_boost: float = luck_value() * 0.014

	if signature_rank < 5:
		var sig_entry: Dictionary = signature_entry()
		if not sig_entry.is_empty():
			var sig_rem: int = 5 - signature_rank
			var sig_card: Dictionary = sig_entry.duplicate(true)
			sig_card["kind"] = "signature"
			sig_card["is_new"] = false
			pool.append(sig_card)
			weights.append((1.45 + luck_owned_boost) * art_phase_mult * (0.7 + 0.06 * sig_rem))
	for art: Dictionary in content.arts:
		var id: String = str(art.id)
		var current_rank: int = arts.get(id, 0)
		var remaining_cards: int = 5 - current_rank
		if remaining_cards > 0 and (arts.has(id) or arts.size() < MAX_ACTIVE_ARTS):
			var card: Dictionary = art.duplicate(true)
			card["kind"] = "art"
			card["is_new"] = not arts.has(id)
			var base_w: float = (1.55 + luck_owned_boost) if arts.has(id) else 1.25
			var weight: float = base_w * art_phase_mult * (0.7 + 0.06 * remaining_cards)
			var art_tags: Variant = art.get("tags", [])
			if art_tags is Array:
				for t: Variant in art_tags:
					if owned_tags.has(str(t)):
						weight += 0.25
			pool.append(card)
			weights.append(weight)
	for entry: Dictionary in content.wicks:
		var id: String = str(entry.id)
		var cap: int = int(entry.get("max_rank", 5))
		var cur_r: int = rank(id)
		var remaining_cards: int = cap - cur_r
		if remaining_cards <= 0:
			continue
		var is_trait: bool = is_trait_entry(entry)
		if is_trait:
			var tcard: Dictionary = entry.duplicate(true)
			tcard["kind"] = "trait"
			tcard["is_new"] = cur_r <= 0
			var tw: float = (1.05 if cur_r > 0 else 0.82) * trait_phase_mult \
				* (0.7 + 0.06 * remaining_cards)
			pool.append(tcard)
			weights.append(tw)
		elif wicks.has(id) or wicks.size() < MAX_SYNERGY_WICKS:
			var wcard: Dictionary = entry.duplicate(true)
			wcard["kind"] = "wick"
			wcard["is_new"] = not wicks.has(id)
			var ww: float = (1.18 if wicks.has(id) else 0.95) * wick_phase_mult \
				* (0.7 + 0.06 * remaining_cards)
			for aid: String in arts:
				var art_entry: Dictionary = content.find_entry(content.arts, aid)
				if str(art_entry.get("wick", "")) == id:
					ww += 0.35
			pool.append(wcard)
			weights.append(ww)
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
		sig["short_desc"] = str(sig.get("awaken_short_desc", sig.get("short_desc", "")))
		result.append(sig)
	for art: Dictionary in content.arts:
		if can_awaken_art(art):
			var evolution: Dictionary = art.duplicate(true)
			evolution["kind"] = "awaken"
			evolution["is_new"] = false
			evolution["description"] = str(art.get("awaken_description", art.description))
			evolution["short_desc"] = str(art.get("awaken_short_desc", art.get("short_desc", "")))
			result.append(evolution)
	if result.size() < 3:
		var owned_pool: Array[Dictionary] = []
		var owned_weights: PackedFloat32Array = PackedFloat32Array()
		var new_pool: Array[Dictionary] = []
		var new_weights: PackedFloat32Array = PackedFloat32Array()
		if signature_rank < 5:
			var sig_up: Dictionary = signature_entry()
			if not sig_up.is_empty():
				var scard: Dictionary = sig_up.duplicate(true)
				scard["kind"] = "signature"
				scard["is_new"] = false
				owned_pool.append(scard)
				owned_weights.append(2.4)
		for art: Dictionary in content.arts:
			var id: String = str(art.id)
			if arts.has(id) and arts[id] < 5:
				var card: Dictionary = art.duplicate(true)
				card["kind"] = "art"
				card["is_new"] = false
				owned_pool.append(card)
				owned_weights.append(2.5)
			elif not arts.has(id) and arts.size() < MAX_ACTIVE_ARTS:
				var new_card: Dictionary = art.duplicate(true)
				new_card["kind"] = "art"
				new_card["is_new"] = true
				new_pool.append(new_card)
				new_weights.append(1.1)
		if result.size() < 3 and not owned_pool.is_empty():
			var oidx: int = _pick_weighted_index(owned_weights)
			result.append(owned_pool[oidx])
			owned_pool.remove_at(oidx)
			owned_weights.remove_at(oidx)
		var skill_pool: Array[Dictionary] = []
		var skill_weights: PackedFloat32Array = PackedFloat32Array()
		skill_pool.append_array(owned_pool)
		skill_weights.append_array(owned_weights)
		skill_pool.append_array(new_pool)
		skill_weights.append_array(new_weights)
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
			var is_trait: bool = is_trait_entry(wick)
			if rank(wid) < cap and (is_trait or wicks.has(wid) or wicks.size() < MAX_SYNERGY_WICKS):
				var wcard: Dictionary = wick.duplicate(true)
				wcard["kind"] = "trait" if is_trait else "wick"
				wcard["is_new"] = rank(wid) <= 0
				var w: float = 1.2 if rank(wid) > 0 else 0.9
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
		"wick", "trait":
			var cap: int = wick_max_rank(id)
			var is_trait: bool = str(card.get("kind", "")) == "trait" or is_trait_id(id)
			if is_trait:
				traits[id] = mini(cap, int(traits.get(id, 0)) + 1)
				if id in ["hearth", "regen"]:
					health = minf(max_health(), health + 20.0)
					record_heal(20.0)
			elif wicks.has(id) or wicks.size() < MAX_SYNERGY_WICKS:
				wicks[id] = mini(cap, int(wicks.get(id, 0)) + 1)
				if id in ["hearth", "regen"]:
					health = minf(max_health(), health + 20.0)
					record_heal(20.0)
		"awaken":
			awakened[id] = true
		"lens":
			lens = id
		"restore":
			var before_hp: float = health
			health = minf(max_health(), health + 35.0)
			record_heal(health - before_hp)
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
