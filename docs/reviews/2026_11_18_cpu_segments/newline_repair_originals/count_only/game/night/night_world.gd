class_name NightWorld
extends Node2D

const CPU_PROBE: Script = preload("res://tools/cpu_segments.gd")
## 新版局内组合根：数据模型、地图、实体池和规则的协调器。

signal choices_requested
signal player_fell
signal dawn_reached
signal notice_posted(text: String)

const CONTENT: NightContent = preload("res://core/data/night_content.tres")
const ABILITY_ART: Texture2D = preload("res://assets/vfx/ability_icons.png")

var session: NightSession
var running: bool = false
var enemies: Array[ShadowEnemy] = []
var shots: Array[GlimmerShot] = []
var glimmers: Array[Glimmer] = []
var lamps: Array[StreetLamp] = []
var crystals: Array[Node2D] = []
var cooldowns: Dictionary[String, float] = {}
var summons: Array[Dictionary] = []
var boss: ShadowEnemy
var active_left: float = 0.0
var ultimate_left: float = 0.0
var eclipse_left: float = 0.0
var boss_max: float = 0.0
var boss_hp: float = 0.0
var boss_name: String = ""
var _spawn_left: float = 0.0
var _grid_left: float = 0.0
var _tide_left: float = 90.0
var _harvest_left: float = 6.0
var _invulnerable_left: float = 0.0
var _next_elite: float = 0.25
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
var _constellations: Dictionary[String, bool] = {}
var _fog_left: float = 0.0
var _fog_tick: float = 0.0
var _fog_center: Vector2 = Vector2.ZERO
var _fog_lamp_center: Vector2 = Vector2.ZERO
var _fog_has_lamp: bool = false

@onready var field: BloomField = $BloomField
@onready var trail: TrailRecorder = $TrailRecorder
@onready var hero: LanternHero = $LanternHero
@onready var _enemy_pool: ObjectPool = $EnemyPool
@onready var _shot_pool: ObjectPool = $ShotPool
@onready var _glimmer_pool: ObjectPool = $GlimmerPool
@onready var _burst_pool: ObjectPool = $BurstPool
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
	field.reset()
	trail.reset()
	hero.reset()
	hero.apply_character(str(session.character.id))
	hero.camera.enabled = true
	for lamp: StreetLamp in lamps:
		lamp.reset()
	_crystals.visible = field.cave
	cooldowns.clear()
	summons.clear()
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
	_constellations.clear()
	_fog_left = 0.0
	_fog_tick = 0.0
	_fog_center = Vector2.ZERO
	_fog_lamp_center = Vector2.ZERO
	_fog_has_lamp = false
	_shake = 0.0
	_spawn_left = 0.8
	_grid_left = 0.0
	_tide_left = 70.0 if session.depth >= 3 else CONTENT.tide_interval
	_harvest_left = 6.0
	_next_elite = 0.25
	_invulnerable_left = 2.0
	_tide_warned = false
	_early_worm_spawned = false
	visible = true
	running = true
	if session.depth >= 10:
		session.fuel *= 0.5


func stop() -> void:
	running = false
	if _enemy_pool != null:
		_enemy_pool.release_all()
		_shot_pool.release_all()
		_glimmer_pool.release_all()
		_burst_pool.release_all()
	enemies.clear()
	shots.clear()
	glimmers.clear()
	summons.clear()
	visible = false
	_impact_left = 0.0
	_fog_left = 0.0
	_fog_tick = 0.0
	_fog_has_lamp = false
	eclipse_left = 0.0
	if hero != null:
		hero.camera.offset = Vector2.ZERO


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
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__physics_process(delta)
	CPU_PROBE.finish(0, _cpu_started)


