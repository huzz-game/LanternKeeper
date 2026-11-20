extends RefCounted
## Presentation contract only. Never settles, rewards, revives or writes a profile.


static func format_number(value: float) -> String:
	var v: float = maxf(0.0, value)
	if v >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if v >= 1000.0:
		return "%.1fK" % (v / 1000.0)
	return "%d" % roundi(v)


static func format_integer(value: int) -> String:
	var n: int = maxi(0, value)
	var raw: String = str(n)
	if raw.length() <= 3:
		return raw
	var out: String = ""
	var count: int = 0
	for i: int in range(raw.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = raw[i] + out
		count += 1
	return out


static func snapshot(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	var elapsed: float = maxf(0.0, float(data.get("elapsed", 0.0)))
	result["time_text"] = "%02d:%02d" % [floori(elapsed / 60.0), int(elapsed) % 60]
	var bloom: float = clampf(float(data.get("bloom_ratio", 0.0)), 0.0, 1.0)
	result["bloom_text"] = "%d%%" % roundi(bloom * 100)
	result["kills_text"] = format_integer(int(data.get("kills", 0)))
	var reward_val: int = maxi(0, int(data.get("reward", 0)))
	result["reward_text"] = "+%d" % reward_val if reward_val > 0 else "0"
	var total_dmg: float = maxf(0.0, float(data.get("total_damage", 0.0)))
	result["damage_text"] = format_number(total_dmg)
	result["taken_text"] = format_number(float(data.get("damage_taken", 0.0)))
	result["healed_text"] = format_number(float(data.get("total_healed", 0.0)))
	result["shield_text"] = format_number(float(data.get("shield_absorbed", 0.0)))
	result["title"] = "黎明降临" if bool(data.get("victory", false)) else "灯火暂歇"

	var raw_sig: Variant = data.get("signature", null)
	var raw_arts: Array = data.get("arts", []) as Array if data.get("arts") is Array else []
	var sig_dict: Dictionary = {}
	var active_source: Array = []
	if raw_sig is Dictionary and not (raw_sig as Dictionary).is_empty():
		sig_dict = (raw_sig as Dictionary).duplicate(true)
		sig_dict["kind"] = "signature"
		active_source = raw_arts
	else:
		for entry: Variant in raw_arts:
			if entry is Dictionary and str((entry as Dictionary).get("kind", "")) == "signature" \
					and sig_dict.is_empty():
				sig_dict = (entry as Dictionary).duplicate(true)
				sig_dict["kind"] = "signature"
			else:
				active_source.append(entry)
	if sig_dict.is_empty():
		sig_dict = {"id": "", "kind": "signature", "rank": 0}
	result["signature"] = sig_dict
	result["arts"] = equipment(active_source, "art", 4)
	result["wicks"] = equipment(data.get("wicks", []) as Array if data.get("wicks") is Array else [],
		"wick", 0)
	var trait_list: Array[Dictionary] = []
	var raw_traits: Variant = data.get("traits", [])
	if raw_traits is Array:
		for entry: Variant in raw_traits as Array:
			if entry is Dictionary:
				var item: Dictionary = (entry as Dictionary).duplicate(true)
				item["kind"] = "trait"
				trait_list.append(item)
	result["traits"] = trait_list

	var breakdown: Array[Dictionary] = []
	var raw_bd: Variant = data.get("damage_breakdown", [])
	if raw_bd is Array:
		for row: Variant in raw_bd as Array:
			if row is Dictionary:
				breakdown.append((row as Dictionary).duplicate(true))
	result["damage_breakdown"] = breakdown

	var can_revive: bool = bool(data.get("can_revive", false))
	var saved: bool = bool(data.get("saved", false))
	result["show_discard"] = not saved and not can_revive \
		and bool(data.get("can_discard_unsaved", false))
	if can_revive:
		result["save_status"] = "结束本局后领取"
	elif saved:
		result["save_status"] = "已存档"
	else:
		var error_text: String = str(data.get("save_error", ""))
		result["save_status"] = "尚未保存" + ("：" + error_text if not error_text.is_empty() else "")
	return result


static func equipment(source: Array, kind: String, min_slots: int = 4) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for entry: Variant in source:
		if entry is Dictionary:
			var item: Dictionary = (entry as Dictionary).duplicate(true)
			item["kind"] = kind
			slots.append(item)
	while slots.size() < min_slots:
		slots.append({"id": "", "kind": kind, "rank": 0})
	return slots


static func has_valid_progress(data: Dictionary, expected_cells: int) -> bool:
	var cells: Variant = data.get("progress")
	if not cells is PackedFloat32Array or cells.size() != expected_cells:
		return false
	for value: float in cells:
		if not is_finite(value) or value < 0.0 or value > 1.0:
			return false
	return expected_cells > 0
