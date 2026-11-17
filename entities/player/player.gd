class_name Player
extends CharacterBody2D
## 守夜人玩家主控：支持多角色配置、四把武器挂载、燃灯过载爆发、圣火盆点燃、圣物宝箱拾取与复活。

signal player_damaged(amount: int)
signal player_died
signal flare_cooldown_changed(remaining: float, total: float)

const FLARE_COOLDOWN_SEC: float = 8.0
const FLARE_FUEL_COST: float = 25.0

@export var character_data: CharacterData

var _virtual_move: Vector2 = Vector2.ZERO
var _is_dead: bool = false
var _overflow_fuel_accum: float = 0.0
var _flare_cooldown_left: float = 0.0
var _walk_phase: float = 0.0

@onready var _anim_sprite: AnimatedSprite2D = $Visuals/AnimSprite
@onready var _body_sprite: Sprite2D = $Visuals/BodySprite
@onready var _body_polygon: Polygon2D = $Visuals/BodyPolygon
@onready var _health: Health = $Health
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _light_radius: LightRadius = %LightRadius
@onready var _pickup_magnet: PickupMagnet = %PickupMagnet
@onready var _bolt_weapon: LanternBoltWeapon = %LanternBoltWeapon
@onready var _orbit_weapon: CinderOrbitWeapon = %CinderOrbitWeapon
@onready var _nova_weapon: SanctuaryNovaWeapon = %SanctuaryNovaWeapon
@onready var _cross_weapon: SolarCrossWeapon = %SolarCrossWeapon


func _ready() -> void:
	var selected_char: CharacterData = GameState.get_selected_character()
	if selected_char != null:
		character_data = selected_char
	_initialize_from_character()
	EventBus.player_revived.connect(_on_player_revived)
	EventBus.weapon_evolved.connect(_on_weapon_evolved)


func _process(delta: float) -> void:
	if _flare_cooldown_left > 0.0:
		_flare_cooldown_left = maxf(0.0, _flare_cooldown_left - delta)
		flare_cooldown_changed.emit(_flare_cooldown_left, FLARE_COOLDOWN_SEC)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"flare") and GameState.is_run_active and not _is_dead:
		trigger_flare()


func _initialize_from_character() -> void:
	if character_data != null:
		if _body_polygon != null:
			_body_polygon.color = character_data.body_color
		if _body_sprite != null and character_data.sprite_texture != null:
			_body_sprite.texture = character_data.sprite_texture
		if _anim_sprite != null and character_data.sprite_frames != null:
			_anim_sprite.sprite_frames = character_data.sprite_frames
			_anim_sprite.play(&"idle")
			_anim_sprite.visible = true
			if _body_sprite != null:
				_body_sprite.visible = false
		var bonus_hp: int = roundi(GameState.get_stat(&"bonus_max_health", 0.0))
		_health.reset(character_data.max_health + bonus_hp)
		_light_radius.configure(
			character_data.base_light_radius,
			character_data.min_light_radius,
			character_data.max_fuel,
			character_data.fuel_decay_per_sec
		)
		_pickup_magnet.set_radius(character_data.pickup_radius)
	apply_stat_modifiers()
	EventBus.player_health_changed.emit(_health.current_health, _health.max_health)
	EventBus.player_fuel_changed.emit(
		_light_radius.current_fuel,
		_light_radius.max_fuel,
		_light_radius.get_effective_radius()
	)


func set_projectile_pool(pool: ObjectPool) -> void:
	if _bolt_weapon != null:
		_bolt_weapon.set_projectile_pool(pool)


func set_solar_cross_pool(pool: ObjectPool) -> void:
	if _cross_weapon != null:
		_cross_weapon.set_projectile_pool(pool)


func set_virtual_move_vector(vec: Vector2) -> void:
	_virtual_move = vec.limit_length(1.0)


