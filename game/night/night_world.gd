class_name NightWorld
extends Node2D
## 新版局内组合根：数据模型、地图、实体池、灯桩结界与多特性暗影的协调器。

signal choices_requested
signal player_fell
signal dawn_reached
signal notice_posted(text: String)

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const ABILITY_ART: Texture2D = preload("res://assets/vfx/ability_icons.png")
const BEACON_ICON: Texture2D = preload("res://assets/vfx/icons/beacon.tres")
const GLOW_TEX: Texture2D = preload("res://assets/shaders/vfx_soft_glow.tres")
const ELITE_DAWN_STEPS: Array[float] = [0.22, 0.40, 0.58, 0.74]
const SEPARATION_CELL_SIZE: float = 64.0
const KNOCKBACK_SOURCES: Dictionary[String, float] = {
	"sig_tong": 240.0,
	"pulse": 215.0,
	"sig_hua": 135.0,
	"passive_wave": 180.0,
	"active": 210.0,
	"ultimate": 230.0,
	"radiant_nova": 195.0,
	"beacon_loop": 185.0,
	"moth_blast": 190.0,
	"revive": 260.0,
}

var session: NightSession
var running: bool = false
var time_scale: float = 1.0
var debug_disabled_slots: Array[bool] = [false, false, false, false, false]
var enemies: Array[ShadowEnemy] = []
var shots: Array[GlimmerShot] = []
var glimmers: Array[Glimmer] = []
var catalysts: Array[CatalystChest] = []
var lamps: Array[StreetLamp] = []
var crystals: Array[Node2D] = []
var cooldowns: Dictionary[String, float] = {}
var cooldown_durations: Dictionary[String, float] = {}
var summons: Array[Dictionary] = []
var beacons: Array[Dictionary] = []
var leylines: Array[Dictionary] = []
var hazards: Array[Dictionary] = []
var boss: ShadowEnemy
var active_left: float = 0.0
var ultimate_left: float = 0.0
var eclipse_left: float = 0.0
var boss_max: float = 0.0
var boss_hp: float = 0.0
var boss_name: String = ""
var _spawn_left: float = 0.0
var _wave_seq: int = 0
var _grid_left: float = 0.0
var _tide_left: float = 90.0
var _invulnerable_left: float = 0.0
var _next_elite: float = 0.25
var _elite_step: int = 0
var _tide_warned: bool = false
var _early_worm_spawned: bool = false
var _shake: float = 0.0
var _impact_left: float = 0.0
var _flare_boost_left: float = 0.0
var _dash_left: float = 0.0
var _beam_left: float = 0.0
var _beam_tick: float = 0.0
var _beam_direction: Vector2 = Vector2.RIGHT
var _meteors_left: int = 0
var _meteor_tick: float = 0.0
var _fog_left: float = 0.0
var _fog_tick: float = 0.0
var _fog_center: Vector2 = Vector2.ZERO
var _fog_lamp_center: Vector2 = Vector2.ZERO
var _fog_has_lamp: bool = false
var _beacon_seq: int = 0
var _burn_tick_left: float = 0.5
var _hero_shield: float = 0.0
var _tong_hu_cd_left: float = 0.0
var _guard_shield: float = 0.0
var _guard_speed_left: float = 0.0
var _barrier_shield: float = 0.0
var _barrier_cd_left: float = 0.0
var _barrier_max_seen: float = 0.0
var _leech_cd_left: float = 0.0
var _hua_ling_steps: float = 0.0
var _double_cast_ready: bool = false
var _passive_pulse_left: float = 0.0
var _last_hero_pos: Vector2 = Vector2.ZERO
var _sig_cd_left: float = 0.0
var _radiant_shield: float = 0.0
var _radiant_nova_cd: float = 0.0
var _star_rifts: Array[Dictionary] = []
var _slash_arcs: Array[Dictionary] = []
var _iterating_shots: bool = false
var _ah_ying_cast_stacks: int = 0
var _xing_chuan_crit_stacks: int = 0
var _hua_ling_haste_left: float = 0.0
var _pending_telegraphs: Array[Dictionary] = []
var _boss_pattern_idx: int = 0
var _boss_last_phase: int = 1
var _boss_followup_left: float = 0.0
var _boss_followup_waves: int = 0
var _boss_death_left: float = 0.0
var _boss_death_duration: float = 2.5
var _boss_death_tick: float = 0.0
var _boss_death_pos: Vector2 = Vector2.ZERO
var _dmg_pop_seq: int = 0
var _frame_hit_vfx: int = 0
var _pending_explosions: Array[Dictionary] = []
var _orbit_hit_icd: Dictionary[int, float] = {}
var hurt_vignette: float = 0.0
var shield_vignette: float = 0.0

@onready var field: BloomField = $BloomField
@onready var _world_vfx: WorldVfxLayer = $WorldVfxLayer
@onready var trail: TrailRecorder = $TrailRecorder
@onready var hero: LanternHero = $LanternHero
@onready var _enemy_pool: ObjectPool = $EnemyPool
@onready var _shot_pool: ObjectPool = $ShotPool
@onready var _glimmer_pool: ObjectPool = $GlimmerPool
@onready var _catalyst_pool: ObjectPool = $CatalystPool
@onready var _burst_pool: ObjectPool = $BurstPool
@onready var _spark_pool: ObjectPool = $SparkPool
@onready var _damage_number_pool: ObjectPool = $DamageNumberPool
@onready var _death_fx_pool: ObjectPool = $DeathFxPool
@onready var _lamps_root: Node2D = $Lamps
@onready var _crystals: Node2D = $Crystals
@onready var _scenery: MeadowScenery = $MeadowScenery


func _ready() -> void:
	for child: Node in _lamps_root.get_children():
		lamps.append(child as StreetLamp)
	for child: Node in _crystals.get_children():
		crystals.append(child as Node2D)
	if get_parent() == get_tree().root:
		var standalone: NightSession = NightSession.new()
		standalone.setup(CONTENT, "ah_ying", {}, 42)
		start(standalone)


func start(model: NightSession) -> void:
	stop()
	session = model
	field.cave = session.map_id == "crystal"
	field.flowers_enabled = false
	field.reset()
	trail.reset()
	trail.visible = false
	hero.reset()
	hero.apply_character(str(session.character.id))
	hero.camera.enabled = true
	for lamp: StreetLamp in lamps:
		lamp.reset()
	_crystals.visible = field.cave
	cooldowns.clear()
	cooldown_durations.clear()
	summons.clear()
	beacons.clear()
	leylines.clear()
	hazards.clear()
	boss = null
	boss_hp = 0.0
	boss_max = 0.0
	active_left = 0.0
	ultimate_left = 0.0
	eclipse_left = 0.0
	_impact_left = 0.0
	_flare_boost_left = 0.0
	_dash_left = 0.0
	_beam_left = 0.0
	_beam_tick = 0.0
	_meteors_left = 0
	_meteor_tick = 0.0
	_fog_left = 0.0
	_fog_tick = 0.0
	_fog_center = Vector2.ZERO
	_fog_lamp_center = Vector2.ZERO
	_fog_has_lamp = false
	_beacon_seq = 0
	_burn_tick_left = 0.5
	_tong_hu_cd_left = 0.0
	_hero_shield = session.tong_hu_max_shield() \
		if str(session.character.id) == "tong_hu" else 0.0
	_guard_shield = 0.0
	_guard_speed_left = 0.0
	_barrier_shield = session.barrier_max_shield()
	_barrier_cd_left = 0.0
	_barrier_max_seen = _barrier_shield
	_leech_cd_left = 0.0
	_hua_ling_steps = 0.0
	_double_cast_ready = false
	_passive_pulse_left = 0.0
	_last_hero_pos = hero.position
	_sig_cd_left = 0.0
	_radiant_shield = 0.0
	_radiant_nova_cd = 0.0
	_star_rifts.clear()
	_slash_arcs.clear()
	_iterating_shots = false
	_ah_ying_cast_stacks = 0
	_xing_chuan_crit_stacks = 0
	_hua_ling_haste_left = 0.0
	_shake = 0.0
	_spawn_left = 0.8
	_wave_seq = 0
	_grid_left = 0.0
	_tide_left = 70.0 if session.depth >= 3 else CONTENT.tide_interval
	_elite_step = 0
	while _elite_step < ELITE_DAWN_STEPS.size() and session.dawn >= ELITE_DAWN_STEPS[_elite_step]:
		_elite_step += 1
	_next_elite = ELITE_DAWN_STEPS[_elite_step] \
		if _elite_step < ELITE_DAWN_STEPS.size() else 0.85
	_invulnerable_left = 2.0
	_tide_warned = false
	_early_worm_spawned = false
	visible = true
	reset_debug_disabled_slots()
	running = true


func is_debug_slot_disabled(slot_index: int) -> bool:
	return slot_index >= 0 and slot_index < debug_disabled_slots.size() \
		and debug_disabled_slots[slot_index]


func is_debug_signature_disabled() -> bool:
	return is_debug_slot_disabled(0)


func is_debug_art_disabled(art_id: String) -> bool:
	if session == null or art_id.is_empty():
		return false
	var idx: int = 0
	for key: String in session.arts:
		if key == art_id:
			return is_debug_slot_disabled(idx + 1)
		idx += 1
	return false


func are_all_debug_skill_slots_disabled() -> bool:
	for disabled: bool in debug_disabled_slots:
		if not disabled:
			return false
	return true


func reset_debug_disabled_slots() -> void:
	for i: int in range(debug_disabled_slots.size()):
		debug_disabled_slots[i] = false


func set_debug_slot_disabled(slot_index: int, disabled: bool) -> void:
	if slot_index < 0 or slot_index >= debug_disabled_slots.size():
		return
	debug_disabled_slots[slot_index] = disabled
	if disabled:
		_clear_active_skill_for_slot(slot_index)
	queue_redraw()


func set_all_debug_slots_disabled(disabled: bool) -> void:
	for i: int in range(debug_disabled_slots.size()):
		debug_disabled_slots[i] = disabled
		if disabled:
			_clear_active_skill_for_slot(i)
	queue_redraw()


func _clear_active_skill_for_slot(slot_index: int) -> void:
	if session == null:
		return
	if slot_index == 0:
		var sig_id: String = session.signature_id
		for idx: int in range(shots.size() - 1, -1, -1):
			var shot: GlimmerShot = shots[idx]
			if shot.enemy_shot:
				continue
			var is_sig_shot: bool = shot.kind == sig_id \
				or (sig_id == "sig_ying" and shot.kind == "firefly") \
				or (sig_id == "sig_hua" and shot.kind == "star" and shot.evolved)
			if is_sig_shot:
				shots.remove_at(idx)
				if _shot_pool != null:
					_shot_pool.release(shot)
		_star_rifts.clear()
		_slash_arcs.clear()
		if _world_vfx != null:
			_world_vfx.sync_rifts(_star_rifts)
		return
	var art_keys: Array = session.arts.keys()
	var art_idx: int = slot_index - 1
	if art_idx < 0 or art_idx >= art_keys.size():
		return
	var art_id: String = str(art_keys[art_idx])
	for idx: int in range(shots.size() - 1, -1, -1):
		var shot: GlimmerShot = shots[idx]
		if not shot.enemy_shot and shot.kind == art_id:
			shots.remove_at(idx)
			if _shot_pool != null:
				_shot_pool.release(shot)
	if art_id == "beacon":
		beacons.clear()
		leylines.clear()
	elif art_id == "lantern":
		for s_idx: int in range(summons.size() - 1, -1, -1):
			if not bool(summons[s_idx].get("tower", false)):
				summons.remove_at(s_idx)
	elif art_id == "orbit":
		_orbit_hit_icd.clear()


func _gain_energy(amount: float, allow_during_ult: bool = false) -> void:
	if session == null or amount <= 0.0:
		return
	if ultimate_left > 0.0 and not allow_during_ult:
		return
	if session.add_energy(amount):
		AudioManager.play_sfx(&"ui_confirm", 0.02)


func stop() -> void:
	running = false
	reset_debug_disabled_slots()
	if _enemy_pool != null:
		_enemy_pool.release_all()
		_shot_pool.release_all()
		_glimmer_pool.release_all()
		if _catalyst_pool != null:
			_catalyst_pool.release_all()
		_burst_pool.release_all()
		if _spark_pool != null:
			_spark_pool.release_all()
		if _damage_number_pool != null:
			_damage_number_pool.release_all()
		if _death_fx_pool != null:
			_death_fx_pool.release_all()
	_pending_explosions.clear()
	_orbit_hit_icd.clear()
	hurt_vignette = 0.0
	shield_vignette = 0.0
	enemies.clear()
	shots.clear()
	glimmers.clear()
	catalysts.clear()
	summons.clear()
	beacons.clear()
	leylines.clear()
	hazards.clear()
	_star_rifts.clear()
	_slash_arcs.clear()
	_radiant_shield = 0.0
	_radiant_nova_cd = 0.0
	_iterating_shots = false
	_ah_ying_cast_stacks = 0
	_xing_chuan_crit_stacks = 0
	_hua_ling_haste_left = 0.0
	_boss_pattern_idx = 0
	_boss_last_phase = 1
	_boss_followup_left = 0.0
	_boss_followup_waves = 0
	_boss_death_left = 0.0
	_boss_death_tick = 0.0
	_boss_death_pos = Vector2.ZERO
	_wave_seq = 0
	Engine.time_scale = 1.0
	visible = false
	_impact_left = 0.0
	_fog_left = 0.0
	_fog_tick = 0.0
	_fog_has_lamp = false
	eclipse_left = 0.0
	if _world_vfx != null:
		_world_vfx.clear_all()
	if hero != null:
		hero.set_shield_visual(false)
		hero.set_sun_aura(false)
		hero.camera.offset = Vector2.ZERO


func passive_hud_state() -> Dictionary:
	if session == null:
		return {}
	var hero_id: String = str(session.character.get("id", "ah_ying"))
	var mode: String = str(session.character.get("passive_mode", "proc"))
	var p_name: String = str(session.character.get("passive_name", "灯灵天赋"))
	var cd_left: float = 0.0
	var cd_max: float = 0.0
	var charge_ratio: float = 0.0
	var summary: String = ""
	match hero_id:
		"ah_ying":
			charge_ratio = float(_ah_ying_cast_stacks) / 4.0
			summary = "共鸣 %d/4  ·  火花伤害 %.0f" \
				% [_ah_ying_cast_stacks, session.ah_ying_spark_damage()]
		"hua_ling":
			charge_ratio = clampf(_hua_ling_steps / maxf(1.0, CONTENT.hua_ling_step_distance),
				0.0, 1.0)
			if _double_cast_ready:
				charge_ratio = 1.0
			summary = "流光蓄力 %d%%  ·  波纹伤害 %.0f" \
				% [roundi(charge_ratio * 100.0), session.hua_ling_wave_damage()]
		"xing_chuan":
			charge_ratio = float(_xing_chuan_crit_stacks) / 6.0
			summary = "星印 %d/6  ·  暴击倍率 %d%%" \
				% [_xing_chuan_crit_stacks, roundi(session.xing_chuan_crit_multiplier() * 100.0)]
		"tong_hu":
			cd_left = _tong_hu_cd_left
			cd_max = CONTENT.tong_hu_shield_cooldown
			summary = ("重构中 %.1fs" % cd_left) if cd_left > 0.0 \
				else ("当前护盾 %.0f / %.0f" % [_hero_shield, session.tong_hu_max_shield()])
	var sig_entry: Dictionary = session.signature_entry()
	var sig_name: String = str(sig_entry.get("awaken", "")) \
		if session.signature_awakened else str(sig_entry.get("name", "本命灯技"))
	var sig_power: float = session.signature_power(session.signature_rank,
		session.signature_awakened)
	return {"hero_id": hero_id, "name": p_name, "mode": mode,
		"description": str(session.character.get("passive", "")),
		"cd_left": cd_left, "cd_max": cd_max, "charge_ratio": charge_ratio,
		"pulse": _passive_pulse_left > 0.0 or _double_cast_ready,
		"shield_active": _hero_shield > 0.0 or _radiant_shield > 0.0,
		"summary": summary, "sig_id": session.signature_id, "sig_name": sig_name,
		"sig_rank": session.signature_rank, "sig_awakened": session.signature_awakened,
		"sig_power": sig_power, "radiant_shield": _radiant_shield}


func threat_indicators() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	if session == null or hero == null:
		return markers
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	var use_cam: bool = hero.camera != null and hero.camera.is_current()
	var cam_center: Vector2 = hero.camera.get_screen_center_position() if use_cam else hero.global_position
	var cam_zoom: Vector2 = hero.camera.zoom if use_cam else Vector2(1.15, 1.15)
	var light_r: float = effective_radius()
	for enemy: ShadowEnemy in enemies:
		if not enemy.alive or not (enemy.is_boss() or enemy.is_elite()):
			continue
		var screen_pos: Vector2 = vp_size * 0.5 + (enemy.global_position - cam_center) * cam_zoom
		var dist: float = enemy.position.distance_to(hero.position)
		var is_offscreen: bool = screen_pos.x < 56.0 or screen_pos.x > vp_size.x - 56.0 \
			or screen_pos.y < 68.0 or screen_pos.y > vp_size.y - 104.0
		var is_in_dark: bool = dist > light_r * 1.12
		if not is_offscreen and not is_in_dark:
			continue
		markers.append({
			"id": str(enemy.data.id),
			"name": str(enemy.data.name),
			"is_boss": enemy.is_boss(),
			"casting": enemy.boss_windup_left > 0.0 or enemy.cast_windup_left > 0.0,
			"screen_pos": screen_pos,
			"world_offset": enemy.position - hero.position,
			"distance": dist,
			"offscreen": is_offscreen,
			"in_dark": is_in_dark,
		})
	markers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["is_boss"]) != bool(b["is_boss"]):
			return bool(a["is_boss"])
		return float(a["distance"]) < float(b["distance"]))
	return markers


func total_shield() -> float:
	return _hero_shield + _guard_shield + _barrier_shield + _radiant_shield


func effective_radius() -> float:
	if session == null:
		return CONTENT.light_radius
	var mult: float = 1.6 if ultimate_left > 0.0 and str(session.character.id) == "ah_ying" else 1.0
	if _flare_boost_left > 0.0:
		mult *= CONTENT.flare_radius_multiplier
	if eclipse_left > 0.0:
		mult *= CONTENT.boss_eclipse_multiplier
	for enemy: ShadowEnemy in enemies:
		if enemy.alive and str(enemy.data.id) == "elite" \
			and enemy.position.distance_squared_to(hero.position) < 14400.0:
			mult *= 0.6
			break
	return session.radius() * mult


func _physics_process(delta: float) -> void:
	if not running or session == null or get_tree().paused:
		return
	var speed_mult: float = clampf(time_scale, 0.25, 4.0)
	if speed_mult <= 1.001:
		_step_simulation(delta)
		return
	var remaining: float = delta * speed_mult
	while remaining > 0.0001 and running and not get_tree().paused:
		var sub: float = minf(remaining, 1.0 / 60.0)
		remaining -= sub
		_step_simulation(sub)


