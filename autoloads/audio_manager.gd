extends Node
## 全局音频管理器：管理多场景专属 BGM（主菜单/萤乡营地/草坡/晶石洞/夜魇首领战）与 12 路防叠音爆音 SFX 对象池。

signal shutdown_completed(drained: bool)

const BGM_STREAMS: Dictionary[StringName, AudioStream] = {
	&"menu": preload("res://assets/audio/music/bgm_menu.wav"),
	&"village": preload("res://assets/audio/music/bgm_village.wav"),
	&"meadow": preload("res://assets/audio/music/bgm_meadow.wav"),
	&"crystal": preload("res://assets/audio/music/bgm_crystal.wav"),
	&"boss": preload("res://assets/audio/music/bgm_boss.wav"),
	&"flowers": preload("res://assets/audio/music/flowers_at_dawn.wav"),
	&"sanctuary": preload("res://assets/audio/music/sanctuary_theme.wav"),
	&"abyss_battle": preload("res://assets/audio/music/abyss_battle_theme.wav"),
}

const SFX_STREAMS: Dictionary[StringName, AudioStream] = {
	&"ui_hover": preload("res://assets/audio/sfx/ui_hover.wav"),
	&"ui_click": preload("res://assets/audio/sfx/ui_click.wav"),
	&"card_select": preload("res://assets/audio/sfx/card_select.wav"),
	&"card_reroll": preload("res://assets/audio/sfx/card_reroll.wav"),
	&"level_up": preload("res://assets/audio/sfx/level_up.wav"),
	&"awaken": preload("res://assets/audio/sfx/awaken.wav"),
	&"wpn_firefly": preload("res://assets/audio/sfx/wpn_firefly.wav"),
	&"wpn_beacon_stake": preload("res://assets/audio/sfx/wpn_beacon_stake.wav"),
	&"wpn_beacon_loop": preload("res://assets/audio/sfx/wpn_beacon_loop.wav"),
	&"wpn_pulse": preload("res://assets/audio/sfx/wpn_pulse.wav"),
	&"wpn_star": preload("res://assets/audio/sfx/wpn_star.wav"),
	&"wpn_prism": preload("res://assets/audio/sfx/wpn_prism.wav"),
	&"wpn_dandelion": preload("res://assets/audio/sfx/wpn_dandelion.wav"),
	&"shoot": preload("res://assets/audio/sfx/shoot.wav"),
	&"hit": preload("res://assets/audio/sfx/hit.wav"),
	&"pickup": preload("res://assets/audio/sfx/pickup.wav"),
	&"flare": preload("res://assets/audio/sfx/flare.wav"),
	&"shield_break": preload("res://assets/audio/sfx/shield_break.wav"),
	&"player_hurt": preload("res://assets/audio/sfx/player_hurt.wav"),
	&"boss_alert": preload("res://assets/audio/sfx/boss_alert.wav"),
}

const SFX_MIN_INTERVAL_USEC: Dictionary[StringName, int] = {
	&"ui_hover": 65000,
	&"ui_click": 35000,
	&"hit": 95000,
	&"pickup": 80000,
	&"wpn_firefly": 110000,
	&"wpn_prism": 80000,
	&"wpn_star": 75000,
	&"wpn_pulse": 95000,
	&"wpn_dandelion": 85000,
	&"wpn_beacon_stake": 70000,
	&"shoot": 110000,
}

const SFX_BASE_DB: Dictionary[StringName, float] = {
	&"ui_hover": -8.5,
	&"ui_click": -2.0,
	&"card_select": -1.0,
	&"card_reroll": -1.5,
	&"level_up": -0.5,
	&"awaken": 0.0,
	&"wpn_firefly": -5.5,
	&"wpn_beacon_stake": -2.5,
	&"wpn_beacon_loop": -0.5,
	&"wpn_pulse": -3.0,
	&"wpn_star": -3.5,
	&"wpn_prism": -3.5,
	&"wpn_dandelion": -3.5,
	&"shoot": -5.5,
	&"hit": -6.0,
	&"pickup": -2.5,
	&"flare": -1.5,
	&"shield_break": -0.5,
	&"player_hurt": 0.0,
	&"boss_alert": -0.5,
}