func trigger_flare() -> bool:
	if _is_dead or _flare_cooldown_left > 0.0:
		return false
	if not _light_radius.trigger_overdrive(FLARE_FUEL_COST, 3.0):
		return false
	_flare_cooldown_left = FLARE_COOLDOWN_SEC
	flare_cooldown_changed.emit(_flare_cooldown_left, FLARE_COOLDOWN_SEC)
	var burst_radius: float = _light_radius.get_effective_radius() * 1.15
	var burst_dmg: int = 28 + roundi(GameState.get_stat(&"damage_bonus", 0.0) * 2.0)
	_deal_flare_aoe(global_position, burst_radius, burst_dmg)
	AudioManager.play_sfx(&"flare")
	player_damaged.emit(0)
	return true


func ignite_brazier(brazier_pos: Vector2) -> void:
	if _is_dead:
		return
	_light_radius.add_fuel(22.0)
	_health.heal(8)
	GameState.record_brazier_lit()
	_deal_flare_aoe(brazier_pos, 160.0, 26)
	AudioManager.play_sfx(&"flare")
	player_damaged.emit(0)


func drain_fuel(amount: float) -> void:
	if _is_dead or amount <= 0.0:
		return
	_light_radius.consume_fuel(amount)


func collect_ember(xp_value: int, fuel_value: float) -> void:
	if _is_dead:
		return
	var fuel_mult: float = maxf(1.0, GameState.get_stat(&"ember_gain_multiplier", 1.0))
	var overflow: float = _light_radius.add_fuel(fuel_value * fuel_mult)
	if overflow > 0.0:
		_overflow_fuel_accum += overflow
		var bonus_embers: int = floori(_overflow_fuel_accum / 5.0)
		if bonus_embers > 0:
			_overflow_fuel_accum -= float(bonus_embers) * 5.0
			GameState.add_bonus_soul_embers(bonus_embers)
		elif fuel_value > 0.0 and _light_radius.current_fuel >= _light_radius.max_fuel:
			GameState.add_bonus_soul_embers(1)
	GameState.add_xp(xp_value)


func collect_relic_chest() -> void:
	if _is_dead:
		return
	var heal_amt: int = maxi(25, roundi(float(_health.max_health) * 0.5))
	_health.heal(heal_amt)
	_light_radius.add_fuel(50.0)
	GameState.add_bonus_soul_embers(15)
	GameState.trigger_bonus_blessing()


func revive_full() -> void:
	_is_dead = false
	_health.reset(_health.max_health)
	_light_radius.add_fuel(_light_radius.max_fuel)
	_hurtbox.set_enabled(true)
	_deal_flare_aoe(global_position, _light_radius.get_effective_radius() * 1.25, 45)
	AudioManager.play_sfx(&"flare")


func apply_stat_modifiers() -> void:
	var rad_mult: float = GameState.get_stat(&"radius_multiplier", 1.0)
	var decay_mult: float = GameState.get_stat(&"decay_multiplier", 1.0)
	_light_radius.set_modifiers(rad_mult, decay_mult)
	var base_pickup: float = character_data.pickup_radius if character_data != null else 85.0
	var pickup_mult: float = GameState.get_stat(&"pickup_radius_multiplier", 1.0)
	_pickup_magnet.set_radius(base_pickup * pickup_mult)
	if _hurtbox != null:
		_hurtbox.armor = roundi(GameState.get_stat(&"armor_bonus", 0.0))
	var eff_rad: float = _light_radius.get_effective_radius()
	if _bolt_weapon != null:
		_bolt_weapon.set_target_range(eff_rad)
		_bolt_weapon.apply_stats()
	if _orbit_weapon != null:
		_orbit_weapon.set_target_range(eff_rad)
		_orbit_weapon.apply_stats()
	if _nova_weapon != null:
		_nova_weapon.set_target_range(eff_rad)
		_nova_weapon.apply_stats()
	if _cross_weapon != null:
		_cross_weapon.set_target_range(eff_rad)
		_cross_weapon.apply_stats()