func _step_simulation(delta: float) -> void:
	_frame_hit_vfx = 0
	if _boss_death_left > 0.0:
		_tick_boss_death_cinematic(delta)
		return
	var enemy_hitstop: bool = _impact_left > 0.0
	if enemy_hitstop:
		_impact_left = maxf(0.0, _impact_left - delta)
	active_left = maxf(0.0, active_left - delta)
	_flare_boost_left = maxf(0.0, _flare_boost_left - delta)
	ultimate_left = maxf(0.0, ultimate_left - delta)
	eclipse_left = maxf(0.0, eclipse_left - delta)
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	_guard_speed_left = maxf(0.0, _guard_speed_left - delta)
	_hua_ling_haste_left = maxf(0.0, _hua_ling_haste_left - delta)
	_passive_pulse_left = maxf(0.0, _passive_pulse_left - delta)
	_leech_cd_left = maxf(0.0, _leech_cd_left - delta)
	_tick_innate_passives_pre_move(delta)
	var radius: float = effective_radius()
	var move_speed: float = session.speed() * (1.25 if _guard_speed_left > 0.0 else 1.0) \
		* (1.18 if _hua_ling_haste_left > 0.0 else 1.0)
	if _is_in_hazard(hero.position):
		move_speed *= 0.72
	hero.step(delta, move_speed, CONTENT.arena_size * 0.5 - 24.0, radius)
	hero.set_health_visual(session.health, session.max_health(), total_shield(), delta)
	_tick_hua_ling_steps()
	field.view_center = hero.position
	field.light_position = hero.position
	field.light_radius = radius
	_scenery.light_position = hero.position
	_scenery.light_radius = radius
	session.advance_dawn(delta, 0.0)
	_grid_left -= delta
	if _grid_left <= 0.0:
		_grid_left = 0.1
		_tick_lamps()
	_tick_spawning(delta)
	_tick_hazards(delta)
	_tick_pending_explosions(delta)
	if not running:
		return
	if not enemy_hitstop:
		_tick_enemies(delta, radius)
	if not running:
		return
	_tick_beacons_and_leylines(delta)
	_tick_weapons(delta, radius)
	_tick_orbit_blades(delta, radius)
	_tick_character_effects(delta)
	_tick_shots(delta)
	_tick_glimmers(delta, radius * session.pickup_magnet_multiplier())
	_tick_catalysts(delta)
	_tick_events(delta)
	hurt_vignette = maxf(0.0, hurt_vignette - delta * 2.4)
	shield_vignette = maxf(0.0, shield_vignette - delta * 3.0)
	_shake = maxf(0.0, _shake - delta * 3.0)
	hero.camera.offset = Vector2(sin(session.elapsed * 73.0), cos(session.elapsed * 57.0)) \
		* _shake * _shake * 7.0 * Settings.screen_shake_scale
	_sync_world_vfx()
	queue_redraw()
	if session.pending_catalysts > 0 or session.pending_levels > 0:
		if get_parent() == get_tree().root:
			if session.pending_catalysts > 0:
				session.opening_catalyst = true
				session.apply_choice(session.catalyst_choices()[0])
			else:
				session.apply_choice(session.choices()[0])
		else:
			running = false
			choices_requested.emit()
	elif session.dawn >= 1.0:
		running = false
		dawn_reached.emit()


func _tick_innate_passives_pre_move(delta: float) -> void:
	_radiant_nova_cd = maxf(0.0, _radiant_nova_cd - delta)
	if _radiant_shield > 0.0:
		_radiant_shield = maxf(0.0, _radiant_shield - delta * 3.2)
	_tick_slash_and_rifts(delta)
	if session.health_regen() > 0.0 and session.health > 0.0 \
			and session.health < session.max_health():
		var before_regen: float = session.health
		session.health = minf(session.max_health(), session.health + session.health_regen() * delta)
		session.record_heal(session.health - before_regen)
	var max_bar: float = session.barrier_max_shield()
	if max_bar > _barrier_max_seen:
		_barrier_shield += max_bar - _barrier_max_seen
		_barrier_max_seen = max_bar
	if max_bar > 0.0:
		if _barrier_cd_left > 0.0:
			_barrier_cd_left = maxf(0.0, _barrier_cd_left - delta)
		elif _barrier_shield < max_bar:
			_barrier_shield = minf(max_bar, _barrier_shield + maxf(12.0, max_bar * 0.55) * delta)
	if str(session.character.id) == "tong_hu":
		var max_sh: float = session.tong_hu_max_shield()
		if _tong_hu_cd_left > 0.0:
			_tong_hu_cd_left = maxf(0.0, _tong_hu_cd_left - delta)
			if _tong_hu_cd_left <= 0.0:
				_hero_shield = max_sh
				_passive_pulse_left = 0.45
				burst(hero.position, 85.0, Color(1.0, 0.85, 0.48, 0.65))
		elif _hero_shield > 0.0 and _hero_shield < max_sh:
			_hero_shield = minf(max_sh, _hero_shield + delta * 1.5)


func _tick_slash_and_rifts(delta: float) -> void:
	for i: int in range(_slash_arcs.size() - 1, -1, -1):
		_slash_arcs[i]["left"] = float(_slash_arcs[i]["left"]) - delta
		if float(_slash_arcs[i]["left"]) <= 0.0:
			_slash_arcs.remove_at(i)
	for i: int in range(_star_rifts.size() - 1, -1, -1):
		_star_rifts[i]["left"] = float(_star_rifts[i]["left"]) - delta
		if float(_star_rifts[i]["left"]) <= 0.0:
			var r_pos: Vector2 = _star_rifts[i]["position"]
			var r_rad: float = float(_star_rifts[i]["radius"])
			var r_dmg: float = float(_star_rifts[i]["damage"])
			_star_rifts.remove_at(i)
			destroy_enemy_bolts_in_radius(r_pos, r_rad)
			area_damage(r_pos, r_rad, r_dmg, "sig_xing")
			burst(r_pos, r_rad, Color(0.68, 0.94, 1.0, 0.85))
			AudioManager.play_sfx(&"wpn_prism", 0.08, -3.5)


func _grant_radiant_shield(amount: float) -> void:
	if amount <= 0.0 or session == null:
		return
	var cap: float = session.max_health() * 0.85
	if _radiant_shield + amount >= cap:
		_radiant_shield = cap
		_trigger_radiant_counter_nova()
	else:
		_radiant_shield += amount


func _trigger_radiant_counter_nova() -> void:
	if _radiant_nova_cd > 0.0 or session == null:
		return
	_radiant_nova_cd = 0.35
	var area_m: float = session.skill_area_multiplier(_hero_shield > 0.0, _radiant_shield > 0.0)
	var nova_r: float = 165.0 * area_m
	destroy_enemy_bolts_in_radius(hero.position, nova_r + 16.0)
	var dmg: float = (18.0 + 3.5 * session.level) * session.brightness() \
		* session.power_multiplier()
	area_damage(hero.position, nova_r, dmg, "radiant_nova")
	_refund_all_active_cooldowns(0.4)
	burst(hero.position, nova_r, Color(0.72, 0.98, 1.0, 0.8))
	AudioManager.play_sfx(&"wpn_pulse", 0.06, -2.5)


func _refund_all_active_cooldowns(seconds: float) -> void:
	for aid: String in cooldowns:
		cooldowns[aid] = maxf(0.0, cooldowns[aid] - seconds)


func _on_skill_cast() -> void:
	if session == null:
		return
	match str(session.character.id):
		"ah_ying":
			_ah_ying_cast_stacks += 1
			if _ah_ying_cast_stacks >= 4:
				_ah_ying_cast_stacks = 0
				_passive_pulse_left = 0.5
				for glimmer: Glimmer in glimmers:
					if glimmer.position.distance_squared_to(hero.position) <= 102400.0:
						glimmer.magnetized = true
				var excluded: Array[ShadowEnemy] = []
				var spark_dmg: float = session.ah_ying_spark_damage()
				for s_i: int in range(3):
					var tgt: ShadowEnemy = nearest_enemy(hero.position, 380.0, excluded)
					if tgt == null:
						break
					excluded.append(tgt)
					burst(Vector2.ZERO, 0.0, Color(1.0, 0.90, 0.48),
						PackedVector2Array([hero.position, tgt.position]))
					deal_damage(tgt, spark_dmg, "ah_ying_spark", false)
				burst(hero.position, 145.0, Color(1.0, 0.88, 0.45, 0.7))
		"tong_hu":
			if _tong_hu_cd_left <= 0.0:
				var max_sh: float = session.tong_hu_max_shield()
				if _hero_shield + 4.5 >= max_sh:
					var overflow: float = _hero_shield + 4.5 - max_sh
					_hero_shield = max_sh
					_grant_radiant_shield(maxf(4.0, overflow + 4.0))
				else:
					_hero_shield += 4.5


func _on_xing_chuan_crit(impact_pos: Vector2) -> void:
	if session == null or str(session.character.id) != "xing_chuan":
		return
	_xing_chuan_crit_stacks += 1
	if _xing_chuan_crit_stacks >= 6:
		_xing_chuan_crit_stacks = 0
		_passive_pulse_left = 0.55
		var area_m: float = session.skill_area_multiplier(false, _radiant_shield > 0.0)
		var star_r: float = 115.0 * area_m
		var star_dmg: float = (38.0 + 6.0 * session.level) * session.brightness() \
			* session.power_multiplier()
		destroy_enemy_bolts_in_radius(impact_pos, star_r + 8.0)
		area_damage(impact_pos, star_r, star_dmg, "xing_meteor")
		burst(Vector2.ZERO, 0.0, Color(0.68, 0.94, 1.0),
			PackedVector2Array([impact_pos + Vector2(-90.0, -180.0), impact_pos]))
		burst(impact_pos, star_r, Color(0.68, 0.94, 1.0, 0.85))
		AudioManager.play_sfx(&"wpn_prism", 0.06, -2.0)


func _add_hua_ling_charge(amount: float) -> void:
	if session == null or str(session.character.id) != "hua_ling" or amount <= 0.0:
		return
	_hua_ling_steps += amount
	_trigger_hua_ling_wave_if_ready()


func _trigger_hua_ling_wave_if_ready() -> void:
	if _hua_ling_steps < CONTENT.hua_ling_step_distance:
		return
	_hua_ling_steps = 0.0
	_double_cast_ready = true
	_passive_pulse_left = 0.6
	var wave_r: float = 140.0 * session.skill_area_multiplier(false, _radiant_shield > 0.0)
	var dmg: float = session.hua_ling_wave_damage()
	destroy_enemy_bolts_in_radius(hero.position, wave_r)
	for i: int in range(enemies.size() - 1, -1, -1):
		if i >= enemies.size():
			continue
		var enemy: ShadowEnemy = enemies[i]
		if enemy.alive and enemy.position.distance_squared_to(hero.position) <= wave_r * wave_r:
			enemy.slow_factor = minf(enemy.slow_factor, 0.58)
			enemy.knockback += hero.position.direction_to(enemy.position) * 180.0
			deal_damage(enemy, dmg, "passive_wave")
	burst(hero.position, wave_r, Color(0.62, 1.0, 0.88, 0.7))


func _tick_hua_ling_steps() -> void:
	var moved: float = hero.position.distance_to(_last_hero_pos)
	_last_hero_pos = hero.position
	if str(session.character.id) != "hua_ling" or moved <= 0.01:
		return
	_add_hua_ling_charge(moved)


func _tick_lamps() -> void:
	for lamp: StreetLamp in lamps:
		if lamp.tick(0.1, hero.position):
			_gain_energy(24.0, true)
			AudioManager.play_sfx(&"pickup", 0.03)
			burst(lamp.position, 160.0, Color(1, 0.8, 0.4))
			notice_posted.emit("街灯亮起 · 灯火蓄能提升")
		elif lamp.lit and hero.position.distance_squared_to(lamp.position) <= 16900.0:
			_gain_energy(0.45)


func _tick_spawning(delta: float) -> void:
	_spawn_left -= delta
	if _spawn_left <= 0.0:
		var dawn_t: float = clampf(session.dawn / 0.78, 0.0, 1.0)
		_spawn_left = lerpf(CONTENT.wave_interval_start, CONTENT.wave_interval_end, dawn_t)
		var boss_active: bool = boss != null and boss.alive
		if boss_active:
			_spawn_left *= 1.6
		var wave_count: int = clampi(
			roundi(lerpf(float(CONTENT.wave_min_count), float(CONTENT.wave_max_count), dawn_t))
				+ session.rng.randi_range(-1, 2),
			CONTENT.wave_min_count, CONTENT.wave_max_count)
		if boss_active:
			wave_count = clampi(roundi(float(wave_count) * 0.55), 6, 10)
		_spawn_enemy_wave(wave_count)
	if _elite_step < ELITE_DAWN_STEPS.size() and session.dawn >= ELITE_DAWN_STEPS[_elite_step] \
			and session.dawn < 0.79:
		var elite_pool: Array[int] = [5, 8, 9]
		var elite_index: int = elite_pool[_elite_step % 3]
		spawn_enemy(elite_index, true)
		if session.depth >= 6 and _elite_step == ELITE_DAWN_STEPS.size() - 1:
			spawn_enemy(elite_pool[(_elite_step + 1) % 3], true)
		_elite_step += 1
		_next_elite = ELITE_DAWN_STEPS[_elite_step] \
			if _elite_step < ELITE_DAWN_STEPS.size() else 0.85
		notice_posted.emit("暗夜加深 · " + str(CONTENT.enemies[elite_index].name) + "携觉醒契机现身")
	var boss_gate: float = 0.4 if session.long_night and session.bosses_defeated == 0 else 0.8
	if session.dawn >= boss_gate and not session.boss_spawned:
		session.boss_spawned = true
		boss = spawn_enemy(7 if field.cave else 6, true)
		if boss != null:
			boss_max = boss.maximum_hp
			boss_hp = boss.hp
			boss_name = str(boss.data.name)
			notice_posted.emit(boss_name + " · 灯桩结界可造成重创")
			AudioManager.play_bgm(&"boss")
			AudioManager.play_sfx(&"boss_alert", 0.0)


func _spawn_enemy_wave(count: int) -> void:
	var max_type: int = 0
	if session.dawn > 0.1:
		max_type = 1
	if session.dawn > 0.25:
		max_type = 2
	if session.dawn > 0.35:
		max_type = 3
	if session.dawn > 0.5:
		max_type = 4
	var early_worm: bool = session.depth >= CONTENT.early_worm_depth \
		and session.elapsed >= CONTENT.early_worm_seconds
	var choice_limit: int = max_type + 1 if early_worm and max_type < 3 else max_type
	var primary_type: int = session.rng.randi_range(0, choice_limit)
	if early_worm and primary_type > max_type:
		primary_type = 3
	var secondary_type: int = session.rng.randi_range(0, choice_limit)
	if early_worm and secondary_type > max_type:
		secondary_type = 3
	var formation: int = _wave_seq % 3
	_wave_seq += 1
	var base_angle: float = session.rng.randf_range(0.0, TAU)
	for i: int in range(count):
		if enemies.size() >= CONTENT.max_enemies:
			break
		var enemy_type: int = primary_type
		if i % 4 == 3:
			enemy_type = secondary_type
		elif max_type >= 2 and i % 5 == 4:
			var roll: int = session.rng.randi_range(0, choice_limit)
			enemy_type = 3 if (early_worm and roll > max_type) else roll
		if early_worm and not _early_worm_spawned:
			enemy_type = 3
		var frac: float = float(i) / float(maxi(1, count))
		var spawn_angle: float = base_angle
		var spawn_dist: float = 520.0
		match formation:
			0:
				# 扇形集群涌袭
				spawn_angle = base_angle + (frac - 0.5) * 1.15 \
					+ session.rng.randf_range(-0.10, 0.10)
				spawn_dist = 480.0 + float(i % 3) * 42.0 + session.rng.randf_range(-16.0, 16.0)
			1:
				# 双翼钳形包抄
				var wing: float = 0.0 if (i % 2 == 0) else PI
				var wing_frac: float = float(floori(float(i) * 0.5)) \
					/ float(maxi(1, ceili(float(count) * 0.5)))
				spawn_angle = base_angle + wing + (wing_frac - 0.5) * 0.85 \
					+ session.rng.randf_range(-0.08, 0.08)
				spawn_dist = 490.0 + float(floori(float(i) * 0.5) % 2) * 44.0
			_:
				# 360° 环形合围
				spawn_angle = base_angle + TAU * frac + session.rng.randf_range(-0.09, 0.09)
				spawn_dist = 515.0 + float(i % 2) * 46.0 + session.rng.randf_range(-14.0, 14.0)
		var desired: Vector2 = (hero.position + Vector2.from_angle(spawn_angle) * spawn_dist) \
			.clamp(Vector2.ONE * -990.0, Vector2.ONE * 990.0)
		var spawned: ShadowEnemy = _spawn_enemy_at(enemy_type, desired, false)
		if early_worm and spawned != null and enemy_type == 3:
			_early_worm_spawned = true


func spawn_debug_catalyst() -> void:
	if session == null or hero == null:
		return
	var offset_dir: Vector2 = hero.facing.normalized() \
		if hero.facing.length_squared() > 0.01 else Vector2.RIGHT
	var pos: Vector2 = (hero.position + offset_dir * 72.0).clamp(
		Vector2.ONE * -920.0, Vector2.ONE * 920.0)
	_spawn_catalyst(pos)
	burst(pos, 72.0, Color(1.0, 0.88, 0.42, 0.8))


func spawn_debug_enemies(enemy_index: int, count: int) -> int:
	if session == null or enemy_index < 0 or enemy_index >= CONTENT.enemies.size():
		return 0
	var is_boss_kind: bool = bool(CONTENT.enemies[enemy_index].get("is_boss", false))
	var clamped: int = clampi(count, 1, 50)
	var spawned_count: int = 0
	for idx: int in range(clamped):
		var enemy: ShadowEnemy = spawn_enemy(enemy_index, true)
		if enemy == null:
			continue
		var angle: float = TAU * float(idx) / float(maxi(1, clamped))
		var dist: float = 280.0 + float(idx % 3) * 48.0
		var desired: Vector2 = (hero.position + Vector2.from_angle(angle) * dist).clamp(
			Vector2.ONE * -960.0, Vector2.ONE * 960.0)
		_place_enemy(enemy, desired)
		spawned_count += 1
		if is_boss_kind and (boss == null or not boss.alive):
			boss = enemy
			boss_max = boss.maximum_hp
			boss_hp = boss.hp
			boss_name = str(boss.data.name)
			AudioManager.play_bgm(&"boss")
	return spawned_count


func spawn_enemy(index: int, required: bool = false) -> ShadowEnemy:
	var angle: float = session.rng.randf_range(0.0, TAU)
	var pos: Vector2 = (hero.position + Vector2.from_angle(angle) * 560.0).clamp(
		Vector2.ONE * -990.0, Vector2.ONE * 990.0)
	return _spawn_enemy_at(index, pos, required)


