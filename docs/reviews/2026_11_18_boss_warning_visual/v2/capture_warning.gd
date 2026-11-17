extends SceneTree
## Load project-typed capture code only after normal project autoload initialization.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var script: Script = load("res://tools/tests/boss_warning_visual/capture_worker.gd")
	var worker: RefCounted = script.new()
	await worker.run(self)
	worker = null
	script = null
	var drained: bool = await root.get_node("AudioManager").shutdown()
	print("BOSS_VISUAL_AUDIO_DRAINED " + str(drained))
	assert(drained)
	quit(0)