func apply_upgrade_effect(upgrade: UpgradeData) -> void:
	if upgrade != null:
		if upgrade.instant_fuel > 0.0:
			_light_radius.add_fuel(upgrade.instant_fuel)
		if upgrade.instant_heal > 0:
			var base_hp: int = character_data.max_health if character_data != null else 100
			var bonus_hp: int = roundi(GameState.get_stat(&"bonus_max_health", 0.0))
			_health.max_health = base_hp + bonus_hp
			_health.heal(upgrade.instant_heal)
	apply_stat_modifiers()


func _deal_flare_aoe(origin: Vector2, radius: float, damage: int) -> void:
	var max_dist_sq: float = radius * radius
	for candidate in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := candidate as Node2D
		if enemy == null or not enemy.visible:
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		if origin.distance_squared_to(enemy.global_position) <= max_dist_sq:
			var hb: Hurtbox = enemy.get_node_or_null("Hurtbox") as Hurtbox
			if hb != null:
				hb.take_hit(damage)


func _physics_process(delta: float) -> void:
	if _is_dead or not GameState.is_run_active:
		velocity = Vector2.ZERO
		return
	var input_vec: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_up", &"move_down"
	)
	if input_vec.length_squared() < 0.01 and _virtual_move.length_squared() > 0.01:
		input_vec = _virtual_move
	var base_speed: float = character_data.move_speed if character_data != null else 185.0
	var speed_mult: float = GameState.get_stat(&"move_speed_multiplier", 1.0)
	velocity = input_vec * base_speed * speed_mult
	if _anim_sprite != null:
		if absf(velocity.x) > 4.0:
			_anim_sprite.flip_h = velocity.x < 0.0
		var target_anim: StringName = &"walk" if velocity.length_squared() > 9.0 else &"idle"
		if _anim_sprite.sprite_frames != null and _anim_sprite.animation != target_anim:
			_anim_sprite.play(target_anim)
	if _body_sprite != null:
		if absf(velocity.x) > 4.0:
			_body_sprite.flip_h = velocity.x < 0.0
		if velocity.length_squared() > 9.0:
			_walk_phase += delta * 12.0
			_body_sprite.position.y = sin(_walk_phase) * 1.6
		else:
			_body_sprite.position.y = 0.0
	move_and_slide()


func _on_sanctuary_nova_pulsed(hit_count: int, evolved: bool) -> void:
	if _is_dead:
		return
	if hit_count >= 3:
		_health.heal(2)
	if evolved and hit_count >= 1:
		_light_radius.add_fuel(4.0)


func _on_weapon_evolved(_weapon_id: StringName, _evolved_name: String) -> void:
	apply_stat_modifiers()


func _on_player_revived() -> void:
	revive_full()


func _on_health_changed(current: int, maximum: int) -> void:
	EventBus.player_health_changed.emit(current, maximum)


func _on_health_damaged(amount: int, _current: int) -> void:
	AudioManager.play_sfx(&"hit")
	player_damaged.emit(amount)


func _on_health_died() -> void:
	if _is_dead:
		return
	_is_dead = true
	velocity = Vector2.ZERO
	_hurtbox.set_enabled(false)
	player_died.emit()


func _on_fuel_changed(current_fuel: float, max_fuel: float, current_radius: float) -> void:
	EventBus.player_fuel_changed.emit(current_fuel, max_fuel, current_radius)


func _on_light_radius_changed(new_radius: float) -> void:
	if _bolt_weapon != null:
		_bolt_weapon.set_target_range(new_radius)
	if _orbit_weapon != null:
		_orbit_weapon.set_target_range(new_radius)
	if _nova_weapon != null:
		_nova_weapon.set_target_range(new_radius)
	if _cross_weapon != null:
		_cross_weapon.set_target_range(new_radius)