func _spawn_enemy_at(index: int, desired: Vector2, required: bool = false) -> ShadowEnemy:
	if enemies.size() >= CONTENT.max_enemies:
		if not required:
			return null
		_remove_enemy(enemies[0])
	var enemy: ShadowEnemy = _enemy_pool.acquire() as ShadowEnemy
	if enemy == null:
		return null
	var is_boss_entry: bool = bool(CONTENT.enemies[index].get("is_boss", false))
	var multiplier: float = _enemy_health_multiplier(is_boss_entry)
	enemy.setup(CONTENT.enemies[index], desired, multiplier)
	if not _place_enemy(enemy, desired):
		_enemy_pool.release(enemy)
		return null
	enemies.append(enemy)
	return enemy


func _enemy_health_multiplier(is_boss: bool = false) -> float:
	return session.enemy_health_multiplier(is_boss) if session != null else 1.0


func _place_enemy(enemy: ShadowEnemy, desired: Vector2) -> bool:
	for attempt: int in range(65):
		var candidate: Vector2 = _enemy_placement_candidate(desired, attempt)
		if enemy.mover.is_clear_at(to_global(candidate)):
			enemy.position = candidate
			enemy.mover.force_update_transform()
			return true
	return false


func _enemy_placement_candidate(desired: Vector2, attempt: int) -> Vector2:
	var candidate: Vector2 = desired
	if attempt > 0:
		var ring: int = floori(float(attempt - 1) / 16.0) + 1
		candidate += Vector2.from_angle(float(attempt - 1) * TAU / 16.0) * ring * 45.0
	return candidate.clamp(Vector2.ONE * -990.0, Vector2.ONE * 990.0)


func _plan_boss_ring(enemy: ShadowEnemy) -> void:
	enemy.boss_ring_positions.clear()
	enemy.boss_ring_kinds.clear()
	if enemy.boss_phase < 2:
		return
	for index: int in range(CONTENT.boss_ring_count):
		var worm_slot: bool = str(enemy.data.id) == "eye" and enemy.boss_phase == 3 \
			and index < CONTENT.boss_third_phase_worms
		var kind: int = 3 if worm_slot else 0
		var radius: float = ShadowEnemy.collision_radius_for(CONTENT.enemies[kind])
		var desired: Vector2 = enemy.boss_target + Vector2.from_angle(
			index * TAU / CONTENT.boss_ring_count) * CONTENT.boss_ring_radius
		for attempt: int in range(65):
			var point: Vector2 = _enemy_placement_candidate(desired, attempt)
			if enemy.mover.is_circle_clear_at(to_global(point), radius):
				enemy.boss_ring_positions.append(point)
				enemy.boss_ring_kinds.append(kind)
				break


func _spawn_boss_ring_slot(kind: int, point: Vector2) -> void:
	if enemies.size() >= CONTENT.max_enemies:
		return
	var summoned: ShadowEnemy = _enemy_pool.acquire() as ShadowEnemy
	if summoned == null:
		return
	session.rng.randf_range(0.0, TAU)
	var multiplier: float = _enemy_health_multiplier()
	summoned.setup(CONTENT.enemies[kind], point, multiplier)
	if not summoned.mover.is_clear_at(to_global(point)):
		_enemy_pool.release(summoned)
		return
	summoned.mover.force_update_transform()
	enemies.append(summoned)


func _tick_hazards(delta: float) -> void:
	for i: int in range(hazards.size() - 1, -1, -1):
		hazards[i]["left"] = float(hazards[i]["left"]) - delta
		hazards[i]["tick"] = float(hazards[i]["tick"]) - delta
		var pos: Vector2 = hazards[i]["position"]
		var rad: float = float(hazards[i]["radius"])
		if float(hazards[i]["tick"]) <= 0.0:
			hazards[i]["tick"] = 0.65
			if hero.position.distance_squared_to(pos) <= rad * rad:
				_apply_hero_damage(8.0)
				if not running:
					return
		if float(hazards[i]["left"]) <= 0.0:
			hazards.remove_at(i)


func _is_in_hazard(pos: Vector2) -> bool:
	for h: Dictionary in hazards:
		var rad: float = float(h["radius"])
		if pos.distance_squared_to(h["position"]) <= rad * rad:
			return true
	return false


func _tick_enemies(delta: float, radius: float) -> void:
	_burn_tick_left -= delta
	var apply_burn_tick: bool = _burn_tick_left <= 0.0
	if apply_burn_tick:
		_burn_tick_left = 0.5
	for i: int in range(enemies.size() - 1, -1, -1):
		if i >= enemies.size():
			continue
		var enemy: ShadowEnemy = enemies[i]
		if not enemy.alive:
			continue
		if apply_burn_tick and enemy.burn_left > 0.0:
			var burn_dmg: float = (6.0 + 2.5 * session.level) * session.brightness() \
				* session.burn_damage_multiplier()
			deal_damage(enemy, burn_dmg, "burn", false)
			if not enemy.alive:
				continue
		var distance: float = enemy.position.distance_to(hero.position)
		var lit: bool = distance <= radius
		var target: Vector2 = hero.position
		var kind: String = str(enemy.data.id)
		enemy.slow_factor = move_toward(enemy.slow_factor, 1.0, delta * 0.45)
		if enemy.is_boss():
			_tick_boss_cast(enemy, delta)
		else:
			target = _tick_enemy_special(enemy, kind, distance, delta)
			if not running:
				return
		var dash_spd: float = CONTENT.shield_charge_speed if kind == "shield" \
			else CONTENT.moth_dash_speed
		enemy.tick(delta, target, lit, false, dash_spd)
		if kind == "witch" and enemy.hp < enemy.maximum_hp * 0.5:
			enemy.sprite.modulate.a = 0.22 if distance > radius * 0.5 else 1.0
		if enemy.is_boss() and field.cave and enemy.root_left <= 0.0:
			for crystal: Node2D in crystals:
				if crystal.position.distance_to(hero.position) < radius \
					and absf(enemy.position.y - crystal.position.y) < 30.0 \
					and enemy.position.x >= crystal.position.x \
					and enemy.position.x < crystal.position.x + 288.0:
					enemy.root_left = 2.0
					break
		if field.cave and enemy.crystal_probe_left <= 0.0 and not enemy.is_boss():
			enemy.crystal_probe_left = 0.6
			for crystal: Node2D in crystals:
				if crystal.position.distance_to(hero.position) < radius \
					and absf(enemy.position.y - crystal.position.y) < 30.0 \
					and enemy.position.x >= crystal.position.x \
					and enemy.position.x < crystal.position.x + 288.0:
					deal_damage(enemy, 20.0 * session.brightness(), "crystal", false)
		if not enemy.alive:
			continue
		var hit_dist: float = 50.0 if enemy.is_boss() else 25.0
		if enemy.position.distance_to(hero.position) < hit_dist and enemy.attack_left <= 0.0:
			enemy.attack_left = 0.8
			if kind == "moth":
				_apply_hero_damage(14.0)
				_kill_enemy(enemy, "moth_impact")
			else:
				_apply_hero_damage(float(enemy.data.damage))
				if not running:
					return
		if enemy == boss:
			boss_hp = enemy.hp
	if delta > 0.0 and enemies.size() >= 2:
		_resolve_enemy_separation(delta)


func _resolve_enemy_separation(delta: float) -> void:
	var count: int = enemies.size()
	var buckets: Dictionary = {}
	var pushes: PackedVector2Array = PackedVector2Array()
	pushes.resize(count)
	var inv_cell: float = 1.0 / SEPARATION_CELL_SIZE
	for i: int in range(count):
		pushes[i] = Vector2.ZERO
		var enemy: ShadowEnemy = enemies[i]
		if not enemy.alive:
			continue
		var cell: Vector2i = Vector2i(
			floori(enemy.position.x * inv_cell),
			floori(enemy.position.y * inv_cell))
		if buckets.has(cell):
			(buckets[cell] as Array).append(i)
		else:
			buckets[cell] = [i]
	var offsets: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)
	]
	for cell_var: Variant in buckets:
		var cell: Vector2i = cell_var as Vector2i
		var list_a: Array = buckets[cell] as Array
		var size_a: int = list_a.size()
		for off: Vector2i in offsets:
			var other_cell: Vector2i = cell + off
			if not buckets.has(other_cell):
				continue
			var list_b: Array = buckets[other_cell] as Array
			var same_cell: bool = off == Vector2i.ZERO
			var size_b: int = list_b.size()
			for idx_a: int in range(size_a):
				var i: int = int(list_a[idx_a])
				var a: ShadowEnemy = enemies[i]
				var rad_a: float = a.separation_radius()
				var inv_m_a: float = 1.0 / a.separation_mass()
				var start_b: int = idx_a + 1 if same_cell else 0
				for idx_b: int in range(start_b, size_b):
					var j: int = int(list_b[idx_b])
					var b: ShadowEnemy = enemies[j]
					var min_dist: float = rad_a + b.separation_radius()
					var diff: Vector2 = a.position - b.position
					var d2: float = diff.length_squared()
					if d2 >= min_dist * min_dist:
						continue
					var dist: float = sqrt(d2)
					var dir: Vector2 = diff / dist if dist > 0.001 \
						else Vector2.from_angle(float(i * 7 + j * 13) * 0.618)
					var overlap: float = (min_dist - dist) * 0.65
					var inv_m_b: float = 1.0 / b.separation_mass()
					var inv_sum: float = inv_m_a + inv_m_b
					var w_a: float = inv_m_a / inv_sum
					var w_b: float = inv_m_b / inv_sum
					pushes[i] += dir * (overlap * w_a)
					pushes[j] -= dir * (overlap * w_b)
	var max_step: float = minf(18.0, 220.0 * delta)
	var limit: float = CONTENT.arena_size * 0.5 - 34.0
	for i: int in range(count):
		var push: Vector2 = pushes[i]
		if push.length_squared() <= 0.0001:
			continue
		var enemy: ShadowEnemy = enemies[i]
		if not enemy.alive:
			continue
		if push.length() > max_step:
			push = push.normalized() * max_step
		var next_pos: Vector2 = enemy.position + enemy.mover.resolve_motion(push)
		enemy.position = next_pos.clamp(Vector2.ONE * -limit, Vector2.ONE * limit)


func _tick_enemy_special(enemy: ShadowEnemy, kind: String, distance: float,
		delta: float) -> Vector2:
	if enemy.cast_windup_left > 0.0:
		enemy.cast_windup_left = maxf(0.0, enemy.cast_windup_left - delta)
		if enemy.cast_windup_left <= 0.0:
			_resolve_enemy_cast(enemy)
		return hero.position
	match kind:
		"moth":
			if distance <= 255.0 and distance >= 55.0 and enemy.behavior_left <= 0.0 \
					and enemy.dash_left <= 0.0:
				enemy.cast_kind = "moth_dash"
				enemy.cast_duration = CONTENT.moth_windup_seconds
				enemy.cast_windup_left = CONTENT.moth_windup_seconds
				enemy.dash_dir = enemy.position.direction_to(hero.position)
				enemy.cast_target = enemy.position + enemy.dash_dir * 195.0
				enemy.behavior_left = 2.4
		"bat":
			if distance <= 520.0 and enemy.behavior_left <= 0.0:
				enemy.behavior_left = CONTENT.bat_shot_interval
				var bat_origin: Vector2 = enemy.position + Vector2(0.0, -24.0)
				_fire_enemy_shot(bat_origin, bat_origin.direction_to(hero.get_hurtbox_center_world()),
					float(enemy.data.damage), CONTENT.bat_shot_speed)
			if distance < 185.0:
				var away: Vector2 = hero.position.direction_to(enemy.position)
				return hero.position + away * 215.0 + away.orthogonal() * 85.0
		"worm":
			if field.flower_count > 0:
				if enemy.behavior_left <= 0.0:
					enemy.destination = field.nearest_flower(enemy.position)
					if field.is_flower(enemy.position):
						field.erode(enemy.position, 28.0)
					enemy.behavior_left = 1.0
				return enemy.destination
			if distance <= 420.0 and enemy.behavior_left <= 0.0 and hazards.size() < 10:
				enemy.cast_kind = "hazard"
				enemy.cast_duration = CONTENT.hazard_windup_seconds
				enemy.cast_windup_left = CONTENT.hazard_windup_seconds
				enemy.cast_target = enemy.position.lerp(hero.position, 0.72)
				enemy.behavior_left = 2.8
		"mist":
			if distance <= 520.0 and enemy.behavior_left <= 0.0 and hazards.size() < 10:
				enemy.cast_kind = "hazard"
				enemy.cast_duration = CONTENT.hazard_windup_seconds
				enemy.cast_windup_left = CONTENT.hazard_windup_seconds
				enemy.cast_target = hero.position
				enemy.behavior_left = 2.8
				enemy.play_cast(enemy.cast_duration)
		"shield":
			if distance <= 165.0 and enemy.behavior_left <= 0.0:
				enemy.cast_kind = "cleave"
				enemy.cast_duration = CONTENT.shield_cleave_windup
				enemy.cast_windup_left = CONTENT.shield_cleave_windup
				enemy.dash_dir = enemy.position.direction_to(hero.position)
				enemy.behavior_left = 3.2
				enemy.play_cast(enemy.cast_duration)
			elif distance <= CONTENT.elite_attack_range and enemy.behavior_left <= 0.0 \
					and enemy.dash_left <= 0.0:
				# 中远程破阵冲锋斩：远距离也能蓄力突进并发射重型盾压冲击波
				enemy.cast_kind = "shield_lance"
				enemy.cast_duration = 0.7
				enemy.cast_windup_left = 0.7
				enemy.dash_dir = enemy.position.direction_to(hero.position)
				enemy.cast_target = enemy.position + enemy.dash_dir * 260.0
				enemy.behavior_left = 3.4
				enemy.play_cast(enemy.cast_duration)
				if distance > effective_radius() * 1.1:
					AudioManager.play_sfx(&"boss_alert", 0.08, -11.0)
		"elite":
			if distance <= CONTENT.elite_attack_range and enemy.behavior_left <= 0.0:
				enemy.cast_kind = "dark_pulse"
				enemy.cast_duration = CONTENT.elite_pulse_windup
				enemy.cast_windup_left = CONTENT.elite_pulse_windup
				enemy.cast_target = hero.position
				enemy.behavior_left = 2.6
				enemy.play_cast(enemy.cast_duration)
				if distance > effective_radius() * 1.1:
					AudioManager.play_sfx(&"boss_alert", 0.08, -11.0)
		"scissors":
			if enemy.behavior_left <= 0.0:
				if trail.cut_near(enemy.position, 36.0):
					enemy.behavior_left = 0.7
					enemy.play_cast(0.55)
					burst(enemy.position, 36.0, Color(0.9, 0.5, 0.7))
				elif distance <= CONTENT.elite_attack_range:
					# 高频低伤：远距三连高速交叉剪影刃持续施压
					enemy.behavior_left = 1.7
					enemy.play_cast(0.5)
					var snip_origin: Vector2 = enemy.get_cast_anchor_world()
					var snip_dir: Vector2 = snip_origin.direction_to(hero.get_hurtbox_center_world())
					for s_ang: float in [-0.20, 0.0, 0.20]:
						_fire_enemy_shot(snip_origin, snip_dir.rotated(s_ang),
							11.0, 325.0, "shadow_bolt")
					burst(snip_origin, 36.0, Color(0.92, 0.16, 0.28, 0.78))
				else:
					enemy.behavior_left = 0.6
			if not beacons.is_empty():
				var best_idx: int = 0
				var best_dist: float = INF
				for b_idx: int in range(beacons.size()):
					var b_pos: Vector2 = beacons[b_idx]["position"]
					var d2: float = enemy.position.distance_squared_to(b_pos)
					if d2 < best_dist:
						best_dist = d2
						best_idx = b_idx
				var stake_pos: Vector2 = beacons[best_idx]["position"]
				if best_dist < 784.0 and enemy.behavior_left <= 0.4:
					beacons.remove_at(best_idx)
					enemy.behavior_left = 1.4
					enemy.play_cast(0.6)
					burst(stake_pos, 42.0, Color(0.92, 0.42, 0.68))
					return hero.position
				return stake_pos
	return hero.position


func _resolve_enemy_cast(enemy: ShadowEnemy) -> void:
	var kind: String = enemy.cast_kind
	enemy.cast_kind = ""
	match kind:
		"moth_dash":
			enemy.dash_left = CONTENT.moth_dash_seconds
			enemy.dash_just_started = true
		"hazard":
			var rad: float = CONTENT.hazard_radius * (1.15 if str(enemy.data.id) == "mist" else 0.92)
			hazards.append({"position": enemy.cast_target, "radius": rad,
				"left": CONTENT.hazard_duration, "tick": 0.15})
			burst(enemy.cast_target, rad * 0.8, Color(0.88, 0.12, 0.20, 0.72))
		"cleave":
			# 低频高伤重劈：蓄力结束前踏重斩，命中造成约 1/3 血重创
			enemy.position += enemy.mover.resolve_motion(enemy.dash_dir * 38.0)
			var to_hero: Vector2 = hero.position - enemy.position
			if to_hero.length() <= 145.0 and (to_hero.length_squared() < 1.0 \
					or to_hero.normalized().dot(enemy.dash_dir) >= 0.25):
				_apply_hero_damage(34.0)
			burst(enemy.position + enemy.dash_dir * 54.0, 74.0, Color(0.92, 0.14, 0.20, 0.88))
		"shield_lance":
			# 中远程破阵冲锋斩：高速突进拉近距离并甩出 3 道重型盾压冲击波
			enemy.dash_left = 0.42
			enemy.dash_just_started = true
			var lance_origin: Vector2 = enemy.get_cast_anchor_world()
			var lance_dir: Vector2 = lance_origin.direction_to(hero.get_hurtbox_center_world())
			for s_i: int in range(-1, 2):
				_fire_enemy_shot(lance_origin, lance_dir.rotated(s_i * 0.16),
					24.0, 275.0, "abyss_orb")
			burst(lance_origin, 68.0, Color(0.94, 0.14, 0.22, 0.88))
		"dark_pulse":
			var pulse_r: float = CONTENT.elite_pulse_radius
			burst(enemy.position, pulse_r, Color(0.86, 0.12, 0.22, 0.85))
			var elite_origin: Vector2 = enemy.get_cast_anchor_world()
			var aim_dir: Vector2 = elite_origin.direction_to(hero.get_hurtbox_center_world())
			for fan_idx: int in range(-2, 3):
				_fire_enemy_shot(elite_origin, aim_dir.rotated(fan_idx * 0.22),
					18.0, CONTENT.abyss_orb_speed * 1.05, "abyss_orb")
			if hero.position.distance_squared_to(enemy.position) <= pulse_r * pulse_r:
				_apply_hero_damage(28.0)
			elif hazards.size() < 10:
				# 远距离惩罚：在玩家当前落脚处凝结暗影熄灯池，逼迫走位迎战
				var ext_pos: Vector2 = enemy.cast_target.clamp(
					Vector2.ONE * -920.0, Vector2.ONE * 920.0)
				hazards.append({"position": ext_pos, "radius": CONTENT.hazard_radius * 1.08,
					"left": CONTENT.hazard_duration, "tick": 0.18})
				burst(ext_pos, CONTENT.hazard_radius, Color(0.88, 0.12, 0.22, 0.82))


