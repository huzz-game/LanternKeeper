extends RefCounted
## Presentation contract only. Never settles, rewards, revives or writes a profile.


static func snapshot(data: Dictionary) -> Dictionary:
	var result: Dictionary = data.duplicate(true)
	var elapsed: float = maxf(0.0, float(data.get("elapsed", 0.0)))
	result["time_text"] = "%02d:%02d" % [floori(elapsed / 60.0), int(elapsed) % 60]
	var bloom: float = clampf(float(data.get("bloom_ratio", 0.0)), 0.0, 1.0)
	result["bloom_text"] = "%d%%" % roundi(bloom * 100)
	result["kills_text"] = str(maxi(0, int(data.get("kills", 0))))
	result["reward_text"] = str(maxi(0, int(data.get("reward", 0))))
	result["title"] = "黎明降临" if bool(data.get("victory", false)) else "灯火暂歇"
	result["arts"] = equipment(data.get("arts", []), "art")
	result["wicks"] = equipment(data.get("wicks", []), "wick")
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


static func equipment(source: Array, kind: String) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for entry: Variant in source:
		if entry is Dictionary:
			var item: Dictionary = entry.duplicate(true)
			item["kind"] = kind
			slots.append(item)
	# Four is the current run capacity; do not silently delete extra supplied data.
	while slots.size() < 4:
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
