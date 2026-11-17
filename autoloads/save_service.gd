extends Node
## 局外元进度原子 JSON 存档服务，带版本号校验与降级拒绝。

const SAVE_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://save_v1.json"


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


func save_game() -> bool:
	return save_to_path(DEFAULT_SAVE_PATH)


func load_game() -> bool:
	return load_from_path(DEFAULT_SAVE_PATH)


func save_to_path(path: String) -> bool:
	var payload: Dictionary = GameState.to_meta_dict()
	payload["version"] = SAVE_VERSION
	var json_text: String = JSON.stringify(payload, "\t")
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveService: failed to open temp save file '%s'." % tmp_path)
		return false
	file.store_string(json_text)
	file.flush()
	file.close()

	if FileAccess.file_exists(path):
		var bak_path: String = path + ".bak"
		var copy_err: Error = DirAccess.copy_absolute(
			ProjectSettings.globalize_path(path),
			ProjectSettings.globalize_path(bak_path)
		)
		if copy_err != OK:
			push_warning("SaveService: failed to backup '%s' (err=%d)." % [path, copy_err])

	var rename_err: Error = DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(path)
	)
	if rename_err != OK:
		push_error("SaveService: failed to rename temp file to '%s' (err=%d)." % [path, rename_err])
		return false
	return true


func load_from_path(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("SaveService: invalid JSON root in '%s'." % path)
		return false
	var data: Dictionary = parsed as Dictionary
	var file_version: int = int(data.get("version", 0))
	if file_version <= 0 or file_version > SAVE_VERSION:
		push_warning("SaveService: unsupported save version %d in '%s'." % [file_version, path])
		return false
	GameState.apply_meta_dict(data)
	return true
