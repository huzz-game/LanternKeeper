extends Node
## 音频播放管理器：管理双曲目 BGM 切换（圣所慢节奏哥特弦乐 vs 深渊/Boss 高燃工业合成器）与 6 路 SFX 对象池。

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


func play_bgm(bgm_name: StringName) -> void:
	if _music_player == null:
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
	if _players.is_empty():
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


func _on_music_player_finished() -> void:
	if _bgm_enabled and _music_player != null and DisplayServer.get_name() != "headless":
		_music_player.play()
