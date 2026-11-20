extends Node
## 全局音频管理器：分轨混音（Music 中频让位 + SFX_Weapon 防疲劳低通 + SFX_Impact/Priority/UI）、
## 同类并发限制、无调性物理微扰动 vs 有调性奖励锁音高、以及高优先事件瞬时压低 BGM。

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

const SFX_BUS: Dictionary[StringName, StringName] = {
	&"ui_hover": &"SFX_UI",
	&"ui_click": &"SFX_UI",
	&"card_select": &"SFX_UI",
	&"card_reroll": &"SFX_UI",
	&"level_up": &"SFX_UI",
	&"pickup": &"SFX_UI",
	&"wpn_firefly": &"SFX_Weapon",
	&"wpn_beacon_stake": &"SFX_Weapon",
	&"wpn_pulse": &"SFX_Weapon",
	&"wpn_star": &"SFX_Weapon",
	&"wpn_prism": &"SFX_Weapon",
	&"wpn_dandelion": &"SFX_Weapon",
	&"shoot": &"SFX_Weapon",
	&"hit": &"SFX_Impact",
	&"wpn_beacon_loop": &"SFX_Impact",
	&"shield_break": &"SFX_Impact",
	&"flare": &"SFX_Priority",
	&"awaken": &"SFX_Priority",
	&"player_hurt": &"SFX_Priority",
	&"boss_alert": &"SFX_Priority",
}

## 有调性奖励音效锁定 1.0 音高，避免随机抖动导致与 BGM 跑调。
const TONAL_LOCKED_SFX: Dictionary[StringName, bool] = {
	&"card_select": true,
	&"level_up": true,
	&"awaken": true,
	&"pickup": true,
	&"boss_alert": true,
}

## 高频音效最小触发间隔（微秒），配合并发数上限防止叠音疲劳。
const SFX_MIN_INTERVAL_USEC: Dictionary[StringName, int] = {
	&"ui_hover": 65000,
	&"ui_click": 35000,
	&"hit": 85000,
	&"pickup": 90000,
	&"wpn_firefly": 115000,
	&"wpn_prism": 90000,
	&"wpn_star": 95000,
	&"wpn_pulse": 120000,
	&"wpn_dandelion": 100000,
	&"wpn_beacon_stake": 80000,
	&"shoot": 110000,
}

const SFX_MAX_CONCURRENT: Dictionary[StringName, int] = {
	&"hit": 2,
	&"wpn_firefly": 2,
	&"wpn_prism": 2,
	&"wpn_star": 2,
	&"wpn_pulse": 2,
	&"wpn_dandelion": 2,
	&"shoot": 2,
}

const SFX_BASE_DB: Dictionary[StringName, float] = {
	&"ui_hover": -9.0,
	&"ui_click": -2.5,
	&"card_select": -1.5,
	&"card_reroll": -2.0,
	&"level_up": -0.5,
	&"awaken": 0.5,
	&"wpn_firefly": -5.5,
	&"wpn_beacon_stake": -3.0,
	&"wpn_beacon_loop": 0.0,
	&"wpn_pulse": -2.5,
	&"wpn_star": -3.5,
	&"wpn_prism": -3.5,
	&"wpn_dandelion": -3.5,
	&"shoot": -5.5,
	&"hit": -4.5,
	&"pickup": -2.5,
	&"flare": 0.0,
	&"shield_break": -0.5,
	&"player_hurt": 1.0,
	&"boss_alert": 0.5,
}

