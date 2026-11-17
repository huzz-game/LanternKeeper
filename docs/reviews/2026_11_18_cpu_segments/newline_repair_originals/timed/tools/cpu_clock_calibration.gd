extends SceneTree
const PROBE: Script = preload("res://tools/cpu_segments.gd")
func _initialize() -> void:
	var rows: Array[Dictionary] = []
	var checksum: int = 0
	for repeat: int in range(9):
		for mode: int in [repeat % 3, (repeat + 1) % 3, (repeat + 2) % 3]:
			PROBE.configure(mode == 2)
			var started: int = Time.get_ticks_usec()
			for index: int in range(20000):
				if mode == 0:
					checksum += index % 2
				else:
					var tick: int = PROBE.begin()
					checksum += index % 2
					PROBE.finish(0, tick)
			rows.append({"repeat": repeat, "mode": mode, "iterations": 20000,
				"wall_usec": Time.get_ticks_usec() - started,
				"calls": PROBE.calls[0], "inclusive_usec": PROBE.usec[0]})
	var file: FileAccess = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(JSON.stringify({"rows": rows, "checksum": checksum,
		"caveat": "Synthetic loop incl branch; no gameplay correction or subtraction"}))
	file.close()
	quit()