func _apply_hero_damage(amount: float) -> void:
	if _invulnerable_left > 0.0 or amount <= 0.0 or _boss_death_left > 0.0:
		return
	if session.dodge_chance() > 0.0 and session.rng.randf() < session.dodge_chance():
		session.dodge_count += 1
		_invulnerable_left = 0.45
		hero.dodge_feedback()
		burst(hero.position, 44.0, Color(0.62, 0.96, 1.0, 0.72), PackedVector2Array(), "wave")
		AudioManager.play_sfx(&"wpn_star", 0.06, -4.5)
		return
	var remaining: float = amount * (1.0 - session.armor_reduction())
	if session.thorns_damage() > 0.0:
		var thorns_dmg: float = session.thorns_damage()
		for t_i: int in range(enemies.size() - 1, -1, -1):
			if t_i >= enemies.size():
				continue
			var t_enemy: ShadowEnemy = enemies[t_i]
			if t_enemy.alive and t_enemy.position.distance_squared_to(hero.position) <= 13225.0:
				deal_damage(t_enemy, thorns_dmg, "thorns", false)
		burst(hero.position, 105.0, Color(0.68, 0.9, 1.0, 0.65))
	if remaining > 0.0 and _radiant_shield > 0.0:
		var absorbed_rad: float = minf(_radiant_shield, remaining)
		_radiant_shield -= absorbed_rad
		remaining -= absorbed_rad
		session.record_shield_absorbed(absorbed_rad)
		_trigger_radiant_counter_nova()
	if remaining > 0.0 and _guard_shield > 0.0:
		var absorbed_guard: float = minf(_guard_shield, remaining)
		_guard_shield -= absorbed_guard
		remaining -= absorbed_guard
		session.record_shield_absorbed(absorbed_guard)
	if remaining > 0.0 and _barrier_shield > 0.0:
		var absorbed_bar: float = minf(_barrier_shield, remaining)
		_barrier_shield -= absorbed_bar
		remaining -= absorbed_bar
		session.record_shield_absorbed(absorbed_bar)
		_barrier_cd_left = session.barrier_recharge_delay()
	if remaining > 0.0 and _hero_shield > 0.0:
		var absorbed_steam: float = minf(_hero_shield, remaining)
		_hero_shield -= absorbed_steam
		remaining -= absorbed_steam
		session.record_shield_absorbed(absorbed_steam)
		if _hero_shield <= 0.0 and str(session.character.id) == "tong_hu":
			_tong_hu_cd_left = CONTENT.tong_hu_shield_cooldown
			AudioManager.play_sfx(&"shield_break", 0.04)
			burst(hero.position, 135.0, Color(1.0, 0.82, 0.42, 0.8))
			for enemy: ShadowEnemy in enemies:
				if enemy.alive and enemy.position.distance_squared_to(hero.position) <= 18225.0:
					enemy.root_left = maxf(enemy.root_left, 1.2)
					enemy.interrupt_cast()
	_invulnerable_left = 0.7
	if remaining <= 0.0:
		hero.hurt_feedback(true)
		shield_vignette = 0.85
		_shake = maxf(_shake, 0.22)
		AudioManager.play_sfx(&"wpn_pulse", 0.06, -3.5)
		return
	if session.barrier_max_shield() > 0.0:
		_barrier_cd_left = session.barrier_recharge_delay()
	session.health = maxf(0.0, session.health - remaining)
	session.record_damage_taken(remaining)
	hero.hurt_feedback(false)
	hurt_vignette = 1.0
	_shake = maxf(_shake, 0.58)
	AudioManager.play_sfx(&"player_hurt", 0.04)
	if session.health <= 0.0:
		running = false
		player_fell.emit()


func _tick_boss_cast(enemy: ShadowEnemy, delta: float) -> void:
	if not running or get_tree().paused or not enemy.alive:
		return
	if _boss_followup_waves > 0:
		_boss_followup_left -= delta
		if _boss_followup_left <= 0.0:
			_boss_followup_waves -= 1
			_boss_followup_left = 0.48
			var boss_origin: Vector2 = enemy.get_cast_anchor_world()
			var base_a: float = boss_origin.direction_to(hero.get_hurtbox_center_world()).angle() \
				+ float(_boss_followup_waves) * 0.24
			var ring_n: int = 8 if enemy.boss_phase >= 2 else 6
			for k: int in range(ring_n):
				var kind_shot: String = "abyss_orb" if (k % 2 == 0) else "shadow_bolt"
				var dmg_v: float = 26.0 if kind_shot == "abyss_orb" else 12.0
				_fire_enemy_shot(boss_origin, Vector2.from_angle(base_a + TAU * k / float(ring_n)),
					dmg_v, CONTENT.abyss_orb_speed * 0.98, kind_shot)
			burst(boss_origin, 90.0, Color(0.92, 0.12, 0.20, 0.82))
	if enemy.boss_windup_left > 0.0:
		enemy.boss_windup_left = maxf(0.0, enemy.boss_windup_left - delta)
		var c_prog: float = clampf(1.0 - enemy.boss_windup_left / maxf(0.05, CONTENT.boss_windup_seconds), 0.0, 1.0)
		var is_witch: bool = str(enemy.data.id) == "witch"
		enemy.set_charge_halo(true, c_prog, 145.0 if is_witch else 205.0,
			Color(0.86, 0.18, 0.42, 1.0) if is_witch else Color(0.96, 0.14, 0.22, 1.0),
			Color(1.0, 0.72, 0.48, 1.0), 1 if is_witch else 0)
		if enemy.boss_windup_left <= 0.0:
			enemy.set_charge_halo(false)
			_resolve_boss_cast(enemy)
	elif enemy.behavior_left <= 0.0:
		_begin_boss_cast(enemy)
	else:
		# 高频低伤：主招空窗期穿插快速轻弹骚扰，保持首领压迫感
		enemy.boss_harass_left -= delta
		if enemy.boss_harass_left <= 0.0:
			enemy.boss_harass_left = CONTENT.boss_harass_interval
			var h_origin: Vector2 = enemy.get_cast_anchor_world()
			var h_aim: Vector2 = h_origin.direction_to(hero.get_hurtbox_center_world())
			var h_half: int = 2 if enemy.boss_phase >= 2 else 1
			for h_i: int in range(-h_half, h_half + 1):
				_fire_enemy_shot(h_origin, h_aim.rotated(h_i * 0.20),
					12.0, 285.0, "shadow_bolt")
			burst(h_origin, 54.0, Color(0.90, 0.14, 0.24, 0.72))


func _begin_boss_cast(enemy: ShadowEnemy) -> void:
	enemy.behavior_left = CONTENT.boss_cycle_seconds
	enemy.boss_windup_left = CONTENT.boss_windup_seconds
	enemy.play_cast(CONTENT.boss_windup_seconds)
	if enemy.position.distance_to(hero.position) > effective_radius() * 1.1:
		AudioManager.play_sfx(&"boss_alert", 0.06, -9.0)
	var is_witch_boss: bool = str(enemy.data.id) == "witch"
	enemy.set_charge_halo(true, 0.0, 145.0 if is_witch_boss else 205.0,
		Color(0.86, 0.18, 0.42, 1.0) if is_witch_boss else Color(0.96, 0.14, 0.22, 1.0),
		Color(1.0, 0.72, 0.48, 1.0), 1 if is_witch_boss else 0)
	enemy.boss_target = hero.position
	enemy.boss_has_secondary = false
	enemy.boss_phase = 1
	if enemy.hp < enemy.maximum_hp * CONTENT.boss_second_phase_ratio:
		enemy.boss_phase = 2
	if session.depth >= CONTENT.boss_third_phase_depth \
			and enemy.hp < enemy.maximum_hp * CONTENT.boss_third_phase_ratio:
		enemy.boss_phase = 3
	if enemy.boss_phase > _boss_last_phase:
		_boss_last_phase = enemy.boss_phase
		_shake = maxf(_shake, 0.65)
		burst(enemy.position, 220.0, Color(0.94, 0.12, 0.20, 0.92), PackedVector2Array(), "nova")
		AudioManager.play_sfx(&"boss_alert", 0.0, -2.5)
	_plan_boss_ring(enemy)
	var phase_label: String = "三阶段 · " if enemy.boss_phase == 3 else (
		"二阶段 · " if enemy.boss_phase == 2 else "")
	if str(enemy.data.id) == "witch":
		if enemy.boss_phase == 3:
			var closest: float = INF
			for lamp: StreetLamp in lamps:
				var distance: float = lamp.position.distance_squared_to(enemy.boss_target)
				if lamp.lit and distance < closest:
					closest = distance
					enemy.boss_secondary_target = lamp.position
					enemy.boss_has_secondary = true
		notice_posted.emit(phase_label + "迷雾将至 · 离开紫色标记，守住街灯")
	else:
		var pat: int = _boss_pattern_idx % 3
		var warn_text: String = "夜魇凝视 · 避开暗影弹幕与包围标记"
		if pat == 1:
			warn_text = "夜魇星环 · 躲避暗雾与螺旋弹潮"
		elif pat == 2:
			warn_text = "夜魇即将闭眼 · 提防裂隙爆破"
		notice_posted.emit(phase_label + warn_text)
	queue_redraw()


func _resolve_boss_cast(enemy: ShadowEnemy) -> void:
	var pat: int = _boss_pattern_idx % 3
	_boss_pattern_idx += 1
	if str(enemy.data.id) == "eye":
		eclipse_left = CONTENT.boss_eclipse_seconds
	else:
		_fog_left = CONTENT.boss_fog_seconds
		_fog_tick = 0.0
		_fog_center = enemy.boss_target
		_fog_has_lamp = enemy.boss_has_secondary
		_fog_lamp_center = enemy.boss_secondary_target
	var boss_cast_origin: Vector2 = enemy.get_cast_anchor_world()
	var boss_aim: Vector2 = boss_cast_origin.direction_to(hero.get_hurtbox_center_world())
	match pat:
		0:
			# Pattern 0: 低频高伤重弹扇阵（约 1/3 血威胁）+ 侧翼可切碎虚影弹
			var half_n: int = 3 if enemy.boss_phase >= 2 else 2
			for orb_idx: int in range(-half_n, half_n + 1):
				_fire_enemy_shot(boss_cast_origin, boss_aim.rotated(orb_idx * 0.24),
					32.0, CONTENT.abyss_orb_speed, "abyss_orb")
			for s_idx: int in range(-2, 3):
				_fire_enemy_shot(boss_cast_origin, boss_aim.rotated(s_idx * 0.36 + 0.14),
					14.0, CONTENT.bat_shot_speed * 1.05, "shadow_bolt")
		1:
			# Pattern 1: 螺旋弹潮 + 双侧暗影瘴气池
			_boss_followup_waves = 3 if enemy.boss_phase >= 2 else 2
			_boss_followup_left = 0.45
			var base_a: float = boss_aim.angle()
			for k: int in range(8):
				_fire_enemy_shot(boss_cast_origin, Vector2.from_angle(base_a + TAU * k / 8.0),
					30.0, CONTENT.abyss_orb_speed * 0.94, "abyss_orb")
			for side_s: float in [-1.0, 1.0]:
				if hazards.size() < 10:
					var h_pos: Vector2 = (hero.position + boss_aim.orthogonal() * side_s * 125.0).clamp(
						Vector2.ONE * -920.0, Vector2.ONE * 920.0)
					hazards.append({"position": h_pos, "radius": CONTENT.hazard_radius * 1.25,
						"left": CONTENT.hazard_duration, "tick": 0.15})
					burst(h_pos, CONTENT.hazard_radius * 1.1, Color(0.88, 0.12, 0.20, 0.85))
		_:
			# Pattern 2: 四向裂隙爆破（高伤威胁）+ 5 连深渊重弹
			for orb_idx: int in range(-2, 3):
				_fire_enemy_shot(boss_cast_origin, boss_aim.rotated(orb_idx * 0.22),
					34.0, CONTENT.abyss_orb_speed * 1.08, "abyss_orb")
			for c_i: int in range(4):
				var rift_pos: Vector2 = (hero.position + Vector2.from_angle(c_i * PI * 0.5 + 0.4) * 140.0).clamp(
					Vector2.ONE * -920.0, Vector2.ONE * 920.0)
				if hero.position.distance_squared_to(rift_pos) <= CONTENT.hazard_radius * CONTENT.hazard_radius:
					_apply_hero_damage(34.0)
				if hazards.size() < 10:
					hazards.append({"position": rift_pos, "radius": CONTENT.hazard_radius,
						"left": CONTENT.hazard_duration * 0.9, "tick": 0.15})
					burst(rift_pos, CONTENT.hazard_radius, Color(0.90, 0.12, 0.22, 0.88))
	for index: int in range(enemy.boss_ring_positions.size()):
		_spawn_boss_ring_slot(enemy.boss_ring_kinds[index], enemy.boss_ring_positions[index])
	enemy.boss_ring_positions.clear()
	enemy.boss_ring_kinds.clear()
	burst(enemy.position, 170.0, Color(0.92, 0.12, 0.20, 0.92), PackedVector2Array(), "nova")
	queue_redraw()


func _tick_beacons_and_leylines(delta: float) -> void:
	if is_debug_art_disabled("beacon"):
		return
	for i: int in range(beacons.size() - 1, -1, -1):
		beacons[i]["left"] = float(beacons[i]["left"]) - delta
		if float(beacons[i]["left"]) <= 0.0:
			beacons.remove_at(i)
	for i: int in range(leylines.size() - 1, -1, -1):
		leylines[i]["left"] = float(leylines[i]["left"]) - delta
		leylines[i]["tick"] = float(leylines[i]["tick"]) - delta
		if float(leylines[i]["tick"]) <= 0.0:
			leylines[i]["tick"] = 0.45
			var poly: PackedVector2Array = leylines[i]["polygon"]
			var dmg: float = float(leylines[i]["damage"])
			for e_idx: int in range(poly.size()):
				var p_a: Vector2 = poly[e_idx]
				var p_b: Vector2 = poly[(e_idx + 1) % poly.size()]
				destroy_enemy_bolts_on_segment(p_a, p_b, 26.0)
				_damage_segment(p_a, p_b, 22.0, dmg)
		if float(leylines[i]["left"]) <= 0.0:
			leylines.remove_at(i)


func _tick_weapons(delta: float, radius: float) -> void:
	var area_mult: float = session.skill_area_multiplier(_hero_shield > 0.0,
		_radiant_shield > 0.0)
	if not is_debug_signature_disabled():
		_tick_signature_weapon(delta, radius, area_mult)
	for id: String in session.arts:
		if is_debug_art_disabled(id):
			continue
		cooldowns[id] = cooldowns.get(id, 0.0) - delta
		if cooldowns[id] > 0.0:
			continue
		var art: Dictionary = CONTENT.find_entry(CONTENT.arts, id)
		if art.is_empty():
			continue
		var rank: int = session.arts[id]
		var evolved: bool = session.awakened.has(id)
		var damage: float = session.weapon_power(art, rank, evolved)
		if ultimate_left > 0.0 and str(session.character.id) == "ah_ying":
			damage *= CONTENT.sun_brightness_multiplier
		var cd_full: float = session.weapon_cooldown(art, evolved)
		cooldown_durations[id] = cd_full
		cooldowns[id] = cd_full
		if session.haste_refund_chance() > 0.0 \
				and session.rng.randf() < session.haste_refund_chance():
			cooldowns[id] = cd_full * 0.5
		var casts: int = 2 if _double_cast_ready else 1
		_double_cast_ready = false
		for cast_idx: int in range(casts):
			_cast_weapon(id, art, rank, evolved, damage, radius, area_mult, cast_idx)
			_on_skill_cast()
	for index: int in range(summons.size() - 1, -1, -1):
		summons[index].left -= delta
		summons[index].pulse -= delta
		if float(summons[index].pulse) <= 0.0:
			summons[index].pulse = 1.0
			var sum_pos: Vector2 = summons[index].position
			var sum_rad: float = float(summons[index].get("radius", 120.0)) * area_mult
			destroy_enemy_bolts_in_radius(sum_pos, sum_rad)
			area_damage(sum_pos, sum_rad, float(summons[index].damage))
			burst(sum_pos, sum_rad * 0.65, Color(1.0, 0.79, 0.38, 0.6))
			if bool(summons[index].get("linked", false)) and index > 0:
				var prev_pos: Vector2 = summons[index - 1].position
				destroy_enemy_bolts_on_segment(prev_pos, sum_pos, 22.0)
				_damage_segment(prev_pos, sum_pos, 18.0, float(summons[index].damage))
			if bool(summons[index].get("tower", false)):
				var target: ShadowEnemy = nearest_enemy(sum_pos, 420.0)
				if target != null:
					fire(sum_pos, sum_pos.direction_to(target.position),
						float(summons[index].damage), 470.0, "firefly")
		if float(summons[index].left) <= 0.0:
			summons.remove_at(index)