var _players: Array[AudioStreamPlayer] = []
var _next_index: int = 0
var _bgm_enabled: bool = true
var _current_bgm: StringName = &"menu"
var _last_sfx: StringName = &""
var _sfx_last_usec: Dictionary[StringName, int] = {}
var _pitch_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bgm_tween: Tween = null
var _shutdown_started: bool = false
var _shutdown_complete: bool = false
var _shutdown_drained: bool = false

@onready var _music_player: AudioStreamPlayer = %MusicPlayer


func _ready() -> void:
	_pitch_rng.seed = 3047
	process_mode = Node.PROCESS_MODE_ALWAYS
	for child: Node in get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player != _music_player:
			_players.append(player)
	if _music_player != null and DisplayServer.get_name() != "headless":
		_music_player.play()


func _exit_tree() -> void:
	_shutdown_started = true
	_bgm_enabled = false
	if _bgm_tween != null:
		_bgm_tween.kill()
		_bgm_tween = null
	_stop_players()


func current_bgm() -> StringName:
	return _current_bgm


func last_sfx() -> StringName:
	return _last_sfx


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
	if _bgm_tween != null:
		_bgm_tween.kill()
		_bgm_tween = null
	_music_player.stream = stream
	_music_player.volume_db = 0.0
	if DisplayServer.get_name() != "headless":
		_music_player.play()


func set_bgm_ducked(ducked: bool) -> void:
	if _shutdown_started or _music_player == null:
		return
	var target_db: float = -5.5 if ducked else 0.0
	if _bgm_tween != null:
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_ignore_time_scale(true)
	_bgm_tween.tween_property(_music_player, "volume_db", target_db, 0.18)


func set_music_pitch(pitch: float) -> void:
	if _music_player != null:
		_music_player.pitch_scale = clampf(pitch, 0.75, 1.35)


func play_sfx(sfx_name: StringName, pitch_jitter: float = 0.04,
		volume_offset_db: float = 0.0) -> void:
	if _shutdown_started or _players.is_empty():
		return
	var stream_variant: Variant = SFX_STREAMS.get(sfx_name, null)
	var stream: AudioStream = stream_variant as AudioStream
	if stream == null:
		return
	var now_usec: int = Time.get_ticks_usec()
	var min_gap: int = SFX_MIN_INTERVAL_USEC.get(sfx_name, 0)
	if min_gap > 0 and _sfx_last_usec.has(sfx_name):
		var elapsed_usec: int = now_usec - _sfx_last_usec[sfx_name]
		if elapsed_usec >= 0 and elapsed_usec < min_gap:
			return
	_sfx_last_usec[sfx_name] = now_usec
	_last_sfx = sfx_name
	var player: AudioStreamPlayer = _players[_next_index]
	_next_index = (_next_index + 1) % _players.size()
	player.stream = stream
	player.volume_db = SFX_BASE_DB.get(sfx_name, 0.0) + volume_offset_db
	if pitch_jitter > 0.0:
		player.pitch_scale = _pitch_rng.randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	else:
		player.pitch_scale = 1.0
	player.play()


## Stops BGM/SFX and lets the audio thread release queued playback references.
func shutdown(grace_seconds: float = 0.25) -> bool:
	if _shutdown_complete:
		return _shutdown_drained
	if _shutdown_started:
		var result: bool = await shutdown_completed
		return result
	_shutdown_started = true
	_bgm_enabled = false
	if _bgm_tween != null:
		_bgm_tween.kill()
		_bgm_tween = null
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
		if current_mix_usec > initial_mix_usec + 1000:
			_shutdown_drained = true
			break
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
