extends Node
## 新版永久进度。原子替换、备份恢复、旧版迁移；拒绝覆盖更高版本。

signal profile_changed

const VERSION: int = 3
const SAVE_PATH: String = "user://lantern_profile.json"
const CONTENT: NightContent = preload("res://core/data/night_content.tres")

var stardust: int = 0
var shards: int = 0
var runs: int = 0
var wins: int = 0
var total_loops: int = 0
var best_bloom: float = 0.0
var best_bloom_ratio_per_map: Dictionary[String, float] = {}
var buildings: Dictionary = {}
var unlocked: Array[String] = ["ah_ying"]
var discoveries: Array[String] = []
var depths: Dictionary = {"meadow": 1, "crystal": 1}
var last_error: String = ""
var read_only: bool = false


func _ready() -> void:
	load_profile()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_profile()


func payload() -> Dictionary:
	return {"version": VERSION, "stardust": stardust, "shards": shards, "runs": runs,
		"wins": wins, "total_loops": total_loops, "best_bloom": best_bloom,
		"buildings": buildings, "unlocked": unlocked, "discoveries": discoveries,
		"depths": depths, "best_bloom_ratio_per_map": best_bloom_ratio_per_map}


func apply_payload(data: Dictionary) -> void:
	stardust = maxi(0, int(data.get("stardust", 0)))
	shards = maxi(0, int(data.get("shards", 0)))
	runs = maxi(0, int(data.get("runs", 0)))
	wins = maxi(0, int(data.get("wins", 0)))
	total_loops = maxi(0, int(data.get("total_loops", 0)))
	best_bloom = clampf(float(data.get("best_bloom", 0.0)), 0.0, 1.0)
	best_bloom_ratio_per_map.clear()
	var records: Dictionary = data.get("best_bloom_ratio_per_map", {}) \
		if data.get("best_bloom_ratio_per_map") is Dictionary else {}
	for entry: Dictionary in CONTENT.maps:
		var id: String = str(entry.id)
		var raw: Variant = records.get(id, 0.0)
		var ratio: float = float(raw) if raw is float or raw is int else 0.0
		best_bloom_ratio_per_map[id] = clampf(ratio, 0.0, 1.0) if is_finite(ratio) else 0.0
	buildings.clear()
	var source: Dictionary = data.get("buildings", {}) if data.get("buildings") is Dictionary else {}
	for entry: Dictionary in CONTENT.buildings:
		buildings[str(entry.id)] = clampi(int(source.get(str(entry.id), 0)), 0, int(entry.max))
	unlocked = ["ah_ying"]
	var chars: Array = data.get("unlocked", []) if data.get("unlocked") is Array else []
	for value: Variant in chars:
		var id: String = str(value)
		if not unlocked.has(id) and not CONTENT.find_entry(CONTENT.characters, id).is_empty():
			unlocked.append(id)
	discoveries.clear()
	var seen: Array = data.get("discoveries", []) if data.get("discoveries") is Array else []
	for value: Variant in seen:
		if not discoveries.has(str(value)):
			discoveries.append(str(value))
	var saved_depths: Dictionary = data.get("depths", {}) \
		if data.get("depths") is Dictionary else {}
	for id: String in ["meadow", "crystal"]:
		depths[id] = clampi(int(saved_depths.get(id, 1)), 1, 10)


func save_profile(path: String = SAVE_PATH) -> bool:
	return _write_payload(payload(), path)


func load_profile(path: String = SAVE_PATH) -> bool:
	last_error = ""
	for candidate: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var parser: JSON = JSON.new()
		if parser.parse(FileAccess.get_file_as_string(candidate)) != OK:
			continue
		var raw: Variant = parser.data
		if not raw is Dictionary:
			continue
		var data: Dictionary = raw as Dictionary
		var version: int = int(data.get("version", 0))
		if version > VERSION:
			read_only = true
			last_error = "存档来自更新版本，已禁止覆盖"
			return false
		if version == 2:
			# A global record has no reliable map identity. Preserve it separately.
			# Loading does not rewrite disk; the next successful save retains v2 as .bak.
			data = data.duplicate(true)
			data["version"] = VERSION
			data["best_bloom_ratio_per_map"] = {}
			version = VERSION
		if version == VERSION:
			apply_payload(data)
			if candidate != path:
				last_error = "主存档损坏，已恢复备份"
				DirAccess.copy_absolute(candidate, path)
			return true
	if path == SAVE_PATH and not FileAccess.file_exists(path):
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://save_v1.json")) \
			if FileAccess.file_exists("user://save_v1.json") else null
		if old is Dictionary and int(old.get("version", 0)) == 1:
			stardust = maxi(0, int(old.get("total_soul_embers", 0)))
			save_profile()
			return true
	if FileAccess.file_exists(path):
		read_only = true
		last_error = "存档和备份无法读取，原文件已保留"
	return false