func _tick_signature_weapon(delta: float, radius: float, area_mult: float) -> void:
	if session.signature_id == "":
		return
	_sig_cd_left -= delta
	if _sig_cd_left > 0.0:
		return
	var sig: Dictionary = session.signature_entry()
	if sig.is_empty():
		return
	var rank: int = session.signature_rank
	var evolved: bool = session.signature_awakened
	var dmg: float = session.signature_power(rank, evolved)
	if ultimate_left > 0.0 and str(session.character.id) == "ah_ying":
		dmg *= CONTENT.sun_brightness_multiplier
	var extra: int = session.extra_projectiles()
	match session.signature_id:
		"sig_ying":
			var y_target: ShadowEnemy = nearest_enemy(hero.position, radius * 1.35)
			if y_target == null:
				_sig_cd_left = 0.08
				return
			_sig_cd_left = session.signature_cooldown(rank, evolved)
			AudioManager.play_sfx(&"wpn_firefly", 0.08, -2.0)
			var y_count: int = (3 + extra) if evolved else ((2 + extra) if rank >= 4 else (1 + extra))
			var y_spd: float = 660.0 if evolved else float(sig.get("speed", 460.0))
			var y_origin: Vector2 = hero.get_weapon_anchor_world()
			var y_dir: Vector2 = y_origin.direction_to(y_target.position)
			for idx: int in range(y_count):
				var y_shot: GlimmerShot = fire(y_origin,
					y_dir.rotated((idx - (y_count - 1) * 0.5) * 0.14), dmg, y_spd, "firefly")
				if y_shot != null and evolved:
					y_shot.evolved = true
					y_shot.apply_evolved_visual()
			_on_skill_cast()
		"sig_hua":
			var fan_r: float = (185.0 if evolved else (128.0 + 8.0 * rank)) * area_mult
			var h_target: ShadowEnemy = nearest_enemy(hero.position, fan_r * 1.15)
			if h_target == null and not _has_destructible_bolt_near(hero.position, fan_r):
				_sig_cd_left = 0.08
				return
			_sig_cd_left = session.signature_cooldown(rank, evolved)
			var h_dir: Vector2 = hero.position.direction_to(h_target.position) \
				if h_target != null else hero.facing
			AudioManager.play_sfx(&"wpn_star", 0.07, -2.0)
			if evolved:
				destroy_enemy_bolts_in_radius(hero.position, fan_r)
				var h_hits: int = area_damage(hero.position, fan_r, dmg, "sig_hua")
				_grant_radiant_shield(maxf(4.0, float(h_hits) * 3.2))
				_slash_arcs.append({"position": hero.position, "angle": 0.0, "span": TAU,
					"radius": fan_r, "left": 0.18, "max_left": 0.18,
					"color": Color(0.68, 1.0, 0.90, 0.85)})
				for p_idx: int in range(6 + extra):
					var p_shot: GlimmerShot = fire(hero.position,
						Vector2.from_angle(p_idx * TAU / float(6 + extra) + session.elapsed),
						dmg * 0.65, 520.0, "star")
					if p_shot != null:
						p_shot.life = 0.34
						p_shot.evolved = true
						p_shot.apply_evolved_visual()
			else:
				var min_dot: float = 0.24 - 0.03 * float(rank)
				destroy_enemy_bolts_in_cone(hero.position, h_dir, fan_r, min_dot)
				_cone_damage(hero.position, h_dir, fan_r, min_dot, dmg, "sig_hua", 95.0)
				_slash_arcs.append({"position": hero.position, "angle": h_dir.angle(),
					"span": acos(clampf(min_dot, -1.0, 1.0)) * 2.0, "radius": fan_r,
					"left": 0.18, "max_left": 0.18, "color": Color(0.68, 1.0, 0.90, 0.85)})
			_on_skill_cast()
		"sig_xing":
			var x_target: ShadowEnemy = nearest_enemy(hero.position, radius * 1.65)
			if x_target == null:
				_sig_cd_left = 0.08
				return
			_sig_cd_left = session.signature_cooldown(rank, evolved)
			AudioManager.play_sfx(&"wpn_prism", 0.07, -1.5)
			var x_origin: Vector2 = hero.get_weapon_anchor_world()
			var x_dir: Vector2 = x_origin.direction_to(x_target.position)
			var x_count: int = (3 + extra) if evolved else ((2 + extra) if rank >= 5 else (1 + extra))
			var x_spd: float = 820.0 if evolved else float(sig.get("speed", 640.0))
			for idx: int in range(x_count):
				var x_shot: GlimmerShot = fire(x_origin,
					x_dir.rotated((idx - (x_count - 1) * 0.5) * 0.10), dmg, x_spd, "sig_xing")
				if x_shot != null:
					x_shot.pierce_left = 99 if evolved else (2 + floori(rank / 2.0) + session.pierce_bonus())
					if evolved:
						x_shot.evolved = true
						x_shot.apply_evolved_visual()
			if evolved:
				_star_rifts.append({"position": x_target.position, "left": 0.42,
					"radius": 105.0 * area_mult, "damage": dmg * 0.85})
			_on_skill_cast()
		"sig_tong":
			var slam_r: float = (195.0 if evolved else (132.0 + 9.0 * rank)) * area_mult
			var t_target: ShadowEnemy = nearest_enemy(hero.position, slam_r * 1.15)
			if t_target == null and not _has_destructible_bolt_near(hero.position, slam_r):
				_sig_cd_left = 0.08
				return
			_sig_cd_left = session.signature_cooldown(rank, evolved)
			var t_dir: Vector2 = hero.position.direction_to(t_target.position) \
				if t_target != null else hero.facing
			AudioManager.play_sfx(&"wpn_pulse", 0.06, -1.0)
			if evolved:
				destroy_enemy_bolts_in_radius(hero.position, slam_r)
				var t_hits: int = area_damage(hero.position, slam_r, dmg, "sig_tong")
				for enemy: ShadowEnemy in enemies:
					if enemy.alive and enemy.position.distance_squared_to(hero.position) <= slam_r * slam_r:
						enemy.burn_left = maxf(enemy.burn_left, 2.0)
						if not enemy.is_boss():
							enemy.knockback += hero.position.direction_to(enemy.position) * 155.0
				_grant_radiant_shield(maxf(6.0, float(t_hits) * 4.2))
				_slash_arcs.append({"position": hero.position, "angle": 0.0, "span": TAU,
					"radius": slam_r, "left": 0.20, "max_left": 0.20,
					"color": Color(1.0, 0.72, 0.32, 0.85)})
				burst(hero.position, slam_r * 0.85, Color(1.0, 0.74, 0.34, 0.75))
			else:
				destroy_enemy_bolts_in_cone(hero.position, t_dir, slam_r, 0.28)
				_cone_damage(hero.position, t_dir, slam_r, 0.28, dmg, "sig_tong", 145.0)
				_slash_arcs.append({"position": hero.position, "angle": t_dir.angle(),
					"span": acos(0.28) * 2.0, "radius": slam_r,
					"left": 0.20, "max_left": 0.20, "color": Color(1.0, 0.76, 0.35, 0.88)})
			_on_skill_cast()


func _cast_weapon(id: String, art: Dictionary, rank: int, evolved: bool, damage: float,
		radius: float, area_mult: float, cast_idx: int) -> void:
	var target: ShadowEnemy = nearest_enemy(hero.position, radius * 1.25)
	var extra: int = session.extra_projectiles()
	match id:
		"beacon":
			var anchor: Vector2 = target.position if target != null else hero.position
			AudioManager.play_sfx(&"shoot", 0.06)
			if evolved:
				var star_spread: float = 162.0 * area_mult
				var base_ang: float = float(_beacon_seq) * 0.62 + cast_idx * 0.5
				_beacon_seq += 1
				for s_i: int in range(5):
					var p_ang: float = base_ang + s_i * TAU / 5.0
					var p_dest: Vector2 = (anchor + Vector2.from_angle(p_ang) * star_spread).clamp(
						Vector2.ONE * -960.0, Vector2.ONE * 960.0)
					_launch_beacon_shot(p_dest, damage, 840.0, true)
			else:
				var spread: float = 128.0 * area_mult
				var angle: float = float(_beacon_seq) * 2.39996 + cast_idx * 1.1
				_beacon_seq += 1
				var stake_pos: Vector2 = (anchor + Vector2.from_angle(angle) * spread).clamp(
					Vector2.ONE * -960.0, Vector2.ONE * 960.0)
				_launch_beacon_shot(stake_pos, damage, float(art.speed), false)
		"pulse":
			var pulse_r: float = radius * (1.45 if evolved else 0.95) * area_mult
			destroy_enemy_bolts_in_radius(hero.position, pulse_r)
			var hit_count: int = area_damage(hero.position, pulse_r, damage, "pulse")
			for enemy: ShadowEnemy in enemies:
				if enemy.alive and enemy.position.distance_squared_to(hero.position) <= pulse_r * pulse_r:
					enemy.interrupt_cast()
			AudioManager.play_sfx(&"wpn_pulse", 0.05)
			burst(hero.position, pulse_r, Color(1, 0.83, 0.5, 0.7))
			if evolved:
				_detonate_cores_in_radius(hero.position, pulse_r, damage * 0.65)
				_grant_radiant_shield(maxf(5.0, float(hit_count) * 3.6))
				burst(hero.position, pulse_r * 0.75, Color(1, 0.94, 0.72))
				if hit_count >= CONTENT.bell_refill_hits:
					session.fuel = minf(session.max_fuel(), session.fuel + CONTENT.bell_refill_fuel)
		"orbit":
			# 环火 / 觉醒【日轮】已升级为每帧连续永久穿透碰撞检测（见 _tick_orbit_blades），冷却脉冲仅刷新微弱护身共鸣。
			pass
		"thorn":
			area_damage(hero.position, radius * 0.85 * area_mult, damage, "thorn")
		"prism":
			var chains: int = 3 if evolved else 1
			var bounces: int = (8 + extra) if evolved else (2 + rank + extra)
			var search_r: float = radius * (1.38 if evolved else 1.0) * area_mult
			var any_struck: bool = false
			var global_seed_struck: Array[ShadowEnemy] = []
			for c_idx: int in range(chains):
				var origin: Vector2 = hero.get_weapon_anchor_world()
				var struck: Array[ShadowEnemy] = []
				var first: ShadowEnemy = nearest_enemy(origin, search_r, global_seed_struck)
				if first == null:
					first = nearest_enemy(origin, search_r, struck)
				if first == null:
					continue
				global_seed_struck.append(first)
				var next: ShadowEnemy = first
				for index: int in range(bounces):
					if next == null:
						break
					struck.append(next)
					any_struck = true
					var end: Vector2 = next.position
					# 友方光棱收拢在澄澈月白与香槟暖金区间，禁用廉价彩虹霓虹
					var tint: Color = (Color(1.0, 0.94, 0.68, 1.0) if ((index + c_idx) % 2 == 0)
						else Color(1.0, 0.99, 0.90, 1.0)) if evolved else Color(1.0, 0.97, 0.84, 1.0)
					destroy_enemy_bolts_on_segment(origin, end, 20.0)
					burst(Vector2.ZERO, 0.0, tint, PackedVector2Array([origin, end]))
					deal_damage(next, damage * 1.5, "prism")
					origin = end + Vector2(16, 0)
					next = nearest_enemy(origin, search_r, struck)
			if any_struck:
				AudioManager.play_sfx(&"wpn_prism", 0.07)
		"lantern":
			var max_sum: int = 10 if evolved else 8
			if summons.size() < max_sum:
				AudioManager.play_sfx(&"wpn_beacon_stake", 0.07, -2.5)
				if evolved:
					for side: float in [-46.0, 46.0]:
						if summons.size() < max_sum:
							var offset: Vector2 = hero.facing.orthogonal() * side
							summons.append({"position": hero.position + offset, "left": 10.0 + rank,
								"damage": damage, "pulse": 0.0, "linked": true, "radius": 155.0})
				else:
					summons.append({"position": hero.position, "left": 8.0 + rank,
						"damage": damage, "pulse": 0.0, "linked": false, "radius": 115.0})
		"dandelion":
			AudioManager.play_sfx(&"shoot", 0.08, -2.5)
			var d_origin: Vector2 = hero.get_weapon_anchor_world()
			var seed_count: int = (2 if evolved else 1) + floori(rank / 2.0) + extra
			for index: int in range(seed_count):
				var angle: float = session.rng.randf_range(0.0, TAU)
				var dir: Vector2 = Vector2.from_angle(angle)
				if evolved:
					var outside: ShadowEnemy = _outside_enemy(radius * 0.85)
					if outside != null:
						dir = d_origin.direction_to(outside.position).rotated(
							(index - (seed_count - 1) * 0.5) * 0.22)
				fire(d_origin, dir, damage, float(art.speed), id)
		"star":
			var s_origin: Vector2 = hero.get_weapon_anchor_world()
			if evolved:
				AudioManager.play_sfx(&"wpn_star", 0.06)
				var wheel_n: int = 8 + extra
				for index: int in range(wheel_n):
					var s_shot: GlimmerShot = fire(s_origin,
						Vector2.from_angle(index * TAU / float(wheel_n)), damage, 540.0, id)
					if s_shot != null:
						s_shot.life = 2.6
			elif target != null:
				AudioManager.play_sfx(&"wpn_star", 0.06)
				var star_count: int = 1 + extra
				var base_dir: Vector2 = s_origin.direction_to(target.position)
				for index: int in range(star_count):
					fire(s_origin, base_dir.rotated((index - (star_count - 1) * 0.5) * 0.22),
						damage, float(art.speed), id)
		_:
			if target != null:
				AudioManager.play_sfx(&"wpn_firefly", 0.08)
				var f_origin: Vector2 = hero.get_weapon_anchor_world()
				var total: int = (6 + extra) if evolved else (1 + floori(rank / 2.0) + extra)
				var f_spd: float = 680.0 if evolved else float(art.speed)
				var base_dir: Vector2 = f_origin.direction_to(target.position)
				for index: int in range(total):
					fire(f_origin, base_dir.rotated((index - (total - 1) * 0.5) * 0.14),
						damage, f_spd, id)


func _tick_orbit_blades(delta: float, radius: float) -> void:
	if is_debug_art_disabled("orbit"):
		return
	var expired_keys: Array[int] = []
	for eid: int in _orbit_hit_icd:
		var left_v: float = float(_orbit_hit_icd[eid]) - delta
		if left_v <= 0.0:
			expired_keys.append(eid)
		else:
			_orbit_hit_icd[eid] = left_v
	for eid: int in expired_keys:
		_orbit_hit_icd.erase(eid)
	if not session.arts.has("orbit"):
		return
	var rank: int = int(session.arts["orbit"])
	var evolved: bool = session.awakened.has("orbit")
	var art: Dictionary = CONTENT.find_entry(CONTENT.arts, "orbit")
	if art.is_empty():
		return
	var damage: float = session.weapon_power(art, rank, evolved)
	if ultimate_left > 0.0 and str(session.character.id) == "ah_ying":
		damage *= CONTENT.sun_brightness_multiplier
	var area_mult: float = session.skill_area_multiplier(_hero_shield > 0.0, _radiant_shield > 0.0)
	var orbit_r: float = _orbit_radius(radius) * area_mult
	var center: Vector2 = hero.get_body_center_world()
	var extra: int = session.extra_projectiles()
	var orb_positions: PackedVector2Array = PackedVector2Array()
	var orb_radii: PackedFloat32Array = PackedFloat32Array()
	if evolved:
		var inner_n: int = 4
		var outer_n: int = 6 + extra
		for idx_in: int in range(inner_n):
			var ang_in: float = -session.elapsed * 3.4 + TAU * idx_in / float(inner_n)
			orb_positions.append(center + Vector2.from_angle(ang_in) * (orbit_r * 0.68))
			orb_radii.append(36.0 * area_mult)
		for idx_out: int in range(outer_n):
			var ang_out: float = session.elapsed * 3.2 + TAU * idx_out / float(outer_n)
			orb_positions.append(center + Vector2.from_angle(ang_out) * (orbit_r * 1.18))
			orb_radii.append(44.0 * area_mult)
	else:
		var count: int = 2 + rank + extra
		for index: int in range(count):
			var angle: float = session.elapsed * 2.5 + TAU * index / float(count)
			orb_positions.append(center + Vector2.from_angle(angle) * orbit_r)
			orb_radii.append(32.0 * area_mult)

	var total_hits: int = 0
	for o_i: int in range(orb_positions.size()):
		var o_pos: Vector2 = orb_positions[o_i]
		var o_rad: float = orb_radii[o_i]
		destroy_enemy_bolts_in_radius(o_pos, o_rad)
		for e_i: int in range(enemies.size() - 1, -1, -1):
			if e_i >= enemies.size():
				continue
			var enemy: ShadowEnemy = enemies[e_i]
			if not enemy.alive:
				continue
			var eid: int = enemy.get_instance_id()
			if _orbit_hit_icd.has(eid):
				continue
			if enemy.is_hit_by_circle(o_pos, o_rad * 0.65):
				_orbit_hit_icd[eid] = 0.28 if evolved else 0.34
				deal_damage(enemy, damage, "orbit")
				total_hits += 1
	if total_hits > 0:
		if evolved:
			_grant_radiant_shield(float(total_hits) * 2.2)
		AudioManager.play_sfx(&"wpn_pulse", 0.10, -5.5)


func _launch_beacon_shot(dest: Vector2, damage: float, speed: float, evolved: bool) -> void:
	var shot: GlimmerShot = _shot_pool.acquire() as GlimmerShot
	if shot == null:
		_plant_beacon(dest, damage, evolved)
		return
	var origin: Vector2 = hero.get_weapon_anchor_world()
	var dir: Vector2 = origin.direction_to(dest) \
		if origin.distance_squared_to(dest) > 1.0 else Vector2.RIGHT
	shot.setup(origin, dir, damage, speed, "beacon")
	shot.evolved = evolved
	if evolved:
		shot.apply_evolved_visual()
	shot.has_target = true
	shot.target_pos = dest
	shots.append(shot)


func _plant_beacon(pos: Vector2, damage: float, evolved: bool) -> void:
	beacons.append({"position": pos, "left": session.beacon_duration(),
		"damage": damage, "evolved": evolved})
	AudioManager.play_sfx(&"wpn_beacon_stake", 0.05)
	burst(pos, 58.0, Color(1.0, 0.88, 0.44, 0.95), PackedVector2Array(), "beacon")
	if evolved:
		area_damage(pos, 68.0, damage * 0.45, "beacon")
	var art_rank: int = session.arts.get("beacon", 1)
	var limit: int = 5 if session.awakened.has("beacon") \
		else session.beacon_limit(art_rank)
	if beacons.size() >= limit:
		var poly: PackedVector2Array = _ordered_beacon_polygon()
		var any_evolved: bool = evolved or session.awakened.has("beacon")
		beacons.clear()
		_resolve_polygon_purification(poly, damage * 1.45, any_evolved)


func _ordered_beacon_polygon() -> PackedVector2Array:
	var center: Vector2 = Vector2.ZERO
	for b: Dictionary in beacons:
		center += b["position"] as Vector2
	center /= maxf(1.0, float(beacons.size()))
	var pairs: Array[Dictionary] = []
	for b: Dictionary in beacons:
		var p: Vector2 = b["position"]
		pairs.append({"pos": p, "angle": (p - center).angle()})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["angle"]) < float(b["angle"]))
	var poly: PackedVector2Array = PackedVector2Array()
	for entry: Dictionary in pairs:
		poly.append(entry["pos"])
	return poly


func fire(pos: Vector2, dir: Vector2, damage: float, speed: float, kind: String) -> GlimmerShot:
	var shot: GlimmerShot = _shot_pool.acquire() as GlimmerShot
	if shot != null:
		shot.setup(pos, dir, damage, speed, kind)
		shot.evolved = session.signature_awakened if kind.begins_with("sig_") \
			else session.awakened.has(kind)
		if shot.evolved:
			shot.apply_evolved_visual()
		shot.pierce_left = session.pierce_bonus() if kind != "star" else 99
		shots.append(shot)
	return shot


func _fire_enemy_shot(pos: Vector2, dir: Vector2, damage: float, speed: float,
		bolt_kind: String = "shadow_bolt") -> GlimmerShot:
	var shot: GlimmerShot = _shot_pool.acquire() as GlimmerShot
	if shot != null:
		shot.setup(pos, dir, damage, speed, bolt_kind)
		shots.append(shot)
	return shot


func _has_destructible_bolt_near(center: Vector2, rad: float) -> bool:
	var r2: float = rad * rad
	for shot: GlimmerShot in shots:
		if shot.enemy_shot and shot.destructible and shot.life > 0.0 \
				and shot.position.distance_squared_to(center) <= r2:
			return true
	return false


func destroy_enemy_bolts_in_radius(center: Vector2, rad: float) -> int:
	var r2: float = rad * rad
	var count: int = 0
	for i: int in range(shots.size() - 1, -1, -1):
		var shot: GlimmerShot = shots[i]
		if shot.enemy_shot and shot.destructible and shot.life > 0.0 \
				and shot.position.distance_squared_to(center) <= r2:
			count += 1
			_shatter_enemy_bolt(i)
	return count