var _players: Array[AudioStreamPlayer] = []
var _player_tags: Array[StringName] = []
var _next_index: int = 0
var _bgm_enabled: bool = true
var _bgm_ducked: bool = false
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
			_player_tags.append(&"")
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
	var target_db: float = -5.5 if _bgm_ducked else 0.0
	if DisplayServer.get_name() == "headless":
		_music_player.stream = stream
		_music_player.volume_db = target_db
		return
	if _music_player.playing:
		_bgm_tween = create_tween().set_ignore_time_scale(true)
		_bgm_tween.tween_property(_music_player, "volume_db", -24.0, 0.22)
		_bgm_tween.tween_callback(func() -> void:
			if _shutdown_started or _music_player == null:
				return
			_music_player.stream = stream
			_music_player.play()
		)
		_bgm_tween.tween_property(_music_player, "volume_db", target_db, 0.30)
	else:
		_music_player.stream = stream
		_music_player.volume_db = -18.0
		_music_player.play()
		_bgm_tween = create_tween().set_ignore_time_scale(true)
		_bgm_tween.tween_property(_music_player, "volume_db", target_db, 0.30)


func set_bgm_ducked(ducked: bool) -> void:
	if _shutdown_started or _music_player == null:
		return
	_bgm_ducked = ducked
	var target_db: float = -5.5 if ducked else 0.0
	if _bgm_tween != null:
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_ignore_time_scale(true)
	_bgm_tween.tween_property(_music_player, "volume_db", target_db, 0.18)


func _pulse_bgm_duck(dip_db: float = -3.8, hold_seconds: float = 0.28) -> void:
	if _shutdown_started or _music_player == null or _bgm_ducked \
			or DisplayServer.get_name() == "headless":
		return
	if _bgm_tween != null:
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_ignore_time_scale(true)
	_bgm_tween.tween_property(_music_player, "volume_db", dip_db, 0.05)
	_bgm_tween.tween_interval(hold_seconds)
	_bgm_tween.tween_property(_music_player, "volume_db", 0.0, 0.35)


func set_music_pitch(pitch: float) -> void:
	if _music_player != null:
		_music_player.pitch_scale = clampf(pitch, 0.75, 1.35)


func play_sfx(sfx_name: StringName, pitch_jitter: float = 0.05,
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
	var max_conc: int = SFX_MAX_CONCURRENT.get(sfx_name, 0)
	var player_idx: int = -1
	if max_conc > 0:
		var active_same: int = 0
		var oldest_same: int = -1
		for i: int in range(_players.size()):
			if _player_tags[i] == sfx_name and _players[i].playing:
				active_same += 1
				if oldest_same == -1:
					oldest_same = i
		if active_same >= max_conc and oldest_same >= 0:
			player_idx = oldest_same
	if player_idx < 0:
		player_idx = _pick_player_index()
	_sfx_last_usec[sfx_name] = now_usec
	_last_sfx = sfx_name
	var player: AudioStreamPlayer = _players[player_idx]
	_player_tags[player_idx] = sfx_name
	var bus_name: StringName = SFX_BUS.get(sfx_name, &"SFX")
	player.bus = bus_name if AudioServer.get_bus_index(bus_name) >= 0 else &"SFX"
	player.stream = stream
	var vol_humanize: float = 0.0 if TONAL_LOCKED_SFX.has(sfx_name) \
		else _pitch_rng.randf_range(-0.9, 0.6)
	player.volume_db = SFX_BASE_DB.get(sfx_name, 0.0) + volume_offset_db + vol_humanize
	if TONAL_LOCKED_SFX.has(sfx_name) or pitch_jitter <= 0.0:
		player.pitch_scale = 1.0
	else:
		player.pitch_scale = _pitch_rng.randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()
	if bus_name == &"SFX_Priority":
		_pulse_bgm_duck(-3.8 if sfx_name != &"player_hurt" else -2.5,
			0.45 if sfx_name in [&"awaken", &"boss_alert"] else 0.22)


func _pick_player_index() -> int:
	for step: int in range(_players.size()):
		var idx: int = (_next_index + step) % _players.size()
		if not _players[idx].playing:
			_next_index = (idx + 1) % _players.size()
			return idx
	var fallback: int = _next_index
	_next_index = (_next_index + 1) % _players.size()
	return fallback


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
