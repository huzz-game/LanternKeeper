class_name NightWorld
extends Node2D
## 新版局内组合根：数据模型、地图、实体池和规则的协调器。

signal choices_requested
signal player_fell
signal dawn_reached
signal notice_posted(text: String)

const CONTENT: NightContent = preload("res://core/data/night_content.tres")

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
var _hint_left: float = 30.0
var _tide_warned: bool = false
var _shake: float = 0.0

@onready var field: BloomField = $BloomField
@onready var trail: TrailRecorder = $TrailRecorder
@onready var hero: LanternHero = $LanternHero
@onready var _enemy_pool: ObjectPool = $EnemyPool
@onready var _shot_pool: ObjectPool = $ShotPool
@onready var _glimmer_pool: ObjectPool = $GlimmerPool
@onready var _burst_pool: ObjectPool = $BurstPool
@onready var _lamps_root: Node2D = $Lamps
@onready var _crystals: Node2D = $Crystals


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
	_spawn_left = 0.8
	_grid_left = 0.0
	_tide_left = 70.0 if session.depth >= 3 else CONTENT.tide_interval
	_harvest_left = 6.0
	_next_elite = 0.25
	_hint_left = 30.0
	_invulnerable_left = 2.0
	_tide_warned = false
	visible = true
	running = true
	if session.depth >= 10:
		session.fuel *= 0.5
	notice_posted.emit("WASD / 左摇杆移动 · 走过的地方会开花")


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


func effective_radius() -> float:
	if session == null:
		return CONTENT.light_radius
	var mult: float = 1.6 if ultimate_left > 0.0 and str(session.character.id) == "ah_ying" else 1.0
	if eclipse_left > 0.0:
		mult *= 0.5
	for enemy: ShadowEnemy in enemies:
		if enemy.alive and str(enemy.data.id) == "elite" \
			and enemy.position.distance_squared_to(hero.position) < 14400.0:
			mult *= 0.6
			break
	return session.radius() * mult


func _physics_process(delta: float) -> void:
	if not running or session == null:
		return
	active_left = maxf(0.0, active_left - delta)
	ultimate_left = maxf(0.0, ultimate_left - delta)
	eclipse_left = maxf(0.0, eclipse_left - delta)
	_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
	var radius: float = effective_radius()
	hero.step(delta, session.speed(), CONTENT.arena_size * 0.5 - 24.0, radius)
	field.view_center = hero.position
	trail.duration = session.trail_duration()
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
	_tick_shots(delta)
	_tick_glimmers(delta, radius)
	_tick_events(delta)
	_shake = maxf(0.0, _shake - delta * 3.0)
	hero.camera.offset = Vector2(sin(session.elapsed * 73.0), cos(session.elapsed * 57.0)) \
		* _shake * 7.0 * Settings.screen_shake_scale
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
	if field.cave:
		for crystal: Node2D in crystals:
			if crystal.position.distance_squared_to(hero.position) < radius * radius:
				for step: int in range(6):
					field.illuminate(crystal.position + Vector2.RIGHT * step * 48.0, 38.0, 0.25)
	for summon: Dictionary in summons:
		field.illuminate(summon.position, 95.0, 0.1)


func _tick_spawning(delta: float) -> void:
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
			spawn_enemy(session.rng.randi_range(0, max_type))
	if session.dawn >= _next_elite and _next_elite < 0.8:
		spawn_enemy(5)
		if session.depth >= 4:
			spawn_enemy(5)
		_next_elite += 0.25
		session.add_xp(NightSession.xp_required(session.level))
		notice_posted.emit("暗夜加深 · 熄灯精现身")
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
	enemies.append(enemy)
	return enemy


func _tick_enemies(delta: float, radius: float) -> void:
	for i: int in range(enemies.size() - 1, -1, -1):
		var enemy: ShadowEnemy = enemies[i]
		if not enemy.alive:
			continue
		var distance: float = enemy.position.distance_to(hero.position)
		var lit: bool = distance <= radius
		var target: Vector2 = hero.position
		var kind: String = str(enemy.data.id)
		if kind == "worm":
			if enemy.behavior_left <= 0.0:
				enemy.destination = field.nearest_flower(enemy.position)
				if field.is_flower(enemy.position):
					field.erode(enemy.position, 28.0)
				enemy.behavior_left = 1.0
			target = enemy.destination
		elif enemy.is_boss() and enemy.behavior_left <= 0.0:
			enemy.behavior_left = 6.0
			burst(enemy.position, 150.0, Color(0.7, 0.45, 1.0))
			if kind == "eye":
				eclipse_left = 2.0
				notice_posted.emit("夜魇闭眼 · 回到花地守住灯火")
			else:
				field.erode(hero.position, 160.0)
				notice_posted.emit("迷雾侵蚀 · 点亮街灯")
			if enemy.hp < enemy.maximum_hp * 0.5:
				for n: int in range(6):
					spawn_enemy(0)
		enemy.tick(delta, target, lit, field.is_flower(enemy.position))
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