func destroy_enemy_bolts_in_cone(origin: Vector2, dir: Vector2, rad: float,
		min_dot: float) -> int:
	var r2: float = rad * rad
	var count: int = 0
	for i: int in range(shots.size() - 1, -1, -1):
		var shot: GlimmerShot = shots[i]
		if not shot.enemy_shot or not shot.destructible or shot.life <= 0.0:
			continue
		var delta_v: Vector2 = shot.position - origin
		if delta_v.length_squared() <= r2 \
				and (delta_v.length_squared() < 400.0 or delta_v.normalized().dot(dir) >= min_dot):
			count += 1
			_shatter_enemy_bolt(i)
	return count


func destroy_enemy_bolts_on_segment(a: Vector2, b: Vector2, width: float) -> int:
	var w2: float = width * width
	var count: int = 0
	for i: int in range(shots.size() - 1, -1, -1):
		var shot: GlimmerShot = shots[i]
		if not shot.enemy_shot or not shot.destructible or shot.life <= 0.0:
			continue
		var pt: Vector2 = Geometry2D.get_closest_point_to_segment(shot.position, a, b)
		if pt.distance_squared_to(shot.position) <= w2:
			count += 1
			_shatter_enemy_bolt(i)
	return count


func destroy_enemy_bolts_in_polygon(poly: PackedVector2Array) -> int:
	if poly.size() < 3:
		return 0
	var count: int = 0
	for i: int in range(shots.size() - 1, -1, -1):
		var shot: GlimmerShot = shots[i]
		if not shot.enemy_shot or not shot.destructible or shot.life <= 0.0:
			continue
		if Geometry2D.is_point_in_polygon(shot.position, poly):
			count += 1
			_shatter_enemy_bolt(i)
	return count


func _shatter_enemy_bolt(idx: int) -> void:
	var shot: GlimmerShot = shots[idx]
	shot.life = 0.0
	burst(shot.position, 18.0, Color(0.88, 0.72, 1.0, 0.65))
	if not _iterating_shots:
		shots.remove_at(idx)
		_shot_pool.release(shot)
	if session != null and str(session.character.id) == "hua_ling":
		_hua_ling_haste_left = 1.6
		_add_hua_ling_charge(55.0)


func _cone_damage(origin: Vector2, dir: Vector2, rad: float, min_dot: float,
		amount: float, source: String, push: float = 0.0) -> int:
	var r2: float = rad * rad
	var hits: int = 0
	for index: int in range(enemies.size() - 1, -1, -1):
		if index >= enemies.size():
			continue
		var enemy: ShadowEnemy = enemies[index]
		if not enemy.alive:
			continue
		var to_e: Vector2 = enemy.position - origin
		if to_e.length_squared() <= r2 \
				and (to_e.length_squared() < 576.0 or to_e.normalized().dot(dir) >= min_dot):
			hits += 1
			if push > 0.0 and not enemy.is_boss():
				enemy.knockback += origin.direction_to(enemy.position) * push
			deal_damage(enemy, amount, source)
	if hits >= 4 and source != "passive_wave":
		_add_hua_ling_charge(65.0)
	return hits


func _detonate_cores_in_radius(center: Vector2, rad: float, blast_dmg: float) -> int:
	var r2: float = rad * rad
	var popped: int = 0
	for glimmer: Glimmer in glimmers:
		if glimmer.is_core and glimmer.position.distance_squared_to(center) <= r2:
			popped += 1
			glimmer.magnetized = true
			burst(glimmer.position, 68.0, Color(1.0, 0.86, 0.45, 0.82))
			area_damage(glimmer.position, 72.0, blast_dmg, "core_blast")
	if popped > 0:
		_refund_all_active_cooldowns(0.35 * float(popped))
	return popped


func _try_empower_shot_from_leylines(shot: GlimmerShot) -> void:
	var triggered: bool = false
	for ley: Dictionary in leylines:
		var poly: PackedVector2Array = ley["polygon"]
		for e_idx: int in range(poly.size()):
			var pt: Vector2 = Geometry2D.get_closest_point_to_segment(
				shot.position, poly[e_idx], poly[(e_idx + 1) % poly.size()])
			if pt.distance_squared_to(shot.position) <= 576.0:
				triggered = true
				break
		if triggered:
			break
	if not triggered:
		for s_idx: int in range(1, summons.size()):
			if bool(summons[s_idx].get("linked", false)):
				var s_pt: Vector2 = Geometry2D.get_closest_point_to_segment(
					shot.position, summons[s_idx - 1].position, summons[s_idx].position)
				if s_pt.distance_squared_to(shot.position) <= 576.0:
					triggered = true
					break
	if triggered:
		shot.empower_from_leyline()
		burst(shot.position, 24.0, Color(1.0, 0.92, 0.48, 0.7))
		if session.arts.has("prism"):
			var z_target: ShadowEnemy = nearest_enemy(shot.position, 220.0)
			if z_target != null:
				burst(Vector2.ZERO, 0.0, Color(0.75, 0.96, 1.0),
					PackedVector2Array([shot.position, z_target.position]))
				deal_damage(z_target, shot.damage * 0.55, "prism", false)


func _tick_shots(delta: float) -> void:
	_iterating_shots = true
	for index: int in range(shots.size() - 1, -1, -1):
		if index >= shots.size():
			continue
		var shot: GlimmerShot = shots[index]
		if shot.life <= 0.0:
			shots.remove_at(index)
			_shot_pool.release(shot)
			continue
		if shot.kind == "firefly":
			var target: ShadowEnemy = nearest_enemy(shot.position, 520.0)
			if target != null:
				shot.direction = shot.direction.slerp(
					shot.position.direction_to(target.get_hurtbox_center_world()),
					minf(1.0, delta * 6.5)).normalized()
		var return_anchor: Vector2 = hero.get_weapon_anchor_world() \
			if shot.kind == "star" else hero.get_body_center_world()
		shot.tick(delta, return_anchor)
		if shot.enemy_shot:
			# 严格双碰撞分离：敌方弹道检测玩家可见躯干受击胶囊（而非脚底移动碰撞点）
			var hurt_a: Vector2 = hero.position + Vector2(0.0, -8.0)
			var hurt_b: Vector2 = hero.get_hurtbox_center_world() + Vector2(0.0, -14.0)
			var closest_pt: Vector2 = Geometry2D.get_closest_point_to_segment(shot.position, hurt_a, hurt_b)
			var hit_rad: float = hero.hurtbox_radius + (14.0 if shot.kind == "abyss_orb" else 10.0)
			if shot.life > 0.0 and shot.position.distance_squared_to(closest_pt) <= hit_rad * hit_rad:
				shot.life = 0.0
				_apply_hero_damage(shot.damage)
				if not running:
					_iterating_shots = false
					return
		elif shot.kind != "beacon":
			if not shot.empowered:
				_try_empower_shot_from_leylines(shot)
			if shot.kind == "star":
				for b_idx: int in range(shots.size() - 1, -1, -1):
					var other: GlimmerShot = shots[b_idx]
					if other.enemy_shot and other.destructible and other.life > 0.0 \
							and other.position.distance_squared_to(shot.position) <= 1156.0:
						other.life = 0.0
						burst(other.position, 18.0, Color(0.88, 0.72, 1.0, 0.65))
			var shot_rad: float = 18.0 if shot.evolved else 12.0
			for n: int in range(enemies.size() - 1, -1, -1):
				var enemy: ShadowEnemy = enemies[n]
				if enemy.alive and not shot.hits.has(enemy.get_instance_id()) \
					and enemy.is_hit_by_circle(shot.position, shot_rad):
					shot.hits[enemy.get_instance_id()] = true
					deal_damage(enemy, shot.damage, shot.kind)
					if shot.kind != "star":
						if shot.pierce_left > 0:
							shot.pierce_left -= 1
						else:
							shot.life = 0.0
							break
		if shot.life <= 0.0:
			var end_pos: Vector2 = shot.position
			var end_dmg: float = shot.damage
			var end_kind: String = shot.kind
			var end_evolved: bool = shot.evolved
			shots.remove_at(index)
			_shot_pool.release(shot)
			if end_kind == "beacon":
				_plant_beacon(end_pos, end_dmg, end_evolved)
			elif end_kind == "dandelion":
				var blast_r: float = (185.0 if end_evolved else 82.0) \
					* session.skill_area_multiplier(_hero_shield > 0.0, _radiant_shield > 0.0)
				_pull_enemies_toward(end_pos, blast_r * (1.35 if end_evolved else 1.2),
					95.0 if end_evolved else 65.0)
				destroy_enemy_bolts_in_radius(end_pos, blast_r)
				area_damage(end_pos, blast_r, end_dmg, "dandelion")
				AudioManager.play_sfx(&"wpn_dandelion", 0.06)
				burst(end_pos, blast_r, Color(1.0, 0.93, 0.68, 0.95), PackedVector2Array(),
					"dandelion")
				if end_evolved:
					_spawn_glimmer(end_pos + Vector2(-10, 4), 6, true)
					_spawn_glimmer(end_pos + Vector2(10, -4), 6, true)
	_iterating_shots = false
	for c_idx: int in range(shots.size() - 1, -1, -1):
		var leftover: GlimmerShot = shots[c_idx]
		if leftover.life <= 0.0:
			shots.remove_at(c_idx)
			_shot_pool.release(leftover)


func _pull_enemies_toward(center: Vector2, pull_radius: float, pull_distance: float) -> void:
	var r2: float = pull_radius * pull_radius
	for enemy: ShadowEnemy in enemies:
		if enemy.alive and not enemy.is_boss() \
				and enemy.position.distance_squared_to(center) <= r2:
			var step_vec: Vector2 = enemy.position.direction_to(center) * pull_distance
			enemy.position += enemy.mover.resolve_motion(step_vec)


func _tick_glimmers(delta: float, radius: float) -> void:
	for index: int in range(glimmers.size() - 1, -1, -1):
		var glimmer: Glimmer = glimmers[index]
		if glimmer.expired():
			glimmers.remove_at(index)
			_glimmer_pool.release(glimmer)
			continue
		if glimmer.tick(delta, hero.position, radius):
			var was_core: bool = glimmer.is_core
			var xp_gain: int = maxi(1, roundi(float(glimmer.xp_value) * 1.5)) \
				if was_core else glimmer.xp_value
			session.add_xp(xp_gain)
			var energy_gain: float = (3.5 if was_core else 0.75)
			if str(session.character.id) == "ah_ying":
				energy_gain += 0.45
				_passive_pulse_left = 0.35
				var zap_target: ShadowEnemy = nearest_enemy(hero.position, 240.0)
				if zap_target != null:
					burst(Vector2.ZERO, 0.0, Color(1.0, 0.88, 0.45),
						PackedVector2Array([hero.position, zap_target.position]))
					deal_damage(zap_target, session.ah_ying_spark_damage(), "ah_ying_spark", false)
			_gain_energy(energy_gain)
			glimmers.remove_at(index)
			_glimmer_pool.release(glimmer)


func _tick_catalysts(delta: float) -> void:
	for index: int in range(catalysts.size() - 1, -1, -1):
		var chest: CatalystChest = catalysts[index]
		if chest.tick(delta, hero.position):
			var before_hp: float = session.health
			session.health = minf(session.max_health(), session.health + 20.0)
			session.record_heal(session.health - before_hp)
			_gain_energy(15.0, true)
			session.pending_catalysts += 1
			burst(hero.position, 150.0, Color(1.0, 0.88, 0.45, 0.85))
			AudioManager.play_sfx(&"awaken", 0.02)
			catalysts.remove_at(index)
			_catalyst_pool.release(chest)


func _tick_events(delta: float) -> void:
	_tide_left -= delta
	if _tide_left <= 3.0 and not _tide_warned:
		_tide_warned = true
		notice_posted.emit("暗潮将至 · 夜影正在涌动")
	if _tide_left <= 0.0:
		_tide_left = 70.0 if session.depth >= 3 else CONTENT.tide_interval
		_tide_warned = false
		burst(hero.position, 450.0, Color(0.6, 0.4, 0.85))


func nearest_enemy(pos: Vector2, radius: float,
		excluded: Array[ShadowEnemy] = []) -> ShadowEnemy:
	var result: ShadowEnemy
	var best: float = radius * radius
	for enemy: ShadowEnemy in enemies:
		if not enemy.alive or excluded.has(enemy):
			continue
		var distance: float = pos.distance_squared_to(enemy.position)
		if distance < best:
			best = distance
			result = enemy
	return result


func area_damage(pos: Vector2, radius: float, amount: float, source: String = "") -> int:
	var hits: int = 0
	for index: int in range(enemies.size() - 1, -1, -1):
		if index >= enemies.size():
			continue
		var enemy: ShadowEnemy = enemies[index]
		if enemy.is_hit_by_circle(pos, radius):
			hits += 1
			deal_damage(enemy, amount, source)
	if hits >= 4 and source != "passive_wave":
		_add_hua_ling_charge(65.0)
	return hits


func deal_damage(enemy: ShadowEnemy, amount: float, source: String = "",
		allow_refract: bool = true) -> void:
	if not enemy.alive:
		return
	var distance: float = enemy.position.distance_to(hero.position)
	var current_radius: float = effective_radius()
	if str(enemy.data.id) == "shield" and not enemy.shield_broken \
			and source != "beacon_loop" and distance > current_radius * 0.5:
		var show_block_tag: bool = enemy.block_feedback(hero.position)
		var b_pos: Vector2 = enemy.get_hurtbox_center_world()
		if _frame_hit_vfx < 10:
			_frame_hit_vfx += 1
			spawn_hit_spark(b_pos, Color(0.86, 0.90, 0.98, 1.0), false)
		if show_block_tag:
			AudioManager.play_sfx(&"wpn_star", 0.14, -7.0)
			if Settings.show_damage_numbers:
				spawn_combat_tag(b_pos, "格挡", Color(0.84, 0.88, 0.96, 0.96))
		return
	var multiplier: float = 0.5 if distance > current_radius else 1.0
	if distance <= current_radius * 0.5:
		multiplier *= 1.45 if str(session.character.id) == "xing_chuan" else 1.25
	elif source == "sig_xing":
		multiplier *= 1.35
	var refracted: bool = false
	if allow_refract and str(session.character.id) == "xing_chuan" \
			and distance > current_radius * 0.5 and distance <= current_radius * 1.2:
		if session.rng.randf() < session.xing_chuan_crit_chance():
			multiplier *= session.xing_chuan_crit_multiplier()
			refracted = true
			_passive_pulse_left = 0.35
	if session.burn_chance() > 0.0 and source != "burn" \
			and session.rng.randf() < session.burn_chance():
		enemy.burn_left = maxf(enemy.burn_left, 3.0)
	if session.rank("pull") > 0 and not enemy.is_boss() and source in [
			"firefly", "star", "prism", "dandelion", "beacon"]:
		var pull_anchor: Vector2 = beacons.back()["position"] \
			if not beacons.is_empty() else hero.position
		enemy.knockback = enemy.position.direction_to(pull_anchor) * (55.0 + 25.0 * session.rank("pull"))
	var final_damage: float = amount * multiplier
	var is_crit: bool = refracted
	if not refracted and source not in ["burn", "thorns"] \
			and session.rng.randf() < session.crit_chance():
		final_damage *= session.crit_damage()
		is_crit = true
	var is_heavy: bool = is_crit or final_damage >= 42.0 \
		or source in ["beacon_loop", "sig_tong", "xing_meteor", "radiant_nova", "ultimate"]
	var is_elite_or_boss: bool = enemy.is_boss() \
		or str(enemy.data.id) in ["elite", "shield", "scissors"]
	if is_elite_or_boss and source not in ["burn", "thorns"] \
			and _leech_cd_left <= 0.0 and session.lifesteal_boss_chance() > 0.0:
		if session.rng.randf() < session.lifesteal_boss_chance():
			var pre_boss_hp: float = session.health
			session.health = minf(session.max_health(), session.health + session.lifesteal_heal())
			session.record_heal(session.health - pre_boss_hp)
			_leech_cd_left = 0.25
	var hit_pos: Vector2 = enemy.get_hurtbox_center_world()
	var is_lit_hit: bool = distance <= current_radius
	var dealt_actual: float = minf(enemy.hp, final_damage)
	var kb_force: float = float(KNOCKBACK_SOURCES.get(source, 0.0))
	var died: bool = enemy.hit(final_damage, hero.position, is_heavy, kb_force)
	session.record_damage(source, maxf(0.0, dealt_actual))
	if source != "burn":
		AudioManager.play_sfx(&"hit", 0.14 if is_crit else 0.10, 1.5 if is_crit else -0.8)
	if is_crit or is_heavy:
		_shake = maxf(_shake, 0.22 if is_crit else 0.16)
	if _frame_hit_vfx < 10 or is_crit or died or is_elite_or_boss:
		_frame_hit_vfx += 1
		spawn_hit_spark(hit_pos, _hit_spark_color(source, is_crit),
			is_crit or is_heavy or died)
		if Settings.show_damage_numbers and final_damage >= 1.0:
			spawn_damage_number(hit_pos, final_damage, is_lit_hit, is_crit)
	if refracted:
		var bounce: ShadowEnemy = nearest_enemy(hit_pos, 220.0, [enemy])
		if bounce != null:
			burst(Vector2.ZERO, 0.0, Color(0.62, 0.92, 1.0),
				PackedVector2Array([hit_pos, bounce.position]))
			deal_damage(bounce, final_damage * 0.55, "xing_refract", false)
		_on_xing_chuan_crit(hit_pos)
	if died:
		_kill_enemy(enemy, source)


func spawn_hit_spark(pos: Vector2, color: Color, is_big: bool = false) -> void:
	if _spark_pool == null:
		return
	var spark: HitSpark = _spark_pool.acquire() as HitSpark
	if spark != null:
		spark.setup(to_global(pos), color, is_big, _spark_pool)


func spawn_damage_number(pos: Vector2, amount: float, is_lit: bool, is_crit: bool) -> void:
	if _damage_number_pool == null:
		return
	var num: DamageNumber = _damage_number_pool.acquire() as DamageNumber
	if num != null:
		_dmg_pop_seq += 1
		var jitter_x: float = float((_dmg_pop_seq % 5) - 2) * 7.5
		num.setup(to_global(pos), maxi(1, roundi(amount)), is_lit, is_crit,
			_damage_number_pool, jitter_x)


func spawn_combat_tag(pos: Vector2, tag_text: String, tint: Color) -> void:
	if _damage_number_pool == null:
		return
	var num: DamageNumber = _damage_number_pool.acquire() as DamageNumber
	if num != null:
		_dmg_pop_seq += 1
		var jitter_x: float = float((_dmg_pop_seq % 5) - 2) * 6.0
		num.setup_tag(to_global(pos), tag_text, tint, _damage_number_pool, jitter_x)


