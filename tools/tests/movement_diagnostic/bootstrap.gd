extends Node
## Load the test driver only after the project's real autoloads have initialized.

const AUTOLOADS: Array[String] = [
	"EventBus", "Settings", "SaveService", "GameState", "PlatformServices",
	"AudioManager", "NightProfile"]


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var decoded: Variant = JSON.parse_string(args[0]) if args.size() == 1 else null
	var options: Dictionary = decoded as Dictionary if decoded is Dictionary else {}
	var failures: Array[String] = []
	var autoloads: Dictionary = {}
	for autoload_name: String in AUTOLOADS:
		autoloads[autoload_name] = get_tree().root.get_node_or_null(NodePath(autoload_name)) != null
		if not bool(autoloads[autoload_name]):
			failures.append("Missing autoload: " + autoload_name)
	if str(options.get("nonce", "")).length() != 32:
		failures.append("Missing nonce/options")
	print("MOVEMENT_PREFLIGHT_STARTED ", JSON.stringify({"nonce": options.get("nonce")}))
	var result: Dictionary = {}
	if failures.is_empty():
		# Do not preload this script: parse it after autoload registration.
		var driver_script: Script = load("res://diagnostic/behavior_driver.gd") as Script
		if driver_script == null or not driver_script.can_instantiate():
			failures.append("Driver failed to load")
		else:
			var driver: RefCounted = driver_script.new() as RefCounted
			result = await driver.call("run", self, options)
			for failure: String in result.get("failures", []):
				failures.append(failure)
	var audio: Node = get_tree().root.get_node_or_null("AudioManager")
	var drained: bool = false
	if audio != null:
		drained = bool(await audio.call("shutdown"))
	if not drained:
		failures.append("AudioManager.shutdown did not drain")
	await get_tree().process_frame
	await get_tree().process_frame
	result.merge({"ok": failures.is_empty(), "failures": failures,
		"nonce": options.get("nonce"), "autoloads": autoloads, "audio_drained": drained,
		"exe_path": OS.get_executable_path(),
		"exe_sha256": FileAccess.get_sha256(OS.get_executable_path()),
		"user_data_dir": OS.get_user_data_dir(), "resolution": [
			get_tree().root.size.x, get_tree().root.size.y],
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"audio_driver": AudioServer.get_driver_name(), "engine": Engine.get_version_info(),
		"source_commit": options.get("source_commit"),
		"context": "controlled_fixed_step_fixture_not_natural_play_or_release"}, true)
	var file: FileAccess = FileAccess.open(str(options.get("report_path", "")), FileAccess.WRITE)
	if file == null:
		push_error("Could not write preflight report")
		get_tree().quit(2)
		return
	file.store_string(JSON.stringify(result))
	file.close()
	print("MOVEMENT_PREFLIGHT_SHUTDOWN ", JSON.stringify({"nonce": options.get("nonce"),
		"ok": failures.is_empty(), "audio_drained": drained}))
	get_tree().quit(0 if failures.is_empty() else 1)