func _tick_weapons(delta: float, radius: float) -> void:
	for id: String in session.arts:
		cooldowns[id] = cooldowns.get(id, 0.0) - delta
		if cooldowns[id] > 0.0:
			continue
		var art: Dictionary = CONTENT.find_entry(CONTENT.arts, id)
		var rank: int = session.arts[id]
		var evolved: bool = session.awakened.has(id)
		var damage: float = float(art.damage) * (1.0 + (rank - 1) * 0.35) \
			* session.brightness() * (1.0 + session.rank("ribbon") * 0.1)
		if evolved:
			damage *= 1.8
		cooldowns[id] = float(art.cooldown) * (1.0 - session.rank("bell") * 0.06)
		var target: ShadowEnemy = nearest_enemy(hero.position, radius)
		match id:
			"pulse":
				area_damage(hero.position, radius, damage)
				burst(hero.position, radius, Color(1, 0.83, 0.5, 0.7))
				if evolved and target != null:
					session.fuel = minf(session.max_fuel(), session.fuel + 5.0)
			"orbit":
				var orbit_radius: float = radius * 0.55
				for index: int in range(2 + rank):
					var angle: float = session.elapsed * 2.5 + TAU * index / float(2 + rank)
					area_damage(hero.position + Vector2.from_angle(angle) * orbit_radius, 35.0, damage)
			"thorn":
				for index: int in range(enemies.size() - 1, -1, -1):
					var enemy: ShadowEnemy = enemies[index]
					if field.is_flower(enemy.position):
						deal_damage(enemy, damage * (4.0 if evolved \
							and str(enemy.data.id) == "worm" else 1.0))
			"prism":
				var origin: Vector2 = hero.position
				var struck: Array[ShadowEnemy] = []
				for index: int in range(rank + 2):
					var next: ShadowEnemy = nearest_enemy(origin, radius, struck)
					if next == null:
						break
					struck.append(next)
					var end: Vector2 = next.position
					burst(Vector2.ZERO, 0.0, Color(0.7, 0.9, 1), PackedVector2Array([origin, end]))
					deal_damage(next, damage * 1.5)
					origin = end + Vector2(20, 0)
			"lantern":
				if summons.size() < 8:
					summons.append({"position": hero.position, "left": 8.0 + rank,
						"damage": damage, "pulse": 0.0})
			"dandelion":
				for index: int in range(1 + floori(rank / 2.0)):
					var angle: float = session.rng.randf_range(0.0, TAU)
					fire(hero.position, Vector2.from_angle(angle), damage, float(art.speed), id)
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
		if float(summons[index].left) <= 0.0:
			summons.remove_at(index)


func fire(pos: Vector2, dir: Vector2, damage: float, speed: float, kind: String) -> void:
	var shot: GlimmerShot = _shot_pool.acquire() as GlimmerShot
	if shot != null:
		shot.setup(pos, dir, damage, speed, kind)
		shots.append(shot)


func _tick_shots(delta: float) -> void:
	for index: int in range(shots.size() - 1, -1, -1):
		var shot: GlimmerShot = shots[index]
		shot.tick(delta, hero.position)
		for n: int in range(enemies.size() - 1, -1, -1):
			var enemy: ShadowEnemy = enemies[n]
			if enemy.alive and not shot.hits.has(enemy.get_instance_id()) \
				and shot.position.distance_squared_to(enemy.position) < 900.0:
				shot.hits[enemy.get_instance_id()] = true
				deal_damage(enemy, shot.damage)
				if shot.kind != "star":
					shot.life = 0.0
					break
		if shot.life <= 0.0:
			if shot.kind == "dandelion":
				field.illuminate(shot.position, 75.0, 4.0)
				area_damage(shot.position, 75.0, shot.damage)
				burst(shot.position, 75.0, Color(0.55, 1, 0.8))
			shots.remove_at(index)
			_shot_pool.release(shot)


func _tick_glimmers(delta: float, radius: float) -> void:
	for index: int in range(glimmers.size() - 1, -1, -1):
		var glimmer: Glimmer = glimmers[index]
		if glimmer.tick(delta, hero.position, radius):
			session.add_xp(glimmer.xp_value)
			var fuel: float = 1.5 if str(session.character.id) == "ah_ying" else 1.0
			session.fuel = minf(session.max_fuel(), session.fuel + fuel)
			glimmers.remove_at(index)
			_glimmer_pool.release(glimmer)


func _tick_events(delta: float) -> void:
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
	_hint_left -= delta
	if _hint_left <= 0.0 and session.loops == 0:
		_hint_left = 25.0
		notice_posted.emit("沿光迹绕回原处，闭合一圈就能净化影团")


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


func area_damage(pos: Vector2, radius: float, amount: float) -> void:
	for index: int in range(enemies.size() - 1, -1, -1):
		var enemy: ShadowEnemy = enemies[index]
		if enemy.position.distance_squared_to(pos) <= radius * radius:
			deal_damage(enemy, amount)