func _hit_spark_color(source: String, is_crit: bool) -> Color:
	if is_crit:
		return Color(1.0, 0.94, 0.52, 1.0)
	match source:
		"prism", "sig_xing", "xing_refract", "xing_meteor", "crystal":
			return Color(1.0, 0.97, 0.86, 1.0)
		"sig_hua", "dandelion", "passive_wave":
			return Color(1.0, 0.93, 0.72, 1.0)
		"sig_tong", "orbit", "burn":
			return Color(1.0, 0.62, 0.26, 1.0)
		_:
			return Color(1.0, 0.86, 0.44, 1.0)


func _tick_pending_explosions(delta: float) -> void:
	for i: int in range(_pending_explosions.size() - 1, -1, -1):
		if i >= _pending_explosions.size():
			continue
		_pending_explosions[i]["left"] = float(_pending_explosions[i]["left"]) - delta
		if float(_pending_explosions[i]["left"]) <= 0.0:
			var exp_data: Dictionary = _pending_explosions[i]
			_pending_explosions.remove_at(i)
			var e_pos: Vector2 = exp_data["pos"] as Vector2
			var e_rad: float = float(exp_data["enemy_radius"])
			var p_rad: float = float(exp_data["player_radius"])
			var e_dmg: float = float(exp_data["enemy_dmg"])
			var p_dmg: float = float(exp_data["player_dmg"])
			burst(e_pos, e_rad, Color(1.0, 0.50, 0.14, 0.92), PackedVector2Array(), "nova")
			AudioManager.play_sfx(&"flare", 0.06, -2.5)
			_shake = maxf(_shake, 0.28)
			area_damage(e_pos, e_rad, e_dmg, "moth_blast")
			if p_dmg > 0.0 and hero.position.distance_squared_to(e_pos) <= p_rad * p_rad:
				session.fuel = maxf(0.0, session.fuel - 5.0)
				_apply_hero_damage(p_dmg)
				if not running:
					return


func _spawn_death_fx(enemy_id: String, pos: Vector2, tex: Texture2D, off: Vector2,
		rest_sc: float, flip_h: bool, hit_dir: Vector2) -> void:
	if _death_fx_pool == null:
		return
	var fx: EnemyDeathFx = _death_fx_pool.acquire() as EnemyDeathFx
	if fx != null:
		fx.setup(enemy_id, to_global(pos), tex, off, rest_sc, flip_h, hit_dir, _death_fx_pool)


func _kill_enemy(enemy: ShadowEnemy, source: String = "") -> void:
	var pos: Vector2 = enemy.position
	var was_boss: bool = enemy.is_boss()
	var kind: String = str(enemy.data.id)
	var xp: int = int(enemy.data.xp)
	var spr_tex: Texture2D = enemy.sprite.texture if enemy.sprite != null else null
	var spr_off: Vector2 = enemy.sprite.offset if enemy.sprite != null else Vector2.ZERO
	var spr_scale: float = enemy._rest_scale
	var spr_flip: bool = enemy.sprite.flip_h if enemy.sprite != null else false
	var hit_dir: Vector2 = enemy.knockback.normalized() \
		if enemy.knockback.length_squared() > 1.0 else hero.position.direction_to(pos)
	if source == "firefly" and session.awakened.has("firefly"):
		xp += 2
	_spawn_death_fx(kind, pos, spr_tex, spr_off, spr_scale, spr_flip, hit_dir)
	if not was_boss:
		var is_elite_kill: bool = kind in ["elite", "shield", "scissors"]
		if is_elite_kill:
			_shake = maxf(_shake, 0.36)
		elif kind != "round":
			_shake = maxf(_shake, 0.12)
		if kind == "moth":
			_pending_explosions.append({
				"pos": pos,
				"left": EnemyDeathFx.VOLATILE_FUSE,
				"enemy_dmg": 34.0 * session.brightness(),
				"player_dmg": 0.0 if source == "moth_impact" else 10.0,
				"enemy_radius": 96.0,
				"player_radius": 72.0,
			})
		elif kind == "shield":
			AudioManager.play_sfx(&"shield_break", 0.04)
			burst(pos, 95.0, Color(1.0, 0.80, 0.36, 0.78), PackedVector2Array(), "wave")
			for other: ShadowEnemy in enemies:
				if other != enemy and other.alive and not other.is_boss() \
						and other.position.distance_squared_to(pos) <= 9025.0:
					other.knockback += pos.direction_to(other.position) * 190.0
		elif kind == "mist":
			burst(pos, 86.0, Color(0.72, 0.36, 0.98, 0.82), PackedVector2Array(), "dissolve")
		elif kind == "elite":
			burst(pos, 96.0, Color(0.48, 0.62, 1.0, 0.85), PackedVector2Array(), "dissolve")
	session.kills += 1
	var kill_energy: float = 20.0 if enemy.is_boss() \
		else (6.0 if kind in ["elite", "shield", "scissors"] else 1.2)
	_gain_energy(kill_energy)
	if session.lifesteal_heal() > 0.0 and _leech_cd_left <= 0.0:
		var pre_l_hp: float = session.health
		session.health = minf(session.max_health(), session.health + session.lifesteal_heal())
		session.record_heal(session.health - pre_l_hp)
		_leech_cd_left = 0.25
	_remove_enemy(enemy)
	_spawn_glimmer(pos, xp, false)
	var luck_core_bonus: float = session.luck_value() * 0.004
	if luck_core_bonus > 0.0 and session.rng.randf() < luck_core_bonus * 0.5:
		session.bonus_stardust += 1
	var spawn_core: bool = kind in ["elite", "shield", "scissors"] or session.rank("burn") > 0
	if not spawn_core and str(session.character.id) == "ah_ying":
		if session.rng.randf() < session.ah_ying_proc_chance() + luck_core_bonus:
			spawn_core = true
			_passive_pulse_left = 0.45
	elif not spawn_core and session.arts.has("beacon"):
		spawn_core = session.rng.randf() < 0.35 + luck_core_bonus
	elif not spawn_core and luck_core_bonus > 0.0:
		spawn_core = session.rng.randf() < luck_core_bonus
	if spawn_core and source != "moth_impact":
		_spawn_glimmer(pos + Vector2(10.0, -6.0), maxi(4, xp), true)
	if kind in ["elite", "shield", "scissors"]:
		_spawn_catalyst(pos)
		notice_posted.emit("首领遗落 · 拾取【遗落古灯】触发灯火馈赠")
	if kind == "mist":
		for i: int in range(4):
			var child: ShadowEnemy = spawn_enemy(0)
			if child != null:
				child.position = pos + Vector2.from_angle(i * TAU / 4.0) * 30.0
	if was_boss:
		session.bosses_defeated += 1
		session.boss_defeated = session.bosses_defeated >= (2 if session.long_night else 1)
		session.boss_spawned = session.boss_defeated
		boss = null
		boss_hp = 0.0
		_boss_followup_waves = 0
		_shake = 1.0
		if session.boss_defeated:
			_begin_boss_death_cinematic(pos)
		else:
			AudioManager.play_bgm(&"crystal" if field.cave else &"meadow")
			notice_posted.emit("长夜过半 · 继续守灯")
			burst(pos, 300.0, Color(1, 0.85, 0.6), PackedVector2Array(), "nova")


func _begin_boss_death_cinematic(pos: Vector2) -> void:
	_boss_death_pos = pos
	_boss_death_duration = 2.6
	_boss_death_left = _boss_death_duration
	_boss_death_tick = 0.0
	hazards.clear()
	for s_i: int in range(shots.size() - 1, -1, -1):
		var s: GlimmerShot = shots[s_i]
		if s.enemy_shot:
			shots.remove_at(s_i)
			_shot_pool.release(s)
	for e_i: int in range(enemies.size() - 1, -1, -1):
		var other: ShadowEnemy = enemies[e_i]
		burst(other.position, 32.0, Color(1.0, 0.88, 0.56, 0.85), PackedVector2Array(), "dissolve")
		_remove_enemy(other)
	AudioManager.play_sfx(&"wpn_beacon_loop", 0.0)
	notice_posted.emit("夜魇伏诛 · 黎明破晓")
	if DisplayServer.get_name() != "headless":
		Engine.time_scale = 0.25


func _tick_boss_death_cinematic(delta: float) -> void:
	var real_dt: float = delta / maxf(0.05, Engine.time_scale)
	_boss_death_left = maxf(0.0, _boss_death_left - real_dt)
	var elapsed_c: float = _boss_death_duration - _boss_death_left
	if elapsed_c >= 0.45 and Engine.time_scale < 0.99:
		Engine.time_scale = 1.0
	if elapsed_c < 1.05:
		# 第一阶段：Boss 紧闭双眼剧烈挣扎、眼缝/斗篷迸出白金裂光，保持画面干净不遮挡逐帧演出
		_shake = maxf(_shake, lerpf(0.28, 0.72, elapsed_c / 1.05))
	elif elapsed_c < 1.75:
		# 第二阶段：高潮星爆净化清场
		if _boss_death_tick == 0.0:
			_boss_death_tick = 0.24
			burst(_boss_death_pos, 320.0, Color(1.0, 0.92, 0.58, 0.98), PackedVector2Array(), "nova")
			AudioManager.play_sfx(&"flare", 0.0)
			_shake = 0.95
		else:
			_boss_death_tick -= real_dt
			if _boss_death_tick <= 0.0:
				_boss_death_tick = 0.24
				var ang: float = elapsed_c * 7.4
				var off: Vector2 = Vector2.from_angle(ang) * (35.0 + elapsed_c * 42.0)
				burst(_boss_death_pos + off, 120.0 + elapsed_c * 75.0,
					Color(1.0, 0.86, 0.44, 0.88), PackedVector2Array(), "beacon")
				_shake = maxf(_shake, 0.62)
				AudioManager.play_sfx(&"wpn_pulse", 0.08, -2.5)
	elif elapsed_c >= 1.75 and _boss_death_tick > -50.0:
		# 第三阶段：余韵光尘收束迎接黎明
		_boss_death_tick = -100.0
		burst(_boss_death_pos, 460.0, Color(1.0, 0.94, 0.65, 0.95), PackedVector2Array(), "nova")
		AudioManager.play_sfx(&"awaken", 0.0)
	_shake = maxf(0.0, _shake - real_dt * 2.2)
	hero.camera.offset = Vector2(sin(elapsed_c * 68.0), cos(elapsed_c * 54.0)) \
		* _shake * _shake * 8.0 * Settings.screen_shake_scale
	session.dawn = lerpf(0.82, 1.0, clampf(elapsed_c / _boss_death_duration, 0.0, 1.0))
	_sync_world_vfx()
	queue_redraw()
	if _boss_death_left <= 0.0:
		Engine.time_scale = 1.0
		session.dawn = 1.0
		running = false
		dawn_reached.emit()


func dawn_wash_alpha() -> float:
	if _boss_death_left <= 0.0:
		return 0.0
	var elapsed_c: float = _boss_death_duration - _boss_death_left
	return clampf((elapsed_c - 1.55) / 0.90, 0.0, 0.82)


func _spawn_glimmer(pos: Vector2, xp: int, as_core: bool) -> void:
	var glimmer: Glimmer = _glimmer_pool.acquire() as Glimmer
	if glimmer != null:
		glimmer.setup(pos, xp, as_core, CONTENT.shadow_core_lifetime)
		glimmers.append(glimmer)
	else:
		session.add_xp(xp)


func _spawn_catalyst(pos: Vector2) -> void:
	if _catalyst_pool != null:
		var chest: CatalystChest = _catalyst_pool.acquire() as CatalystChest
		if chest != null:
			chest.setup(pos)
			catalysts.append(chest)
			return
	session.pending_catalysts += 1


func _remove_enemy(enemy: ShadowEnemy) -> void:
	enemies.erase(enemy)
	_enemy_pool.release(enemy)


func burst(pos: Vector2, radius: float, color: Color,
		polygon: PackedVector2Array = PackedVector2Array(), mode: String = "wave",
		arc_angle: float = 0.0, arc_span: float = TAU) -> void:
	var effect: BloomBurst = _burst_pool.acquire() as BloomBurst
	if effect != null:
		effect.setup(pos, radius, color, _burst_pool, polygon, mode, arc_angle, arc_span)


func _on_loop_closed(polygon: PackedVector2Array) -> void:
	if session == null or not running:
		return
	var base_dmg: float = (CONTENT.loop_damage + 4.0 * session.level) * session.brightness()
	_resolve_polygon_purification(polygon, base_dmg, false)


func _resolve_polygon_purification(polygon: PackedVector2Array, base_damage: float,
		evolved: bool, grant_charge: bool = true) -> void:
	if polygon.size() < 3:
		return
	field.fill_polygon(polygon)
	session.loops += 1
	if grant_charge:
		_gain_energy(CONTENT.loop_fuel)
	_grant_guard_buff()
	for aid: String in cooldowns:
		if aid != "beacon":
			cooldowns[aid] = maxf(0.0, cooldowns[aid] - CONTENT.beacon_cooldown_refund)
	var center: Vector2 = Vector2.ZERO
	var max_span: float = 80.0
	for p: Vector2 in polygon:
		center += p
	center /= float(polygon.size())
	for p: Vector2 in polygon:
		max_span = maxf(max_span, center.distance_to(p))
	var vacuum_r: float = max_span + CONTENT.shadow_core_vacuum_radius * (1.0 + session.pull_bonus())
	if session.rank("pull") > 0:
		_pull_enemies_toward(center, vacuum_r * 0.85, 52.0)
	var hits: int = 0
	var shattered: int = 0
	for index: int in range(enemies.size() - 1, -1, -1):
		if index >= enemies.size():
			continue
		var enemy: ShadowEnemy = enemies[index]
		if not enemy.alive:
			continue
		var inside: bool = Geometry2D.is_point_in_polygon(enemy.position, polygon)
		if not inside:
			for e_i: int in range(polygon.size()):
				var seg_pt: Vector2 = Geometry2D.get_closest_point_to_segment(
					enemy.position, polygon[e_i], polygon[(e_i + 1) % polygon.size()])
				if seg_pt.distance_squared_to(enemy.position) <= 1296.0:
					inside = true
					break
		if inside:
			hits += 1
			enemy.interrupt_cast()
			if str(enemy.data.id) == "shield" and not enemy.shield_broken:
				enemy.shield_broken = true
				enemy.root_left = maxf(enemy.root_left, 1.5)
				shattered += 1
			deal_damage(enemy, base_damage * (3.0 if enemy.is_boss() else 1.0), "beacon_loop")
	var cores_popped: int = 0
	destroy_enemy_bolts_in_polygon(polygon)
	for glimmer: Glimmer in glimmers:
		if glimmer.position.distance_squared_to(center) <= vacuum_r * vacuum_r \
				or Geometry2D.is_point_in_polygon(glimmer.position, polygon):
			glimmer.magnetized = true
			if glimmer.is_core:
				cores_popped += 1
				burst(glimmer.position, 64.0, Color(1.0, 0.82, 0.42, 0.8))
				area_damage(glimmer.position, 68.0, base_damage * 0.55, "core_blast")
	if cores_popped > 0:
		_refund_all_active_cooldowns(0.35 * float(cores_popped))
	if evolved:
		_grant_radiant_shield(maxf(5.0, float(hits) * 3.8))
		leylines.append({"polygon": polygon, "left": CONTENT.beacon_leyline_seconds,
			"tick": 0.25, "damage": base_damage * 0.45})
	var ring: PackedVector2Array = polygon.duplicate()
	ring.append(polygon[0])
	burst(Vector2.ZERO, 0.0, Color(1, 0.88, 0.55), ring)
	_shake = 0.25 if evolved else 0.5
	if not evolved:
		_impact_left = maxf(_impact_left, 0.06)
	AudioManager.play_sfx(&"wpn_beacon_loop", 0.03)
	if shattered > 0:
		AudioManager.play_sfx(&"shield_break", 0.04)
	if shattered > 0 or cores_popped > 0:
		notice_posted.emit("灯桩成圈 · 净化 %d  破盾 %d  引爆残核 %d" % [hits, shattered, cores_popped])


func _grant_guard_buff() -> void:
	if session.rank("guard") > 0:
		_guard_shield = maxf(_guard_shield, session.guard_shield_amount())
		_guard_speed_left = session.guard_speed_duration()


func _on_flowers_opened(count: int) -> void:
	if session != null and ultimate_left <= 0.0:
		_gain_energy(float(count) * 0.25)


func use_active() -> void:
	if session == null or not running or active_left > 0.0:
		return
	var id: String = str(session.character.id)
	if not session.spend_active_bar():
		return
	active_left = CONTENT.active_cooldowns[id] * session.cooldown_multiplier()
	_grant_guard_buff()
	hero.cast_feedback()
	var radius: float = effective_radius()
	match id:
		"hua_ling":
			for i: int in range(1, 4):
				var pos: Vector2 = hero.position + hero.facing * i * 85.0
				area_damage(pos, 85.0, 42.0 * session.brightness(), "active")
				burst(pos, 85.0, Color(0.65, 1.0, 0.88))
				for enemy: ShadowEnemy in enemies:
					if enemy.position.distance_squared_to(pos) <= 7225.0:
						enemy.root_left = CONTENT.seed_root_seconds
						enemy.interrupt_cast()
			_plant_beacon(hero.position + hero.facing * 150.0,
				36.0 * session.brightness(), session.awakened.has("beacon"))
		"tong_hu":
			_invulnerable_left = 1.0
			_dash_left = CONTENT.dash_seconds
			_beam_direction = hero.facing
		"xing_chuan":
			_beam_left = CONTENT.beam_seconds
			_beam_tick = 0.0
			var target: ShadowEnemy = nearest_enemy(hero.position, 650.0)
			_beam_direction = hero.position.direction_to(target.position) \
				if target != null else hero.facing
		_:
			_flare_boost_left = CONTENT.flare_boost_seconds
			area_damage(hero.position, radius, 40.0 * session.brightness(), "active")
			for enemy: ShadowEnemy in enemies:
				if enemy.alive and enemy.position.distance_squared_to(hero.position) <= radius * radius:
					enemy.interrupt_cast()
			burst(hero.position, radius * 1.08, Color(1.0, 0.80, 0.34, 0.98),
				PackedVector2Array(), "nova")
	_shake = 0.5
	match id:
		"hua_ling":
			AudioManager.play_sfx(&"wpn_dandelion", 0.04)
		"tong_hu":
			AudioManager.play_sfx(&"wpn_beacon_stake", 0.04)
		"xing_chuan":
			AudioManager.play_sfx(&"wpn_prism", 0.03)
		_:
			AudioManager.play_sfx(&"flare", 0.0)


