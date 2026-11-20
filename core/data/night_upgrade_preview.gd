class_name NightUpgradePreview
extends RefCounted
## Reads the same session calculations as combat; applies choices only to an isolated copy.


static func build(source: NightSession, choice: Dictionary) -> Dictionary:
	var after: NightSession = NightSession.new()
	after.setup(source.content, str(source.character.id), source.buildings, source.seed_value)
	after.arts = source.arts.duplicate()
	after.wicks = source.wicks.duplicate()
	after.traits = source.traits.duplicate()
	after.awakened = source.awakened.duplicate()
	after.signature_id = source.signature_id
	after.signature_rank = source.signature_rank
	after.signature_awakened = source.signature_awakened
	after.character = source.character.duplicate(true)
	after.health = source.health
	after.fuel = source.fuel
	after.lens = source.lens
	after.depth = source.depth
	after.level = source.level
	after.pinnacle_power = source.pinnacle_power
	after.pinnacle_haste = source.pinnacle_haste
	after.bonus_stardust = source.bonus_stardust
	after.apply_choice(choice)
	var id: String = str(choice.id)
	var kind: String = str(choice.kind)
	var primary: Dictionary = {}
	var secondary: Dictionary = {}
	var scope: String = ""
	var acquired: bool = (kind == "art" and not source.arts.has(id)) \
		or (kind in ["wick", "trait"] and source.rank(id) <= 0)
	if kind == "signature" or kind == "sig_awaken":
		var before_sig_r: int = source.signature_rank
		var after_sig_r: int = after.signature_rank
		primary = _metric("power", "威力",
			source.signature_power(before_sig_r, source.signature_awakened),
			after.signature_power(after_sig_r, after.signature_awakened))
		secondary = _metric("cooldown", "间隔",
			source.signature_cooldown(before_sig_r, source.signature_awakened),
			after.signature_cooldown(after_sig_r, after.signature_awakened), "秒")
		scope = "角色专属【本命灯技】属性成长。"
	elif kind == "art" or kind == "awaken":
		var art: Dictionary = source.content.find_entry(source.content.arts, id)
		var before_rank: int = source.arts.get(id, 1)
		var after_rank: int = after.arts.get(id, 1)
		var before_power: float = source.weapon_power(art, before_rank,
			source.awakened.has(id)) if not acquired else 0.0
		primary = _metric("power", "威力", before_power,
			after.weapon_power(art, after_rank, after.awakened.has(id)))
		scope = "当前构筑下的基础技能数值。"
		if id == "beacon":
			var before_stakes: float = float(source.beacon_limit(before_rank)) \
				if not acquired else 0.0
			secondary = _metric("stakes", "定位桩数", before_stakes,
				float(after.beacon_limit(after_rank)))
		elif kind == "awaken" and id == "firefly":
			secondary = _metric("cooldown", "间隔", source.weapon_cooldown(art, false),
				after.weapon_cooldown(art, true), "秒")
		elif id in ["firefly", "dandelion"]:
			var before_cnt: float = float(1 + floori(before_rank / 2.0) \
				+ source.extra_projectiles()) if not acquired else 0.0
			var after_cnt: float = float(1 + floori(after_rank / 2.0) \
				+ after.extra_projectiles())
			if acquired or not is_equal_approx(before_cnt, after_cnt):
				secondary = _metric("count", "投射数量", before_cnt, after_cnt)
		elif id == "prism":
			var before_bounces: float = float(before_rank + (5 if source.awakened.has(id) else 2)) \
				if not acquired else 0.0
			var after_bounces: float = float(after_rank + (5 if after.awakened.has(id) else 2))
			secondary = _metric("bounces", "折射目标", before_bounces, after_bounces)
		elif id == "orbit":
			var before_orbs: float = float(source.content.sunwheel_count \
				if source.awakened.has(id) else 2 + before_rank) if not acquired else 0.0
			var after_orbs: float = float(after.content.sunwheel_count \
				if after.awakened.has(id) else 2 + after_rank)
			secondary = _metric("orbs", "环火数量", before_orbs, after_orbs)
	elif kind in ["wick", "trait"]:
		var stat: String = str(choice.get("stat", id))
		match stat:
			"split":
				if not acquired and source.extra_projectiles() == after.extra_projectiles():
					primary = _metric("power", "总威力", source.power_multiplier() * 100.0,
						after.power_multiplier() * 100.0, "%")
				else:
					primary = _metric("split", "投射上限", float(source.extra_projectiles()),
						float(after.extra_projectiles()))
					secondary = _metric("power", "总威力", source.power_multiplier() * 100.0,
						after.power_multiplier() * 100.0, "%")
			"burn":
				primary = _metric("burn", "灼烧概率", source.burn_chance() * 100.0,
					after.burn_chance() * 100.0, "%")
				secondary = _metric("burn_dmg", "灼烧倍率",
					source.burn_damage_multiplier() * 100.0,
					after.burn_damage_multiplier() * 100.0, "%")
			"pull":
				primary = _metric("pull", "吸附范围", (1.0 + source.pull_bonus()) * 100.0,
					(1.0 + after.pull_bonus()) * 100.0, "%")
				secondary = _metric("magnet", "命中牵引", float(source.rank("pull")),
					float(after.rank("pull")), "阶")
			"scope":
				if str(source.character.get("id", "")) == "xing_chuan":
					primary = _metric("crit_dmg", "转化暴伤",
						source.xing_chuan_crit_multiplier() * 100.0,
						after.xing_chuan_crit_multiplier() * 100.0, "%")
				else:
					primary = _metric("scope", "技能范围",
						(1.0 + source.scope_bonus()) * 100.0,
						(1.0 + after.scope_bonus()) * 100.0, "%")
				secondary = _metric("pierce", "弹体穿透", float(source.pierce_bonus()),
					float(after.pierce_bonus()))
			"haste":
				primary = _metric("haste", "技能急速", source.haste_bonus() * 100.0,
					after.haste_bonus() * 100.0, "%")
				secondary = _metric("refund", "返还冷却", source.haste_refund_chance() * 100.0,
					after.haste_refund_chance() * 100.0, "%")
			"guard":
				primary = _metric("guard", "触发护罩", source.guard_shield_amount(),
					after.guard_shield_amount())
				secondary = _metric("speed_dur", "加速持续", source.guard_speed_duration(),
					after.guard_speed_duration(), "秒")
			"bottle":
				primary = _metric("xp_gain", "经验获取", source.experience_multiplier() * 100.0,
					after.experience_multiplier() * 100.0, "%")
				secondary = _metric("pickup_mag", "拾取范围",
					source.pickup_magnet_multiplier() * 100.0,
					after.pickup_magnet_multiplier() * 100.0, "%")
			"lifesteal":
				primary = _metric("leech_hp", "击败回血", source.lifesteal_heal(),
					after.lifesteal_heal())
				secondary = _metric("boss_leech", "首领汲取",
					source.lifesteal_boss_chance() * 100.0,
					after.lifesteal_boss_chance() * 100.0, "%")
			"armor":
				primary = _metric("armor_red", "伤害减免", source.armor_reduction() * 100.0,
					after.armor_reduction() * 100.0, "%")
				secondary = _metric("thorns", "晶刺反伤", source.thorns_damage(),
					after.thorns_damage())
			"barrier":
				primary = _metric("barrier_max", "灵光护盾", source.barrier_max_shield(),
					after.barrier_max_shield())
				secondary = _metric("barrier_cd", "充能间隔", source.barrier_recharge_delay(),
					after.barrier_recharge_delay(), "秒")
			"regen":
				primary = _metric("max_hp", "最大生命", source.max_health(),
					after.max_health())
				secondary = _metric("hp_regen", "每秒回血", source.health_regen(),
					after.health_regen(), "/秒")
			"agile":
				primary = _metric("move_speed", "移动速度", source.speed(), after.speed())
				secondary = _metric("dodge", "闪避率", source.dodge_chance() * 100.0,
					after.dodge_chance() * 100.0, "%")
			"crit":
				primary = _metric("crit_chance", "暴击率", source.crit_chance() * 100.0,
					after.crit_chance() * 100.0, "%")
				secondary = _metric("crit_damage", "暴击伤害", source.crit_damage() * 100.0,
					after.crit_damage() * 100.0, "%")
			"fortune":
				primary = _metric("luck", "幸运", source.luck_value(), after.luck_value())
				secondary = _metric("core_drop", "残核掉落",
					source.luck_value() * 0.4, after.luck_value() * 0.4, "%")
			_:
				var labels: Dictionary[String, String] = {"radius": "光域", "brightness": "亮度",
					"fuel": "灯火", "xp": "经验", "cooldown": "常规冷却", "trail": "光迹",
					"bloom": "花开", "speed": "移速", "power": "威力", "health": "生命"}
				var percent: bool = stat in ["brightness", "xp", "cooldown", "bloom", "power"]
				var scale: float = 100.0 if percent else 1.0
				var unit: String = "%" if percent else "秒" if stat == "trail" else ""
				primary = _metric(stat, labels.get(stat, "效果"), _value(source, stat) * scale,
					_value(after, stat) * scale, unit)
		scope = "被动属性变化。"
	elif kind == "boon":
		match id:
			"boon_power":
				primary = _metric("power", "总威力", source.power_multiplier() * 100.0,
					after.power_multiplier() * 100.0, "%")
			"boon_haste":
				primary = _metric("haste", "技能急速", source.haste_bonus() * 100.0,
					after.haste_bonus() * 100.0, "%")
			"boon_dust":
				primary = _metric("stardust", "额外星砂", float(source.bonus_stardust),
					float(after.bonus_stardust))
		scope = "满槽后的巅峰永久增幅。"
	elif kind == "lens":
		primary = _metric("radius", "光域", source.radius(), after.radius())
		secondary = _metric("brightness", "亮度", source.brightness() * 100.0,
			after.brightness() * 100.0, "%")
	elif kind == "restore":
		primary = _metric("health", "生命", source.health, after.health)
		secondary = _metric("fuel", "灯火", source.fuel, after.fuel)
	return {"primary": primary, "secondary": secondary, "acquired": acquired, "scope": scope}


static func _metric(id: String, label: String, before: float, after: float,
		unit: String = "") -> Dictionary:
	return {"id": id, "label": label, "before": before, "after": after, "unit": unit}


static func _value(model: NightSession, stat: String) -> float:
	match stat:
		"radius": return model.radius()
		"brightness": return model.brightness()
		"fuel": return model.max_fuel()
		"xp": return model.experience_multiplier()
		"cooldown": return model.cooldown_multiplier()
		"trail": return model.trail_duration()
		"bloom": return model.bloom_speed()
		"speed": return model.speed()
		"power": return model.power_multiplier()
		"health": return model.max_health()
	return 0.0
