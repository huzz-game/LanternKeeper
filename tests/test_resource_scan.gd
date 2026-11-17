extends "res://tests/test_case.gd"
## Validation must inspect runtime assets without importing ignored editor caches.

const SCANNER: Script = preload("res://.agents/skills/godot/scripts/utils/uid_utils.gd")


func test_resource_scan_honors_nested_gdignore() -> void:
	var root_path: String = "user://resource_scan_test/"
	DirAccess.make_dir_recursive_absolute(root_path + "ignored/cache")
	var marker: FileAccess = FileAccess.open(root_path + "ignored/.gdignore", FileAccess.WRITE)
	marker.store_string("")
	marker.close()
	var runtime: FileAccess = FileAccess.open(root_path + "runtime.tres", FileAccess.WRITE)
	runtime.store_string("[gd_resource type=\"Resource\" format=3]\n[resource]\n")
	runtime.close()
	var editor_cache: FileAccess = FileAccess.open(
		root_path + "ignored/cache/editor_settings.tres", FileAccess.WRITE)
	editor_cache.store_string("editor-only test fixture")
	editor_cache.close()
	var found: Array = SCANNER.find_files(root_path, ".tres")
	assert_eq(found.size(), 1)
	assert_eq(found[0], root_path + "runtime.tres")
	DirAccess.remove_absolute(root_path + "runtime.tres")
	DirAccess.remove_absolute(root_path + "ignored/cache/editor_settings.tres")
	DirAccess.remove_absolute(root_path + "ignored/.gdignore")
	DirAccess.remove_absolute(root_path + "ignored/cache")
	DirAccess.remove_absolute(root_path + "ignored")
	DirAccess.remove_absolute(root_path)
