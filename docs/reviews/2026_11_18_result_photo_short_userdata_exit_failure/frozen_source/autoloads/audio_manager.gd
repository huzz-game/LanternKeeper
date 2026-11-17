extends Node
## 音频播放管理器：管理双曲目 BGM 切换（圣所慢节奏哥特弦乐 vs 深渊/Boss 高燃工业合成器）与 6 路 SFX 对象池。

signal shutdown_completed(drained: bool)

const BGM_STREAMS: Dictionary[StringName, AudioStream] = {
	&"flowers": preload("res://assets/audio/music/flowers_at_dawn.wav"),
	&"sanctuary": preload("res://assets/audio/music/sanctuary_theme.wav"),
	&"abyss_battle": preload("res://assets/audio/music/abyss_battle_theme.wav"),
}

const SFX_STREAMS: Dictionary[StringName, AudioStream] = {
	&"shoot": preload("res://assets/audio/sfx/shoot.wav"),
	&"hit": preload("res://assets/audio/sfx/hit.wav"),
	&"pickup": preload("res://assets/audio/sfx/pickup.wav"),
	&"level_up": preload("res://assets/audio/sfx/level_up.wav"),
	&"flare": preload("res://assets/audio/sfx/flare.wav"),
	&"boss_alert": preload("res://assets/audio/sfx/boss_alert.wav"),
}

var _players: Array[AudioStreamPlayer] = []
var _next_index: int = 0
var _bgm_enabled: bool = true
var _current_bgm: StringName = &"sanctuary"
var _pitch_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _shutdown_started: bool = false
var _shutdown_complete: bool = false
var _shutdown_drained: bool = false

@onready var _music_player: AudioStreamPlayer = %MusicPlayer


func _ready() -> void:
	_pitch_rng.seed = 3047
	process_mode = Node.PROCESS_MODE_ALWAYS
	for child in get_children():
		var player := child as AudioStreamPlayer
		if player != null and player != _music_player:
			_players.append(player)
	if _music_player != null and DisplayServer.get_name() != "headless":
		_music_player.play()


func _exit_tree() -> void:
	# Best effort for editor/forced exits. Normal application exit awaits shutdown().
	_shutdown_started = true
	_bgm_enabled = false
	_stop_players()


func play_bgm(bgm_name: StringName) -> void:
	if _shutdown_started or _music_player == null:
		return
	var stream_variant: Variant = BGM_STREAMS.get(bgm_name, null)
	var stream: AudioStream = stream_variant as AudioStream
	if stream == null:
		return
	if _current_bgm == bgm_name and _music_player.stream == stream:
		if not _music_player.playing and DisplayServer.get_name() != "headless":
			_music_player.play()
		return
	_current_bgm = bgm_name
	_music_player.stream = stream
	if DisplayServer.get_name() != "headless":
		_music_player.play()


func set_music_pitch(pitch: float) -> void:
	if _music_player != null:
		_music_player.pitch_scale = clampf(pitch, 0.75, 1.35)


func play_sfx(sfx_name: StringName, pitch_jitter: float = 0.04) -> void:
	if _shutdown_started or _players.is_empty():
		return
	var stream_variant: Variant = SFX_STREAMS.get(sfx_name, null)
	var stream: AudioStream = stream_variant as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer = _players[_next_index]
	_next_index = (_next_index + 1) % _players.size()
	player.stream = stream
	if pitch_jitter > 0.0:
		player.pitch_scale = _pitch_rng.randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	else:
		player.pitch_scale = 1.0
	player.play()


## Stops BGM/SFX and lets the audio thread release queued playback references.
## Use before SceneTree.quit(), after stopping gameplay. Fixed-FPS simulation does
## not advance the audio clock, so this observes a real mix with a wall-clock bound.
func shutdown(grace_seconds: float = 0.25) -> bool:
	if _shutdown_complete:
		return _shutdown_drained
	if _shutdown_started:
		var result: bool = await shutdown_completed
		return result
	_shutdown_started = true
	_bgm_enabled = false
	_stop_players()
	var tree: SceneTree = get_tree()
	var deadline: int = Time.get_ticks_usec() \
		+ int(clampf(grace_seconds, 0.02, 0.5) * 1000000.0)
	var initial_mix_usec: int = Time.get_ticks_usec() \
		- int(AudioServer.get_time_since_last_mix() * 1000000.0)
	while Time.get_ticks_usec() < deadline:
		await tree.process_frame
		var current_mix_usec: int = Time.get_ticks_usec() \
			- int(AudioServer.get_time_since_last_mix() * 1000000.0)
		# Compare mix timestamps, not the sawtooth phase: a slow frame may span
		# several mixes. One millisecond also excludes getter/timer sampling jitter.
		if current_mix_usec > initial_mix_usec + 1000:
			_shutdown_drained = true
			break
	# A main-thread update after the mix releases the server's pending references.
	await tree.process_frame
	_shutdown_complete = true
	shutdown_completed.emit(_shutdown_drained)
	return _shutdown_drained


func _stop_players() -> void:
	for child: Node in get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null:
			player.stop()
			player.stream = null


func _on_music_player_finished() -> void:
	if _bgm_enabled and _music_player != null and DisplayServer.get_name() != "headless":
		_music_player.play()
