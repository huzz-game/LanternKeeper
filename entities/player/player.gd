class_name Player
extends CharacterBody2D
## 守夜人玩家主控：处理输入移动、提灯燃料、火种拾取与赐福属性同步。

signal player_damaged(amount: int)
signal player_died

@export var character_data: CharacterData

var _virtual_move: Vector2 = Vector2.ZERO
var _is_dead: bool = false
var _overflow_fuel_accum: float = 0.0

@onready var _health: Health = $Health
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _light_radius: LightRadius = %LightRadius
@onready var _pickup_magnet: PickupMagnet = %PickupMagnet
@onready var _weapon: LanternBoltWeapon = %LanternBoltWeapon


func _ready() -> void:
	if character_data != null:
		_health.reset(character_data.max_health)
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
	if _weapon != null:
		_weapon.set_projectile_pool(pool)


func set_virtual_move_vector(vec: Vector2) -> void:
	_virtual_move = vec.limit_length(1.0)


func collect_ember(xp_value: int, fuel_value: float) -> void:
	if _is_dead:
		return
	var overflow: float = _light_radius.add_fuel(fuel_value)
	if overflow > 0.0:
		_overflow_fuel_accum += overflow
		var bonus_embers: int = floori(_overflow_fuel_accum / 5.0)
		if bonus_embers > 0:
			_overflow_fuel_accum -= float(bonus_embers) * 5.0
			GameState.add_bonus_soul_embers(bonus_embers)
		elif fuel_value > 0.0 and _light_radius.current_fuel >= _light_radius.max_fuel:
			GameState.add_bonus_soul_embers(1)
	GameState.add_xp(xp_value)


func apply_stat_modifiers() -> void:
	var rad_mult: float = GameState.get_stat(&"radius_multiplier", 1.0)
	var decay_mult: float = GameState.get_stat(&"decay_multiplier", 1.0)
	_light_radius.set_modifiers(rad_mult, decay_mult)
	var base_pickup: float = character_data.pickup_radius if character_data != null else 85.0
	var pickup_mult: float = GameState.get_stat(&"pickup_radius_multiplier", 1.0)
	_pickup_magnet.set_radius(base_pickup * pickup_mult)
	if _weapon != null:
		_weapon.set_target_range(_light_radius.get_effective_radius())
		_weapon.apply_stats()


func apply_upgrade_effect(upgrade: UpgradeData) -> void:
	if upgrade != null and upgrade.instant_fuel > 0.0:
		_light_radius.add_fuel(upgrade.instant_fuel)
	apply_stat_modifiers()


func _physics_process(_delta: float) -> void:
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
	move_and_slide()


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
	if _weapon != null:
		_weapon.set_target_range(new_radius)