func _cpu_body__physics_process(delta: float) -> void:
	if not running or session == null or get_tree().paused:
		return
	if _impact_left > 0.0:
		_impact_left = maxf(0.0, _impact_left - delta)
		return
	active_left = maxf(0.0, active_left - delta)
	_flare_boost_left = maxf(0.0, _flare_boost_left - delta)
	ultimate_left = maxf(0.0, ultimate_left - delta)
	eclipse_left = maxf(0.0, eclipse_left - delta)
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	var radius: float = effective_radius()
	hero.step(delta, session.speed(), CONTENT.arena_size * 0.5 - 24.0, radius)
	field.view_center = hero.position
	field.light_position = hero.position
	field.light_radius = radius
	_scenery.light_position = hero.position
	_scenery.light_radius = radius
	trail.duration = session.trail_duration()
	trail.width_multiplier = 1.5 if str(session.character.id) == "tong_hu" else 1.0
	trail.track(hero.position, delta)
	session.advance_dawn(delta, field.ratio())
	var decay: float = CONTENT.fuel_decay * (1.0 - session.rank("oil") * 0.05)
	if session.depth >= 5:
		decay *= 1.3
	session.fuel = maxf(0.0, session.fuel - delta * decay)
	if field.is_flower(hero.position):
		var refill: float = CONTENT.flower_refill * (0.5 if session.depth >= 9 else 1.0)
		session.fuel = minf(session.max_fuel(), session.fuel + delta * refill)
		if session.rank("hearth") > 0:
			session.health = minf(session.max_health(), session.health + delta)
	_grid_left -= delta
	if _grid_left <= 0.0:
		_grid_left = 0.1
		_tick_field(radius)
	_tick_spawning(delta)
	_tick_enemies(delta, radius)
	if not running:
		return
	_tick_weapons(delta, radius)
	_tick_character_effects(delta)
	_tick_shots(delta)
	_tick_glimmers(delta, radius)
	_tick_events(delta)
	_shake = maxf(0.0, _shake - delta * 3.0)
	hero.camera.offset = Vector2(sin(session.elapsed * 73.0), cos(session.elapsed * 57.0)) \
		* _shake * _shake * 7.0 * Settings.screen_shake_scale
	queue_redraw()
	if session.pending_levels > 0:
		if get_parent() == get_tree().root:
			session.apply_choice(session.choices()[0])
		else:
			running = false
			choices_requested.emit()
	elif session.dawn >= 1.0:
		running = false
		dawn_reached.emit()


