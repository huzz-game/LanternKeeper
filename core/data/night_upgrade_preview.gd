class_name NightUpgradePreview
extends RefCounted
## Reads the same session calculations as combat; applies choices only to an isolated copy.


static func build(source: NightSession, choice: Dictionary) -> Dictionary:
	var after: NightSession = NightSession.new()
	after.setup(source.content, str(source.character.id), source.buildings, source.seed_value)
	after.arts = source.arts.duplicate()
	after.wicks = source.wicks.duplicate()
	after.awakened = source.awakened.duplicate()
	after.character = source.character.duplicate(true)
	after.health = source.health
	after.fuel = source.fuel
	after.lens = source.lens
	after.depth = source.depth
	after.apply_choice(choice)
	var id: String = str(choice.id)
	var kind: String = str(choice.kind)
	var primary: Dictionary = {}
	var secondary: Dictionary = {}
	var scope: String = ""
	var acquired: bool = kind == "art" and not source.arts.has(id)
	if kind == "art" or kind == "awaken":
		var art: Dictionary = source.content.find_entry(source.content.arts, id)
		var before_power: float = source.weapon_power(art, source.arts.get(id, 1),
			source.awakened.has(id)) if not acquired else 0.0
		primary = _metric("power", "威力", before_power,
			after.weapon_power(art, after.arts.get(id, 1), after.awakened.has(id)))
		scope = "基础威力：含当前角色、透镜与灯芯，不含临时大招、花地加成或技能命中倍率。"
		if kind == "awaken" and id == "firefly":
			secondary = _metric("cooldown", "间隔", source.weapon_cooldown(art, false),
				after.weapon_cooldown(art, true), "秒")
	elif kind == "wick":
		var stat: String = str(choice.get("stat", ""))
		var labels: Dictionary[String, String] = {"radius": "光域", "brightness": "亮度",
			"fuel": "灯火", "xp": "经验", "cooldown": "常规冷却", "trail": "光迹",
			"bloom": "花开", "speed": "移速", "power": "威力", "health": "生命"}
		var percent: bool = stat in ["brightness", "xp", "cooldown", "bloom", "power"]
		var scale: float = 100.0 if percent else 1.0
		var unit: String = "%" if percent else "秒" if stat == "trail" else ""
		primary = _metric(stat, labels.get(stat, "效果"), _value(source, stat) * scale,
			_value(after, stat) * scale, unit)
		scope = "同一角色与当前灯火条件下的属性前后值；百分比为当前倍率。"
		if stat == "cooldown":
			scope += "觉醒萤弹的发射间隔固定，不受铜铃影响。"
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