func deal_damage(enemy: ShadowEnemy, amount: float) -> void:
	if not enemy.alive:
		return
	var distance: float = enemy.position.distance_to(hero.position)
	var multiplier: float = 0.5 if distance > effective_radius() else 1.0
	if distance <= effective_radius() * 0.5:
		multiplier *= 1.45 if str(session.character.id) == "xing_chuan" else 1.25
	if field.is_flower(enemy.position):
		multiplier *= 1.15
	if enemy.hit(amount * multiplier, hero.position):
		_kill_enemy(enemy)


func _kill_enemy(enemy: ShadowEnemy) -> void:
	var pos: Vector2 = enemy.position
	var was_boss: bool = enemy.is_boss()
	var kind: String = str(enemy.data.id)
	var xp: int = int(enemy.data.xp)
	session.kills += 1
	_remove_enemy(enemy)
	var glimmer: Glimmer = _glimmer_pool.acquire() as Glimmer
	if glimmer != null:
		glimmer.setup(pos, xp)
		glimmers.append(glimmer)
	else:
		session.add_xp(xp)
	if kind == "elite":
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
	AudioManager.play_sfx(&"level_up", 0.0)
	notice_posted.emit("圈光！  花开 +%d · 净化 %d" % [added, hits])


func _on_flowers_opened(count: int) -> void:
	if session != null and ultimate_left <= 0.0:
		session.charge = minf(CONTENT.ultimate_charge, session.charge \
			+ count * (1.0 + session.building("observatory") * 0.03))


func use_active() -> void:
	if not running or active_left > 0.0 or session.fuel < 20.0:
		return
	session.fuel -= 20.0
	active_left = 8.0
	var radius: float = effective_radius()
	match str(session.character.id):
		"hua_ling":
			for i: int in range(1, 4):
				var pos: Vector2 = hero.position + hero.facing * i * 85.0
				field.illuminate(pos, 85.0, 4.0)
				area_damage(pos, 85.0, 40.0 * session.brightness())
				burst(pos, 85.0, Color(0.8, 1, 0.65))
		"tong_hu":
			_invulnerable_left = 1.0
			for i: int in range(12):
				hero.position += hero.facing * 20.0
				hero.position = hero.position.clamp(Vector2.ONE * -990, Vector2.ONE * 990)
				trail.track(hero.position, 0.02)
				area_damage(hero.position, 60.0, 12.0 * session.brightness())
		"xing_chuan":
			for i: int in range(8):
				var pos: Vector2 = hero.position + hero.facing * i * 65.0
				area_damage(pos, 50.0, 35.0 * session.brightness())
				field.illuminate(pos, 45.0, 4.0)
			burst(Vector2.ZERO, 0.0, Color(0.7, 0.9, 1),
				PackedVector2Array([hero.position, hero.position + hero.facing * 520.0]))
		_:
			area_damage(hero.position, radius, 40.0 * session.brightness())
			burst(hero.position, radius, Color(1, 0.8, 0.35))
	_shake = 0.5
	AudioManager.play_sfx(&"flare", 0.0)


func use_ultimate() -> void:
	if not running or session.charge < CONTENT.ultimate_charge:
		return
	session.charge = 0.0
	ultimate_left = 6.0
	match str(session.character.id):
		"hua_ling":
			for index: int in range(enemies.size() - 1, -1, -1):
				if field.is_flower(enemies[index].position):
					deal_damage(enemies[index], 180.0 * session.brightness())
			field.illuminate(hero.position, 360.0, 4.0)
		"tong_hu":
			summons.append({"position": hero.position, "left": 15.0,
				"damage": 100.0 * session.brightness(), "pulse": 0.0})
		"xing_chuan":
			for i: int in range(24):
				var pos: Vector2 = hero.position + Vector2.from_angle(session.rng.randf_range(0, TAU)) \
					* session.rng.randf_range(40.0, 400.0)
				area_damage(pos, 80.0, 90.0 * session.brightness())
				field.illuminate(pos, 65.0, 4.0)
				burst(pos, 65.0, Color(0.7, 0.85, 1))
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
	if session == null:
		return
	if session.arts.has("orbit"):
		var count: int = 2 + session.arts["orbit"]
		for index: int in range(count):
			var angle: float = session.elapsed * 2.5 + TAU * index / float(count)
			var pos: Vector2 = hero.position + Vector2.from_angle(angle) * effective_radius() * 0.55
			draw_circle(pos, 10.0, Color(1, 0.65, 0.25, 0.3))
			draw_circle(pos, 5.0, Color(1, 0.9, 0.6))
	for summon: Dictionary in summons:
		draw_circle(summon.position, 16.0, Color(1, 0.75, 0.35, 0.4))
		draw_circle(summon.position, 7.0, Color(1, 0.9, 0.6))