func _tick_field(radius: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_field(radius)
	CPU_PROBE.finish(1, _cpu_started)


func _cpu_body__tick_field(radius: float) -> void:
	field.tick(0.1)
	var rate: float = session.bloom_speed() * 0.1
	if ultimate_left > 0.0 and str(session.character.id) == "ah_ying":
		rate = 1.0
	field.illuminate(hero.position, radius, rate)
	for lamp: StreetLamp in lamps:
		if lamp.tick(0.1, hero.position):
			session.fuel = minf(session.max_fuel(), session.fuel + 30.0)
			field.illuminate(lamp.position, 160.0, 4.0)
			burst(lamp.position, 160.0, Color(1, 0.8, 0.4))
			notice_posted.emit("街灯亮起 · 灯火 +30")
		if lamp.lit:
			field.illuminate(lamp.position, 120.0, 0.06)
	_check_constellations()
	if field.cave:
		for crystal: Node2D in crystals:
			if crystal.position.distance_squared_to(hero.position) < radius * radius:
				for step: int in range(6):
					field.illuminate(crystal.position + Vector2.RIGHT * step * 48.0, 38.0, 0.25)
	for summon: Dictionary in summons:
		field.illuminate(summon.position, float(summon.get("radius", 95.0)), 0.1)


func _tick_spawning(delta: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_spawning(delta)
	CPU_PROBE.finish(2, _cpu_started)


func _cpu_body__tick_spawning(delta: float) -> void:
	_spawn_left -= delta
	if _spawn_left <= 0.0:
		_spawn_left = lerpf(CONTENT.spawn_interval, 0.18, session.dawn)
		if boss != null and boss.alive:
			_spawn_left *= 2.0
		var count: int = 1 + floori(session.dawn * 3.0)
		for i: int in range(count):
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
			var enemy_type: int = session.rng.randi_range(0, choice_limit)
			if early_worm and (not _early_worm_spawned or enemy_type > max_type):
				enemy_type = 3
			var spawned: ShadowEnemy = spawn_enemy(enemy_type)
			if early_worm and spawned != null and enemy_type == 3:
				_early_worm_spawned = true
	if session.dawn >= _next_elite and _next_elite < 0.8:
		var elite_index: int = 5 if _next_elite < 0.4 else (8 if _next_elite < 0.7 else 9)
		spawn_enemy(elite_index)
		if session.depth >= 4:
			spawn_enemy(5)
		_next_elite += 0.25
		notice_posted.emit("暗夜加深 · " + str(CONTENT.enemies[elite_index].name) + "现身")
	var boss_gate: float = 0.4 if session.long_night and session.bosses_defeated == 0 else 0.8
	if session.dawn >= boss_gate and not session.boss_spawned:
		session.boss_spawned = true
		boss = spawn_enemy(7 if field.cave else 6, true)
		if boss != null:
			boss_max = boss.maximum_hp
			boss_hp = boss.hp
			boss_name = str(boss.data.name)
			notice_posted.emit(boss_name + " · 圈光可造成额外伤害")
			AudioManager.play_sfx(&"boss_alert", 0.0)


func spawn_enemy(index: int, required: bool = false) -> ShadowEnemy:
	if enemies.size() >= CONTENT.max_enemies:
		if not required:
			return null
		_remove_enemy(enemies[0])
	var enemy: ShadowEnemy = _enemy_pool.acquire() as ShadowEnemy
	if enemy == null:
		return null
	var angle: float = session.rng.randf_range(0.0, TAU)
	var pos: Vector2 = hero.position + Vector2.from_angle(angle) * 560.0
	pos = pos.clamp(Vector2.ONE * -990.0, Vector2.ONE * 990.0)
	var multiplier: float = 1.0 + session.dawn * 0.6 + (session.depth - 1) * 0.12
	enemy.setup(CONTENT.enemies[index], pos, multiplier)
	if not _place_enemy(enemy, pos):
		_enemy_pool.release(enemy)
		return null
	enemies.append(enemy)
	return enemy


func _place_enemy(enemy: ShadowEnemy, desired: Vector2) -> bool:
	for attempt: int in range(65):
		var candidate: Vector2 = desired
		if attempt > 0:
			var ring: int = floori(float(attempt - 1) / 16.0) + 1
			candidate += Vector2.from_angle(float(attempt - 1) * TAU / 16.0) * ring * 45.0
		candidate = candidate.clamp(Vector2.ONE * -990.0, Vector2.ONE * 990.0)
		if enemy.mover.is_clear_at(to_global(candidate)):
			enemy.position = candidate
			enemy.mover.force_update_transform()
			return true
	return false


func _tick_enemies(delta: float, radius: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_enemies(delta, radius)
	CPU_PROBE.finish(3, _cpu_started)


func _cpu_body__tick_enemies(delta: float, radius: float) -> void:
	for i: int in range(enemies.size() - 1, -1, -1):
		var enemy: ShadowEnemy = enemies[i]
		if not enemy.alive:
			continue
		var distance: float = enemy.position.distance_to(hero.position)
		var lit: bool = distance <= radius
		var target: Vector2 = hero.position
		var kind: String = str(enemy.data.id)
		if not field.is_flower(enemy.position):
			enemy.slow_factor = 1.0
		if kind == "scissors" and enemy.behavior_left <= 0.0:
			enemy.behavior_left = 0.7
			if trail.cut_near(enemy.position, 36.0):
				burst(enemy.position, 36.0, Color(0.9, 0.5, 0.7))
		if kind == "worm":
			if enemy.behavior_left <= 0.0:
				enemy.destination = field.nearest_flower(enemy.position)
				if field.is_flower(enemy.position):
					field.erode(enemy.position, 28.0)
				enemy.behavior_left = 1.0
			target = enemy.destination
		elif enemy.is_boss():
			_tick_boss_cast(enemy, delta)
		enemy.tick(delta, target, lit, field.is_flower(enemy.position))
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
		if field.cave and enemy.behavior_left <= 0.0 and not enemy.is_boss():
			enemy.behavior_left = 0.6
			for crystal: Node2D in crystals:
				if crystal.position.distance_to(hero.position) < radius \
					and absf(enemy.position.y - crystal.position.y) < 30.0 \
					and enemy.position.x >= crystal.position.x \
					and enemy.position.x < crystal.position.x + 288.0:
					deal_damage(enemy, 20.0 * session.brightness())
		if not enemy.alive:
			continue
		if distance < (50.0 if enemy.is_boss() else 25.0) and enemy.attack_left <= 0.0:
			enemy.attack_left = 0.8
			if kind == "moth":
				session.fuel = maxf(0.0, session.fuel - 6.0)
				_kill_enemy(enemy)
			elif _invulnerable_left <= 0.0:
				session.health = maxf(0.0, session.health - float(enemy.data.damage))
				_invulnerable_left = 0.7
				hero.hurt_feedback()
				_shake = 0.55
				AudioManager.play_sfx(&"hit", 0.0)
				if session.health <= 0.0:
					running = false
					player_fell.emit()
					return
		if enemy == boss:
			boss_hp = enemy.hp


func _tick_boss_cast(enemy: ShadowEnemy, delta: float) -> void:
	if not running or get_tree().paused or not enemy.alive:
		return
	if enemy.boss_windup_left > 0.0:
		enemy.boss_windup_left = maxf(0.0, enemy.boss_windup_left - delta)
		if enemy.boss_windup_left <= 0.0:
			_resolve_boss_cast(enemy)
	elif enemy.behavior_left <= 0.0:
		_begin_boss_cast(enemy)


func _begin_boss_cast(enemy: ShadowEnemy) -> void:
	enemy.behavior_left = CONTENT.boss_cycle_seconds
	enemy.boss_windup_left = CONTENT.boss_windup_seconds
	enemy.boss_target = hero.position
	enemy.boss_has_secondary = false
	enemy.boss_phase = 1
	if enemy.hp < enemy.maximum_hp * CONTENT.boss_second_phase_ratio:
		enemy.boss_phase = 2
	if session.depth >= CONTENT.boss_third_phase_depth \
			and enemy.hp < enemy.maximum_hp * CONTENT.boss_third_phase_ratio:
		enemy.boss_phase = 3
	var phase_label: String = "三阶段 · " if enemy.boss_phase == 3 else ""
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
		notice_posted.emit(phase_label + "夜魇即将闭眼 · 回到花地，避开包围标记")
	queue_redraw()


func _resolve_boss_cast(enemy: ShadowEnemy) -> void:
	if str(enemy.data.id) == "eye":
		eclipse_left = CONTENT.boss_eclipse_seconds
	else:
		_fog_left = CONTENT.boss_fog_seconds
		_fog_tick = 0.0
		_fog_center = enemy.boss_target
		_fog_has_lamp = enemy.boss_has_secondary
		_fog_lamp_center = enemy.boss_secondary_target
	if enemy.boss_phase >= 2:
		for index: int in range(CONTENT.boss_ring_count):
			var worm_slot: bool = str(enemy.data.id) == "eye" and enemy.boss_phase == 3 \
				and index < CONTENT.boss_third_phase_worms
			var ring_enemy: ShadowEnemy = spawn_enemy(3 if worm_slot else 0)
			if ring_enemy != null:
				_place_enemy(ring_enemy, enemy.boss_target + Vector2.from_angle(
					index * TAU / CONTENT.boss_ring_count) * CONTENT.boss_ring_radius)
	burst(enemy.position, 150.0, Color(0.7, 0.45, 1.0))
	queue_redraw()


func _tick_weapons(delta: float, radius: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_weapons(delta, radius)
	CPU_PROBE.finish(4, _cpu_started)


func _cpu_body__tick_weapons(delta: float, radius: float) -> void:
	for id: String in session.arts:
		cooldowns[id] = cooldowns.get(id, 0.0) - delta
		if cooldowns[id] > 0.0:
			continue
		var art: Dictionary = CONTENT.find_entry(CONTENT.arts, id)
		var rank: int = session.arts[id]
		var evolved: bool = session.awakened.has(id)
		var damage: float = session.weapon_power(art, rank, evolved)
		if ultimate_left > 0.0 and str(session.character.id) == "ah_ying":
			damage *= CONTENT.sun_brightness_multiplier
		if str(session.character.id) == "hua_ling" and field.is_flower(hero.position):
			damage *= 1.15
		cooldowns[id] = session.weapon_cooldown(art, evolved)
		var target: ShadowEnemy = nearest_enemy(hero.position, radius)
		match id:
			"pulse":
				var hit_count: int = area_damage(hero.position, radius, damage)
				burst(hero.position, radius, Color(1, 0.83, 0.5, 0.7))
				if evolved:
					burst(hero.position, radius * 0.75, Color(1, 0.94, 0.72))
					if hit_count >= CONTENT.bell_refill_hits:
						session.fuel = minf(session.max_fuel(), session.fuel + CONTENT.bell_refill_fuel)
			"orbit":
				var orbit_radius: float = _orbit_radius(radius)
				var count: int = CONTENT.sunwheel_count if evolved else 2 + rank
				for index: int in range(count):
					var angle: float = session.elapsed * 2.5 + TAU * index / float(count)
					area_damage(hero.position + Vector2.from_angle(angle) * orbit_radius, 35.0, damage)
			"thorn":
				for index: int in range(enemies.size() - 1, -1, -1):
					var enemy: ShadowEnemy = enemies[index]
					if field.is_flower(enemy.position):
						enemy.slow_factor = 0.5 if evolved else 1.0
						burst(enemy.position, 22.0, Color(0.72, 0.95, 0.61))
						deal_damage(enemy, enemy.maximum_hp * 4.0 if evolved \
							and str(enemy.data.id) == "worm" else damage)
			"prism":
				var origin: Vector2 = hero.position
				var struck: Array[ShadowEnemy] = []
				for index: int in range(rank + (5 if evolved else 2)):
					var next: ShadowEnemy = nearest_enemy(origin, radius, struck)
					if next == null:
						break
					struck.append(next)
					var end: Vector2 = next.position
					var tint: Color = Color.from_hsv(fmod(index * 0.16, 1.0), 0.45, 1.0) \
						if evolved else Color(0.7, 0.9, 1.0)
					burst(Vector2.ZERO, 0.0, tint, PackedVector2Array([origin, end]))
					deal_damage(next, damage * 1.5)
					origin = end + Vector2(20, 0)
			"lantern":
				if summons.size() < 8:
					summons.append({"position": hero.position, "left": 8.0 + rank,
						"damage": damage, "pulse": 0.0, "linked": evolved, "radius": 95.0})
			"dandelion":
				for index: int in range(1 + floori(rank / 2.0)):
					var angle: float = session.rng.randf_range(0.0, TAU)
					var dir: Vector2 = Vector2.from_angle(angle)
					if evolved:
						var outside: ShadowEnemy = _outside_enemy(radius)
						if outside != null:
							dir = hero.position.direction_to(outside.position)
					fire(hero.position, dir, damage, float(art.speed), id)
			"star":
				if evolved:
					for index: int in range(4):
						fire(hero.position, Vector2.from_angle(index * PI * 0.5),
							damage, float(art.speed), id)
				elif target != null:
					fire(hero.position, hero.position.direction_to(target.position),
						damage, float(art.speed), id)
			_:
				if target != null:
					for index: int in range(1 + floori(rank / 2.0)):
						var dir: Vector2 = hero.position.direction_to(target.position)
						fire(hero.position, dir.rotated((index - floori(rank / 4.0)) * 0.18),
							damage, float(art.speed), id)
	for index: int in range(summons.size() - 1, -1, -1):
		summons[index].left -= delta
		summons[index].pulse -= delta
		if float(summons[index].pulse) <= 0.0:
			summons[index].pulse = 1.0
			area_damage(summons[index].position, 120.0, float(summons[index].damage))
			burst(summons[index].position, 75.0, Color(1.0, 0.79, 0.38, 0.6))
			if bool(summons[index].get("linked", false)) and index > 0:
				_damage_segment(summons[index - 1].position, summons[index].position,
					18.0, float(summons[index].damage))
			if bool(summons[index].get("tower", false)):
				var target: ShadowEnemy = nearest_enemy(summons[index].position, 420.0)
				if target != null:
					fire(summons[index].position,
						(summons[index].position as Vector2).direction_to(target.position),
						float(summons[index].damage), 470.0, "firefly")
		if float(summons[index].left) <= 0.0:
			summons.remove_at(index)


func fire(pos: Vector2, dir: Vector2, damage: float, speed: float, kind: String) -> void:
	var shot: GlimmerShot = _shot_pool.acquire() as GlimmerShot
	if shot != null:
		shot.setup(pos, dir, damage, speed, kind)
		shot.evolved = session.awakened.has(kind)
		shots.append(shot)


func _tick_shots(delta: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_shots(delta)
	CPU_PROBE.finish(6, _cpu_started)


func _cpu_body__tick_shots(delta: float) -> void:
	for index: int in range(shots.size() - 1, -1, -1):
		var shot: GlimmerShot = shots[index]
		if shot.kind == "firefly":
			var target: ShadowEnemy = nearest_enemy(shot.position, 500.0)
			if target != null:
				shot.direction = shot.direction.slerp(shot.position.direction_to(target.position),
					minf(1.0, delta * 6.0)).normalized()
		shot.tick(delta, hero.position)
		var _cpu_span_27: int = CPU_PROBE.begin()
		for n: int in range(enemies.size() - 1, -1, -1):
			var enemy: ShadowEnemy = enemies[n]
			if enemy.alive and not shot.hits.has(enemy.get_instance_id()) \
				and shot.position.distance_squared_to(enemy.position) < 900.0:
				shot.hits[enemy.get_instance_id()] = true
				deal_damage(enemy, shot.damage, shot.kind)
				if shot.kind != "star":
					shot.life = 0.0
					break
		CPU_PROBE.finish(27, _cpu_span_27)
		if shot.life <= 0.0:
			if shot.kind == "dandelion":
				var bloom_radius: float = 150.0 if shot.evolved else 75.0
				field.illuminate(shot.position, bloom_radius, 4.0)
				area_damage(shot.position, bloom_radius, shot.damage)
				burst(shot.position, bloom_radius, Color(0.55, 1, 0.8))
			shots.remove_at(index)
			_shot_pool.release(shot)


func _tick_glimmers(delta: float, radius: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_glimmers(delta, radius)
	CPU_PROBE.finish(7, _cpu_started)


func _cpu_body__tick_glimmers(delta: float, radius: float) -> void:
	for index: int in range(glimmers.size() - 1, -1, -1):
		var glimmer: Glimmer = glimmers[index]
		if glimmer.tick(delta, hero.position, radius):
			session.add_xp(glimmer.xp_value)
			var fuel: float = 1.5 if str(session.character.id) == "ah_ying" else 1.0
			session.fuel = minf(session.max_fuel(), session.fuel + fuel)
			glimmers.remove_at(index)
			_glimmer_pool.release(glimmer)


func _tick_events(delta: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_events(delta)
	CPU_PROBE.finish(8, _cpu_started)


func _cpu_body__tick_events(delta: float) -> void:
	_tide_left -= delta
	if _tide_left <= 3.0 and not _tide_warned:
		_tide_warned = true
		notice_posted.emit("暗潮将至 · 花地边缘正在颤动")
	if _tide_left <= 0.0:
		_tide_left = 70.0 if session.depth >= 3 else CONTENT.tide_interval
		_tide_warned = false
		field.erode_edges()
		burst(hero.position, 450.0, Color(0.6, 0.4, 0.85))
	_harvest_left -= delta
	if _harvest_left <= 0.0:
		_harvest_left = 6.0
		var amount: int = mini(30, floori(field.flower_count / 100.0))
		if amount > 0:
			session.add_xp(amount)


func nearest_enemy(pos: Vector2, radius: float,
		excluded: Array[ShadowEnemy] = []) -> ShadowEnemy:
	var _cpu_started: int = CPU_PROBE.begin()
	var _cpu_result: ShadowEnemy = _cpu_body_nearest_enemy(pos, radius, excluded)
	CPU_PROBE.finish(9, _cpu_started)
	return _cpu_result


func _cpu_body_nearest_enemy(pos: Vector2, radius: float,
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


func area_damage(pos: Vector2, radius: float, amount: float) -> int:
	var _cpu_started: int = CPU_PROBE.begin()
	var _cpu_result: int = _cpu_body_area_damage(pos, radius, amount)
	CPU_PROBE.finish(10, _cpu_started)
	return _cpu_result


func _cpu_body_area_damage(pos: Vector2, radius: float, amount: float) -> int:
	var hits: int = 0
	for index: int in range(enemies.size() - 1, -1, -1):
		var enemy: ShadowEnemy = enemies[index]
		if enemy.position.distance_squared_to(pos) <= radius * radius:
			hits += 1
			deal_damage(enemy, amount)
	return hits


func deal_damage(enemy: ShadowEnemy, amount: float, source: String = "") -> void:
	if not enemy.alive:
		return
	var distance: float = enemy.position.distance_to(hero.position)
	if str(enemy.data.id) == "shield" and distance > effective_radius() * 0.5:
		return
	var multiplier: float = 0.5 if distance > effective_radius() else 1.0
	if distance <= effective_radius() * 0.5:
		multiplier *= 1.45 if str(session.character.id) == "xing_chuan" else 1.25
	if field.is_flower(enemy.position):
		multiplier *= 1.15
	if enemy.hit(amount * multiplier, hero.position):
		_kill_enemy(enemy, source)


func _kill_enemy(enemy: ShadowEnemy, source: String = "") -> void:
	var pos: Vector2 = enemy.position
	var was_boss: bool = enemy.is_boss()
	var kind: String = str(enemy.data.id)
	var xp: int = int(enemy.data.xp)
	if source == "firefly" and session.awakened.has("firefly"):
		xp += 2
	var dissolve: BloomBurst = _burst_pool.acquire() as BloomBurst
	if dissolve != null:
		dissolve.setup(pos, 26.0, Color(1.0, 0.86, 0.58), _burst_pool,
			PackedVector2Array(), "dissolve")
	session.kills += 1
	_remove_enemy(enemy)
	var glimmer: Glimmer = _glimmer_pool.acquire() as Glimmer
	if glimmer != null:
		glimmer.setup(pos, xp)
		glimmers.append(glimmer)
	else:
		session.add_xp(xp)
	if kind in ["elite", "shield", "scissors"]:
		session.add_xp(NightSession.xp_required(session.level))
		session.health = minf(session.max_health(), session.health + 20.0)
		notice_posted.emit("宝箱开启 · 获得一次升级")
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
		if session.boss_defeated:
			session.dawn = maxf(session.dawn, 0.96)
		_shake = 1.0
		notice_posted.emit("夜魇散去 · 黎明将至" if session.boss_defeated else "长夜过半 · 继续守灯")
		burst(pos, 300.0, Color(1, 0.85, 0.6))


func _remove_enemy(enemy: ShadowEnemy) -> void:
	enemies.erase(enemy)
	_enemy_pool.release(enemy)


func burst(pos: Vector2, radius: float, color: Color,
		polygon: PackedVector2Array = PackedVector2Array()) -> void:
	var effect: BloomBurst = _burst_pool.acquire() as BloomBurst
	if effect != null:
		effect.setup(pos, radius, color, _burst_pool, polygon)


func _on_loop_closed(polygon: PackedVector2Array) -> void:
	if session == null or not running:
		return
	var added: int = field.fill_polygon(polygon)
	session.loops += 1
	session.fuel = minf(session.max_fuel(), session.fuel + CONTENT.loop_fuel)
	session.charge = minf(CONTENT.ultimate_charge, session.charge + 20.0)
	var hits: int = 0
	for index: int in range(enemies.size() - 1, -1, -1):
		var enemy: ShadowEnemy = enemies[index]
		if Geometry2D.is_point_in_polygon(enemy.position, polygon):
			hits += 1
			var damage: float = (CONTENT.loop_damage + 4.0 * session.level) * session.brightness()
			deal_damage(enemy, damage * (3.0 if enemy.is_boss() else 1.0))
	burst(Vector2.ZERO, 0.0, Color(1, 0.88, 0.55), polygon)
	_shake = 0.5
	_impact_left = maxf(_impact_left, 0.06)
	AudioManager.play_sfx(&"level_up", 0.0)
	notice_posted.emit("圈光！  花开 +%d · 净化 %d" % [added, hits])


func _on_flowers_opened(count: int) -> void:
	if session != null and ultimate_left <= 0.0:
		session.charge = minf(CONTENT.ultimate_charge, session.charge \
			+ count * (1.0 + session.building("observatory") * 0.03))


func use_active() -> void:
	if session == null or not running or active_left > 0.0:
		return
	var id: String = str(session.character.id)
	var cost: float = CONTENT.active_costs[id]
	if session.fuel < cost:
		return
	session.fuel -= cost
	active_left = CONTENT.active_cooldowns[id]
	hero.cast_feedback()
	var radius: float = effective_radius()
	match str(session.character.id):
		"hua_ling":
			for i: int in range(1, 4):
				var pos: Vector2 = hero.position + hero.facing * i * 85.0
				field.illuminate(pos, 85.0, 4.0)
				area_damage(pos, 85.0, 40.0 * session.brightness())
				burst(pos, 85.0, Color(0.8, 1, 0.65))
				for enemy: ShadowEnemy in enemies:
					if enemy.position.distance_squared_to(pos) <= 7225.0:
						enemy.root_left = CONTENT.seed_root_seconds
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
			area_damage(hero.position, radius, 40.0 * session.brightness())
			burst(hero.position, radius, Color(1, 0.8, 0.35))
	_shake = 0.5
	AudioManager.play_sfx(&"flare", 0.0)


func use_ultimate() -> void:
	if not running or session.charge < CONTENT.ultimate_charge:
		return
	session.charge = 0.0
	ultimate_left = CONTENT.ultimate_durations[str(session.character.id)]
	hero.cast_feedback()
	match str(session.character.id):
		"hua_ling":
			for index: int in range(enemies.size() - 1, -1, -1):
				if field.is_flower(enemies[index].position):
					deal_damage(enemies[index], 180.0 * session.brightness())
			field.expand_flowers(2)
		"tong_hu":
			summons.append({"position": hero.position, "left": 15.0,
				"damage": 100.0 * session.brightness(), "pulse": 0.0,
				"radius": 180.0, "tower": true})
		"xing_chuan":
			_meteors_left = CONTENT.meteor_count
			_meteor_tick = 0.0
		_:
			area_damage(hero.position, 320.0, 100.0 * session.brightness())
	burst(hero.position, 350.0, Color(1, 0.9, 0.65))
	_shake = 0.8
	AudioManager.play_sfx(&"flare", 0.0)
	notice_posted.emit(str(session.character.ultimate))


func revive() -> bool:
	if session == null or session.revives >= 1 or session.settled:
		return false
	session.revives += 1
	session.health = session.max_health()
	session.fuel = session.max_fuel()
	_invulnerable_left = 3.0
	field.illuminate(hero.position, 230.0, 4.0)
	area_damage(hero.position, 230.0, 150.0)
	running = true
	return true


func _draw() -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__draw()
	CPU_PROBE.finish(11, _cpu_started)


func _cpu_body__draw() -> void:
	if session == null:
		return
	for enemy: ShadowEnemy in enemies:
		if enemy.alive and enemy.boss_windup_left > 0.0:
			_draw_boss_warning(enemy)
	if session.arts.has("orbit"):
		var count: int = CONTENT.sunwheel_count if session.awakened.has("orbit") \
			else 2 + session.arts["orbit"]
		for index: int in range(count):
			var angle: float = session.elapsed * 2.5 + TAU * index / float(count)
			var pos: Vector2 = hero.position + Vector2.from_angle(angle) * _orbit_radius(effective_radius())
			draw_circle(pos, 10.0, Color(1, 0.65, 0.25, 0.3))
			_draw_ability(pos, 0, 32.0)
	for index: int in range(summons.size()):
		var summon: Dictionary = summons[index]
		draw_circle(summon.position, 30.0, Color(1, 0.75, 0.35, 0.08))
		_draw_ability(summon.position + Vector2(0, -12.0 + sin(session.elapsed * 3.0)),
			6, 90.0 if bool(summon.get("tower", false)) else 48.0)
		if bool(summon.get("linked", false)) and index > 0:
			draw_line(summons[index - 1].position, summon.position, Color(1, 0.82, 0.4, 0.6), 3.0, true)
	if field.cave:
		for crystal: Node2D in crystals:
			if crystal.position.distance_to(hero.position) < effective_radius():
				draw_line(crystal.position, crystal.position + Vector2.RIGHT * 288.0,
					Color(0.55, 0.85, 1.0, 0.4), 8.0, true)


func _draw_boss_warning(enemy: ShadowEnemy) -> void:
	var progress: float = 1.0 - enemy.boss_windup_left / CONTENT.boss_windup_seconds
	if str(enemy.data.id) == "witch":
		_draw_warning_circle(enemy.boss_target, CONTENT.boss_fog_radius, progress,
			Color(0.83, 0.65, 1.0))
		if enemy.boss_has_secondary:
			_draw_warning_circle(enemy.boss_secondary_target, CONTENT.boss_fog_radius,
				progress, Color(0.83, 0.65, 1.0))
	else:
		_draw_warning_circle(enemy.position, float(enemy.data.size) * 0.65,
			progress, Color(1.0, 0.78, 0.34))
	if enemy.boss_phase >= 2:
		for index: int in range(CONTENT.boss_ring_count):
			var point: Vector2 = enemy.boss_target + Vector2.from_angle(
				index * TAU / CONTENT.boss_ring_count) * CONTENT.boss_ring_radius
			var worm_slot: bool = str(enemy.data.id) == "eye" and enemy.boss_phase == 3 \
				and index < CONTENT.boss_third_phase_worms
			_draw_warning_circle(point, 24.0, progress,
				Color(0.78, 1.0, 0.48) if worm_slot else Color(1.0, 0.78, 0.34))


func _draw_warning_circle(center: Vector2, radius: float, progress: float, tint: Color) -> void:
	# Steady outlines remain readable with reduced flashing; they never deal damage.
	draw_circle(center, radius, Color(tint, 0.07))
	draw_arc(center, radius, 0.0, TAU, 64, Color(tint, 0.25), 9.0, true)
	draw_arc(center, radius, 0.0, TAU, 64, Color(tint, 0.8), 2.0, true)
	draw_arc(center, radius + 5.0, -PI * 0.5, -PI * 0.5 + TAU * progress,
		64, tint, 3.0, true)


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
		var enemy: ShadowEnemy = enemies[index]
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.position, origin, end)
		if closest.distance_squared_to(enemy.position) < width * width:
			deal_damage(enemy, damage)


func _tick_character_effects(delta: float) -> void:
	var _cpu_started: int = CPU_PROBE.begin()
	_cpu_body__tick_character_effects(delta)
	CPU_PROBE.finish(5, _cpu_started)


func _cpu_body__tick_character_effects(delta: float) -> void:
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
		area_damage(hero.position, 60.0, 40.0 * step / CONTENT.dash_seconds)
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
			for i: int in range(9):
				field.illuminate(hero.position.lerp(end, i / 8.0), 45.0, 4.0)
	if _meteors_left > 0:
		_meteor_tick -= delta
		while _meteor_tick <= 0.0 and _meteors_left > 0:
			_meteors_left -= 1
			_meteor_tick += CONTENT.ultimate_durations["xing_chuan"] / CONTENT.meteor_count
			var pos: Vector2 = hero.position + Vector2.from_angle(session.rng.randf_range(0, TAU)) \
				* session.rng.randf_range(40.0, 400.0)
			area_damage(pos, 80.0, CONTENT.meteor_damage * session.brightness())
			field.illuminate(pos, 65.0, 4.0)
			burst(Vector2.ZERO, 0.0, Color(0.7, 0.85, 1.0),
				PackedVector2Array([pos + Vector2(-100, -190), pos]))
			burst(pos, 65.0, Color(0.7, 0.85, 1.0))


func _check_constellations() -> void:
	for a: int in range(lamps.size() - 2):
		if not lamps[a].lit:
			continue
		for b: int in range(a + 1, lamps.size() - 1):
			if not lamps[b].lit:
				continue
			for c: int in range(b + 1, lamps.size()):
				var key: String = "%d_%d_%d" % [a, b, c]
				if not lamps[c].lit or _constellations.has(key):
					continue
				var triangle: PackedVector2Array = PackedVector2Array([
					lamps[a].position, lamps[b].position, lamps[c].position])
				if field.polygon_flower_fraction(triangle) >= CONTENT.constellation_fraction:
					_constellations[key] = true
					field.fill_polygon(triangle)
					triangle.append(triangle[0])
					burst(Vector2.ZERO, 0.0, Color(1.0, 0.88, 0.55), triangle)
					notice_posted.emit("星座点亮 · 三盏街灯之间开满鲜花")