func use_ultimate() -> void:
	if session == null or not running:
		return
	if session.charge >= CONTENT.ultimate_charge - 0.01 and not session.is_ultimate_ready():
		session.fuel = session.max_fuel()
	if not session.spend_ultimate_bars():
		return
	ultimate_left = CONTENT.ultimate_durations[str(session.character.id)]
	hero.cast_feedback()
	match str(session.character.id):
		"hua_ling":
			var star_poly: PackedVector2Array = PackedVector2Array()
			for i: int in range(5):
				star_poly.append(hero.position + Vector2.from_angle(i * TAU / 5.0 - PI * 0.5) * 210.0)
			_resolve_polygon_purification(star_poly, 165.0 * session.brightness(), true, false)
		"tong_hu":
			summons.append({"position": hero.position, "left": 15.0,
				"damage": 100.0 * session.brightness(), "pulse": 0.0,
				"radius": 180.0, "tower": true})
		"xing_chuan":
			_meteors_left = CONTENT.meteor_count
			_meteor_tick = 0.0
		_:
			area_damage(hero.position, 320.0, 100.0 * session.brightness(), "ultimate")
	burst(hero.position, 360.0, Color(1.0, 0.86, 0.42, 0.98), PackedVector2Array(), "nova")
	_shake = 0.8
	AudioManager.play_sfx(&"awaken", 0.02)
	AudioManager.play_sfx(&"flare", 0.0)


func revive() -> bool:
	if session == null or session.revives >= 1 or session.settled:
		return false
	session.revives += 1
	session.health = session.max_health()
	session.fuel = session.max_fuel()
	_invulnerable_left = 3.0
	area_damage(hero.position, 230.0, 150.0, "revive")
	running = true
	return true


func _sync_world_vfx() -> void:
	if session == null:
		return
	var shield_active: bool = total_shield() > 0.0
	var rad_mix: float = 1.0 if (_radiant_shield > 0.0 and _hero_shield <= 0.0) \
		else (0.55 if _radiant_shield > 0.0 else 0.0)
	var fill_r: float = clampf(_radiant_shield / maxf(1.0, session.max_health() * 0.85), 0.15, 1.0) \
		if _radiant_shield > 0.0 else 1.0
	hero.set_shield_visual(shield_active, rad_mix, fill_r)
	hero.set_sun_aura(ultimate_left > 0.0 or _flare_boost_left > 0.0)
	if _world_vfx == null:
		return
	_world_vfx.sync_hazards(hazards, CONTENT.hazard_duration)
	_world_vfx.sync_rifts(_star_rifts)
	_pending_telegraphs.clear()
	for enemy: ShadowEnemy in enemies:
		if not enemy.alive:
			continue
		if enemy.boss_windup_left > 0.0:
			_draw_boss_warning(enemy)
		if enemy.cast_windup_left > 0.0:
			var c_prog: float = 1.0 - enemy.cast_windup_left / maxf(0.05, enemy.cast_duration)
			match enemy.cast_kind:
				"hazard":
					var rad: float = CONTENT.hazard_radius \
						* (1.15 if str(enemy.data.id) == "mist" else 0.92)
					_draw_warning_circle(enemy.cast_target, rad, c_prog,
						Color(0.94, 0.14, 0.20, 0.96))
				"cleave":
					_pending_telegraphs.append({"position": enemy.position, "radius": 145.0,
						"progress": c_prog, "tint": Color(0.96, 0.14, 0.18, 0.96), "mode": 1,
						"angle": enemy.dash_dir.angle(), "half_span": 1.15})
				"dark_pulse":
					_draw_warning_circle(enemy.position, CONTENT.elite_pulse_radius, c_prog,
						Color(0.92, 0.12, 0.22, 0.96))
					if enemy.cast_target.distance_squared_to(enemy.position) > 10000.0:
						_draw_warning_circle(enemy.cast_target, CONTENT.hazard_radius * 1.08,
							c_prog, Color(0.92, 0.12, 0.22, 0.96))
	_world_vfx.sync_telegraphs(_pending_telegraphs)


func _draw_boss_warning(enemy: ShadowEnemy) -> void:
	var progress: float = 1.0 - enemy.boss_windup_left / CONTENT.boss_windup_seconds
	if str(enemy.data.id) == "witch":
		_draw_warning_circle(enemy.boss_target, CONTENT.boss_fog_radius, progress,
			Color(0.92, 0.12, 0.24, 0.96))
		if enemy.boss_has_secondary:
			_draw_warning_circle(enemy.boss_secondary_target, CONTENT.boss_fog_radius,
				progress, Color(0.92, 0.12, 0.24, 0.96))
	else:
		_draw_warning_circle(enemy.position, float(enemy.data.size) * 0.65,
			progress, Color(0.96, 0.14, 0.18, 0.96))
	for index: int in range(enemy.boss_ring_positions.size()):
		var worm_slot: bool = enemy.boss_ring_kinds[index] == 3
		_draw_warning_circle(enemy.boss_ring_positions[index], 28.0, progress,
			Color(0.84, 0.10, 0.24, 0.95) if worm_slot else Color(0.96, 0.14, 0.18, 0.96))


func _draw_warning_circle(center: Vector2, radius: float, progress: float, tint: Color) -> void:
	_pending_telegraphs.append({"position": center, "radius": radius,
		"progress": progress, "tint": tint, "mode": 0})


func _draw() -> void:
	if session == null:
		return
	var elapsed: float = session.elapsed
	for ley: Dictionary in leylines:
		var poly: PackedVector2Array = ley["polygon"]
		var fade: float = clampf(float(ley["left"]) / CONTENT.beacon_leyline_seconds, 0.0, 1.0)
		for i: int in range(poly.size()):
			_draw_energy_ribbon(poly[i], poly[(i + 1) % poly.size()],
				Color(1.0, 0.86, 0.38, 0.88 * fade), 8.0, elapsed * 2.2 + float(i) * 0.35)
	if beacons.size() >= 2:
		for i: int in range(beacons.size() - 1):
			_draw_energy_ribbon(beacons[i]["position"], beacons[i + 1]["position"],
				Color(1.0, 0.82, 0.38, 0.56), 4.5, elapsed * 1.4 + float(i) * 0.4)
	for b: Dictionary in beacons:
		var b_pos: Vector2 = b["position"]
		var pulse: float = 0.88 + sin(elapsed * 5.0 + b_pos.x * 0.05) * 0.14
		_draw_soft_glow(b_pos, 42.0 * pulse, Color(1.0, 0.78, 0.30, 0.42))
		_draw_rune_diamond(b_pos, 18.0 * pulse, Color(1.0, 0.94, 0.62, 0.82))
		draw_texture_rect(BEACON_ICON, Rect2(b_pos - Vector2(18, 22), Vector2(36, 36)), false)
	for enemy: ShadowEnemy in enemies:
		if not enemy.alive:
			continue
		if enemy.cast_windup_left > 0.0 and enemy.cast_kind in ["moth_dash", "shield_lance"]:
			_draw_moth_dash_lance(enemy)
	for arc: Dictionary in _slash_arcs:
		var a_pos: Vector2 = arc["position"]
		var a_ang: float = float(arc["angle"])
		var a_span: float = float(arc["span"])
		var a_rad: float = float(arc["radius"])
		var a_fade: float = clampf(float(arc["left"]) / maxf(0.05, float(arc["max_left"])),
			0.0, 1.0)
		var a_col: Color = arc["color"]
		var cur_r: float = a_rad * (1.0 - 0.12 * (1.0 - a_fade))
		_draw_crescent_slash(a_pos, cur_r, a_ang, a_span, a_col, a_fade)
	var draw_radius: float = -1.0
	if session.arts.has("orbit") and not is_debug_art_disabled("orbit"):
		draw_radius = effective_radius()
		var orbit_center: Vector2 = hero.get_body_center_world()
		var orbit_r: float = _orbit_radius(draw_radius) \
			* session.skill_area_multiplier(_hero_shield > 0.0, _radiant_shield > 0.0)
		if session.awakened.has("orbit"):
			var inner_n: int = 4
			var outer_n: int = 6 + session.extra_projectiles()
			for idx_in: int in range(inner_n):
				var ang_in: float = -elapsed * 3.4 + TAU * idx_in / float(inner_n)
				_draw_orbit_comet(orbit_center, orbit_r * 0.68, ang_in, -1.0, 34.0, true)
			for idx_out: int in range(outer_n):
				var ang_out: float = elapsed * 3.2 + TAU * idx_out / float(outer_n)
				_draw_orbit_comet(orbit_center, orbit_r * 1.18, ang_out, 1.0, 42.0, true)
		else:
			var count: int = 2 + session.arts["orbit"] + session.extra_projectiles()
			for index: int in range(count):
				var angle: float = elapsed * 2.5 + TAU * index / float(count)
				_draw_orbit_comet(orbit_center, orbit_r, angle, 1.0, 32.0, false)
	for chest: CatalystChest in catalysts:
		var rel: Vector2 = chest.position - hero.position
		if absf(rel.x) > 560.0 or absf(rel.y) > 290.0:
			var c_dir: Vector2 = rel.normalized()
			var tip: Vector2 = hero.position + Vector2(
				clampf(rel.x, -565.0, 565.0), clampf(rel.y, -285.0, 285.0))
			var ortho: Vector2 = c_dir.orthogonal() * 8.5
			_draw_soft_glow(tip - c_dir * 12.0, 22.0, Color(1.0, 0.85, 0.35, 0.55))
			draw_colored_polygon(PackedVector2Array([
				tip, tip - c_dir * 18.0 + ortho, tip - c_dir * 13.0, tip - c_dir * 18.0 - ortho
			]), Color(1.0, 0.92, 0.48, 0.96))
	for index: int in range(summons.size()):
		var summon: Dictionary = summons[index]
		var s_pos: Vector2 = summon.position
		var s_pulse: float = 0.9 + sin(elapsed * 4.5 + float(index)) * 0.12
		_draw_soft_glow(s_pos, 52.0 * s_pulse, Color(1.0, 0.76, 0.32, 0.34))
		_draw_ability(s_pos + Vector2(0, -12.0 + sin(elapsed * 3.0)),
			6, 90.0 if bool(summon.get("tower", false)) else 48.0)
		if bool(summon.get("linked", false)) and index > 0:
			_draw_energy_ribbon(summons[index - 1].position, s_pos,
				Color(1.0, 0.82, 0.38, 0.78), 5.5, elapsed * 1.8 + float(index) * 0.3)
	if field.cave:
		if draw_radius < 0.0:
			draw_radius = effective_radius()
		for crystal: Node2D in crystals:
			if crystal.position.distance_to(hero.position) < draw_radius:
				_draw_energy_ribbon(crystal.position, crystal.position + Vector2.RIGHT * 288.0,
					Color(0.55, 0.88, 1.0, 0.78), 9.0, elapsed * 2.5)


func _draw_soft_glow(center: Vector2, radius: float, tint: Color) -> void:
	draw_texture_rect(GLOW_TEX, Rect2(center - Vector2.ONE * radius,
		Vector2.ONE * (radius * 2.0)), false, tint)


func _draw_rune_diamond(center: Vector2, rad: float, tint: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0, -rad), center + Vector2(rad, 0),
		center + Vector2(0, rad), center + Vector2(-rad, 0), center + Vector2(0, -rad)
	])
	draw_polyline(pts, Color(tint.r, tint.g, tint.b, tint.a * 0.38), 5.0, true)
	draw_polyline(pts, tint, 1.8, true)


func _draw_energy_ribbon(a: Vector2, b: Vector2, tint: Color, width: float, phase: float) -> void:
	draw_line(a, b, Color(tint.r, tint.g, tint.b, tint.a * 0.28), width * 2.2, true)
	draw_line(a, b, Color(tint.r, tint.g, tint.b, tint.a * 0.72), width * 0.9, true)
	draw_line(a, b, Color(1.0, 0.98, 0.86, tint.a * 0.92), maxf(1.5, width * 0.28), true)
	for k: int in range(3):
		var frac: float = fposmod(phase + float(k) / 3.0, 1.0)
		var bead: Vector2 = a.lerp(b, frac)
		_draw_soft_glow(bead, width * 1.45, Color(1.0, 0.95, 0.68, tint.a * 0.85))


func _draw_orbit_comet(center: Vector2, orbit_r: float, angle: float, dir_sign: float,
		size: float, evolved: bool) -> void:
	var tail_span: float = 0.72 if evolved else 0.56
	var steps: int = 8
	var prev: Vector2 = center + Vector2.from_angle(angle - dir_sign * tail_span) * orbit_r
	for s: int in range(1, steps + 1):
		var frac: float = float(s) / float(steps)
		var cur_ang: float = angle - dir_sign * tail_span * (1.0 - frac)
		var cur: Vector2 = center + Vector2.from_angle(cur_ang) * orbit_r
		var outer_w: float = lerpf(2.0, 14.0 if evolved else 10.0, frac)
		var col_out: Color = Color(1.0, lerpf(0.45, 0.82, frac), lerpf(0.12, 0.32, frac),
			frac * frac * (0.68 if evolved else 0.52))
		draw_line(prev, cur, col_out, outer_w, true)
		var col_in: Color = Color(1.0, 0.97, 0.78, frac * frac * 0.82)
		draw_line(prev, cur, col_in, outer_w * 0.32, true)
		prev = cur
	var head: Vector2 = center + Vector2.from_angle(angle) * orbit_r
	_draw_soft_glow(head, size * (0.95 if evolved else 0.78),
		Color(1.0, 0.74, 0.26, 0.62 if evolved else 0.48))
	_draw_ability(head, 1, size)


func _draw_crescent_slash(center: Vector2, rad: float, angle: float, span: float,
		tint: Color, fade: float) -> void:
	var steps: int = 18
	var start_a: float = angle - span * 0.5
	var prev: Vector2 = center + Vector2.from_angle(start_a) * rad
	for i: int in range(1, steps + 1):
		var frac: float = float(i) / float(steps)
		var cur: Vector2 = center + Vector2.from_angle(start_a + span * frac) * rad
		var bell: float = sin(frac * PI)
		draw_line(prev, cur, Color(tint.r, tint.g, tint.b, tint.a * fade * 0.45 * bell),
			(20.0 * fade + 4.0) * bell, true)
		draw_line(prev, cur, Color(1.0, 0.98, 0.94, tint.a * fade * 0.95 * bell),
			(5.5 * fade + 1.5) * bell, true)
		prev = cur


func _draw_moth_dash_lance(enemy: ShadowEnemy) -> void:
	var progress: float = 1.0 - enemy.cast_windup_left / maxf(0.05, enemy.cast_duration)
	var is_shield: bool = enemy.cast_kind == "shield_lance"
	var length_px: float = 260.0 if is_shield else 170.0
	var end: Vector2 = enemy.position + enemy.dash_dir * length_px
	var col: Color = Color(0.96, 0.14, 0.22, 0.96) if is_shield else Color(1.0, 0.45, 0.18, 0.92)
	draw_line(enemy.position, end, Color(col.r, col.g * 0.4, col.b * 0.5, 0.26), 18.0 if is_shield else 14.0, true)
	draw_line(enemy.position, enemy.position.lerp(end, progress), col, 6.5 if is_shield else 5.0, true)
	draw_line(enemy.position, enemy.position.lerp(end, progress),
		Color(1.0, 0.88, 0.72, 0.92), 2.2, true)
	var side: Vector2 = enemy.dash_dir.orthogonal() * (13.0 if is_shield else 10.0)
	for c_i: int in range(3 if is_shield else 2):
		var step_f: float = (0.32 + float(c_i) * 0.34) if is_shield else (0.45 + float(c_i) * 0.55)
		var tip: Vector2 = enemy.position.lerp(end, clampf(step_f, 0.0, 1.0))
		draw_polyline(PackedVector2Array([
			tip - enemy.dash_dir * 16.0 + side, tip, tip - enemy.dash_dir * 16.0 - side
		]), col, 3.0 if is_shield else 2.8, true)


func _draw_ability(pos: Vector2, frame: int, size: float) -> void:
	var frame_size: Vector2 = ABILITY_ART.get_size() / Vector2(4.0, 2.0)
	draw_texture_rect_region(ABILITY_ART, Rect2(pos - Vector2.ONE * size * 0.5,
		Vector2.ONE * size), Rect2(Vector2(frame % 4, floori(frame / 4.0)) * frame_size, frame_size))


func _orbit_radius(radius: float) -> float:
	return radius * (0.58 + sin(session.elapsed * 2.0) * 0.18) \
		if session.awakened.has("orbit") else radius * 0.55


func _outside_enemy(radius: float) -> ShadowEnemy:
	var result: ShadowEnemy
	var best: float = INF
	for enemy: ShadowEnemy in enemies:
		var distance: float = enemy.position.distance_squared_to(hero.position)
		if enemy.alive and distance > radius * radius and distance < best:
			best = distance
			result = enemy
	return result


func _damage_segment(origin: Vector2, end: Vector2, width: float, damage: float) -> void:
	for index: int in range(enemies.size() - 1, -1, -1):
		if index >= enemies.size():
			continue
		var enemy: ShadowEnemy = enemies[index]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.position, origin, end)
		if closest.distance_squared_to(enemy.position) < width * width:
			deal_damage(enemy, damage, "leyline")


func _tick_character_effects(delta: float) -> void:
	if _fog_left > 0.0:
		_fog_left = maxf(0.0, _fog_left - delta)
		_fog_tick -= delta
		if _fog_tick <= 0.0:
			_fog_tick += CONTENT.boss_fog_tick_seconds
			var radius: float = (1.0 - _fog_left / CONTENT.boss_fog_seconds) \
				* CONTENT.boss_fog_radius
			field.erode(_fog_center, radius)
			burst(_fog_center, radius, Color(0.5, 0.4, 0.75, 0.35))
			if _fog_has_lamp:
				field.erode(_fog_lamp_center, radius)
				burst(_fog_lamp_center, radius, Color(0.5, 0.4, 0.75, 0.35))
	if _dash_left > 0.0:
		var step: float = minf(delta, _dash_left)
		_dash_left = maxf(0.0, _dash_left - delta)
		hero.move_in_world(_beam_direction * CONTENT.dash_distance / CONTENT.dash_seconds * step)
		area_damage(hero.position, 60.0, 40.0 * step / CONTENT.dash_seconds, "dash")
		burst(hero.position, 28.0, Color(1.0, 0.82, 0.45, 0.5))
	if _beam_left > 0.0:
		_beam_left = maxf(0.0, _beam_left - delta)
		_beam_tick -= delta
		if _beam_tick <= 0.0:
			_beam_tick += 0.2
			var end: Vector2 = hero.position + _beam_direction * 520.0
			_damage_segment(hero.position, end, 36.0, 35.0 * session.brightness())
			burst(Vector2.ZERO, 0.0, Color(0.7, 0.9, 1.0),
				PackedVector2Array([hero.position, end]))
	if _meteors_left > 0:
		_meteor_tick -= delta
		while _meteor_tick <= 0.0 and _meteors_left > 0:
			_meteors_left -= 1
			_meteor_tick += CONTENT.ultimate_durations["xing_chuan"] / CONTENT.meteor_count
			var pos: Vector2 = hero.position + Vector2.from_angle(session.rng.randf_range(0, TAU)) \
				* session.rng.randf_range(40.0, 400.0)
			area_damage(pos, 80.0, CONTENT.meteor_damage * session.brightness(), "meteor")
			burst(Vector2.ZERO, 0.0, Color(0.7, 0.85, 1.0),
				PackedVector2Array([pos + Vector2(-100, -190), pos]))
			burst(pos, 65.0, Color(0.7, 0.85, 1.0))