## Returns zero on failure; callers must retain the run and offer a retry.
func settle(session: NightSession, victory: bool, path: String = SAVE_PATH) -> int:
	if session.settled:
		return session.earned
	var earned: int = session.reward(victory)
	var next: Dictionary = payload().duplicate(true)
	next.stardust = stardust + earned
	next.runs = runs + 1
	next.total_loops = total_loops + session.loops
	next.best_bloom = maxf(best_bloom, session.max_bloom)
	if not CONTENT.find_entry(CONTENT.maps, session.map_id).is_empty():
		next.best_bloom_ratio_per_map[session.map_id] = maxf(
			best_bloom_ratio_per_map.get(session.map_id, 0.0),
			clampf(session.max_bloom, 0.0, 1.0))
	if victory:
		next.wins = wins + 1
		next.shards = shards + 4 + session.depth
		next.depths[session.map_id] = mini(10,
			maxi(int(depths.get(session.map_id, 1)), session.depth + 1))
	for id: String in session.arts:
		if not next.discoveries.has(id):
			next.discoveries.append(id)
	for id: String in session.awakened:
		if not next.discoveries.has(id + "_awaken"):
			next.discoveries.append(id + "_awaken")
	if not _write_payload(next, path):
		return 0
	apply_payload(next)
	session.earned = earned
	session.settled = true
	profile_changed.emit()
	return session.earned


func building_cost(entry: Dictionary) -> int:
	return roundi(float(entry.cost) * pow(1.45, int(buildings.get(str(entry.id), 0))))


func buy_building(id: String, path: String = SAVE_PATH) -> bool:
	var entry: Dictionary = CONTENT.find_entry(CONTENT.buildings, id)
	if entry.is_empty() or read_only:
		return false
	var current: int = int(buildings.get(id, 0))
	var price: int = building_cost(entry)
	if current >= int(entry.max) or stardust < price:
		return false
	var next: Dictionary = payload().duplicate(true)
	next.stardust = stardust - price
	next.buildings[id] = current + 1
	if not _write_payload(next, path):
		return false
	apply_payload(next)
	profile_changed.emit()
	return true


func unlock_character(id: String, path: String = SAVE_PATH) -> bool:
	var entry: Dictionary = CONTENT.find_entry(CONTENT.characters, id)
	if entry.is_empty() or read_only:
		return false
	if unlocked.has(id):
		return true
	if shards < int(entry.cost):
		return false
	var next: Dictionary = payload().duplicate(true)
	next.shards = shards - int(entry.cost)
	next.unlocked.append(id)
	if not _write_payload(next, path):
		return false
	apply_payload(next)
	profile_changed.emit()
	return true


func _write_payload(data: Dictionary, path: String) -> bool:
	if read_only:
		if last_error.is_empty():
			last_error = "存档处于只读保护，未保存本次进度"
		return false
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		last_error = "无法写入存档，请检查磁盘空间与权限"
		return false
	var written: bool = file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if not written or write_error != OK:
		last_error = "存档写入未完成，原进度已保留，请检查磁盘空间"
		return false
	if FileAccess.file_exists(path):
		var backup_result: Error = DirAccess.copy_absolute(path, path + ".bak")
		if backup_result != OK:
			last_error = "无法创建存档备份"
			return false
	var result: Error = DirAccess.rename_absolute(path + ".tmp", path)
	last_error = "" if result == OK else "存档替换失败，临时文件已保留"
	return result == OK
