extends Node
## 局内状态 (RunState) 与局外永久进度 (MetaProfile) 分离管理。

const DEFAULT_UPGRADES: Array[UpgradeData] = [
	preload("res://upgrades/upgrade_lantern_wick.tres"),
	preload("res://upgrades/upgrade_oil_flask.tres"),
	preload("res://upgrades/upgrade_searing_bolt.tres"),
	preload("res://upgrades/upgrade_rapid_chant.tres"),
	preload("res://upgrades/upgrade_fleet_boots.tres"),
]

const BASE_STAT_DEFAULTS: Dictionary[StringName, float] = {
	&"radius_multiplier": 1.0,
	&"decay_multiplier": 1.0,
	&"damage_bonus": 0.0,
	&"attack_speed_bonus": 0.0,
	&"move_speed_multiplier": 1.0,
	&"pickup_radius_multiplier": 1.0,
}

# --- 局内状态（每局重置，绝不写入存档） ---
var is_run_active: bool = false
var run_seed: int = 1
var elapsed_time: float = 0.0
var victory_time: float = 180.0
var kills: int = 0
var level: int = 1
var current_xp: int = 0
var required_xp: int = 15
var rerolls_left: int = 1
var bonus_soul_embers: int = 0
var upgrade_ranks: Dictionary[StringName, int] = {}
var stat_modifiers: Dictionary[StringName, float] = {}
var rng: SeededRng = SeededRng.new()
var available_upgrades: Array[UpgradeData] = []
var _pending_level_ups: int = 0
var _current_choices: Array[UpgradeData] = []

# --- 局外永久状态（MetaProfile） ---
var total_soul_embers: int = 0
var runs_played: int = 0
var best_survival_time: float = 0.0
var ads_removed: bool = false


func _ready() -> void:
	available_upgrades = DEFAULT_UPGRADES.duplicate()
	_reset_stat_modifiers()
	SaveService.load_game()


func start_run(seed_value: int, target_time: float = 180.0) -> void:
	is_run_active = true
	run_seed = seed_value
	elapsed_time = 0.0
	victory_time = maxf(10.0, target_time)
	kills = 0
	level = 1
	current_xp = 0
	required_xp = SeededRng.xp_for_level(level)
	rerolls_left = 1
	bonus_soul_embers = 0
	_pending_level_ups = 0
	_current_choices.clear()
	upgrade_ranks.clear()
	_reset_stat_modifiers()
	rng.init_with_seed(seed_value)
	EventBus.run_started.emit(run_seed)
	EventBus.xp_changed.emit(current_xp, required_xp, level)
	EventBus.run_time_updated.emit(elapsed_time, victory_time)


func add_xp(amount: int) -> void:
	if not is_run_active or amount <= 0:
		return
	current_xp += amount
	while current_xp >= required_xp:
		current_xp -= required_xp
		level += 1
		required_xp = SeededRng.xp_for_level(level)
		_pending_level_ups += 1
	EventBus.xp_changed.emit(current_xp, required_xp, level)
	if _pending_level_ups > 0 and _current_choices.is_empty():
		_trigger_next_level_up()


func roll_upgrade_choices(count: int) -> Array[UpgradeData]:
	var pool: Array[UpgradeData] = []
	for item in available_upgrades:
		if item == null:
			continue
		var rank: int = get_upgrade_rank(item.id)
		if rank < item.max_rank:
			pool.append(item)
	var picked: Array[UpgradeData] = []
	var target_count: int = mini(count, pool.size())
	for _i in range(target_count):
		var weights := PackedFloat32Array()
		for candidate in pool:
			weights.append(maxf(0.01, candidate.weight))
		var idx: int = rng.pick_weighted_index(weights)
		if idx < 0 or idx >= pool.size():
			break
		picked.append(pool[idx])
		pool.remove_at(idx)
	return picked


func reroll_choices() -> Array[UpgradeData]:
	if rerolls_left <= 0:
		return _current_choices
	rerolls_left -= 1
	_current_choices = roll_upgrade_choices(3)
	return _current_choices


func select_upgrade(upgrade: UpgradeData) -> void:
	if upgrade != null:
		apply_upgrade(upgrade)
		EventBus.upgrade_chosen.emit(upgrade)
	_current_choices.clear()
	_pending_level_ups = maxi(0, _pending_level_ups - 1)
	if _pending_level_ups > 0:
		_trigger_next_level_up()


func apply_upgrade(upgrade: UpgradeData) -> void:
	if upgrade == null:
		return
	var current_rank: int = get_upgrade_rank(upgrade.id)
	upgrade_ranks[upgrade.id] = current_rank + 1
	if not upgrade.stat_key.is_empty():
		var prev_val: float = get_stat(upgrade.stat_key, 0.0)
		stat_modifiers[upgrade.stat_key] = prev_val + upgrade.stat_delta
	if upgrade.id == &"fleet_boots":
		var prev_pickup: float = get_stat(&"pickup_radius_multiplier", 1.0)
		stat_modifiers[&"pickup_radius_multiplier"] = prev_pickup + 0.25


func record_kill(world_pos: Vector2, xp_value: int, fuel_value: float) -> void:
	if not is_run_active:
		return
	kills += 1
	EventBus.kill_recorded.emit(kills, world_pos, xp_value, fuel_value)


func add_bonus_soul_embers(amount: int) -> void:
	if amount > 0:
		bonus_soul_embers += amount


func finish_run(victory: bool) -> int:
	if not is_run_active:
		return 0
	is_run_active = false
	var victory_bonus: int = 15 if victory else 0
	var embers_earned: int = maxi(
		1,
		floori(float(kills) / 5.0) + level * 2 + bonus_soul_embers + victory_bonus
	)
	total_soul_embers += embers_earned
	runs_played += 1
	if elapsed_time > best_survival_time:
		best_survival_time = elapsed_time
	SaveService.save_game()
	EventBus.run_ended.emit(victory, embers_earned)
	return embers_earned


func grant_bonus_meta_embers(amount: int) -> void:
	if amount <= 0:
		return
	total_soul_embers += amount
	SaveService.save_game()


func get_stat(key: StringName, default_val: float = 0.0) -> float:
	if stat_modifiers.has(key):
		return float(stat_modifiers[key])
	return default_val


func get_upgrade_rank(upgrade_id: StringName) -> int:
	if upgrade_ranks.has(upgrade_id):
		return int(upgrade_ranks[upgrade_id])
	return 0


func to_meta_dict() -> Dictionary:
	return {
		"total_soul_embers": total_soul_embers,
		"runs_played": runs_played,
		"best_survival_time": best_survival_time,
		"ads_removed": ads_removed,
	}


func apply_meta_dict(data: Dictionary) -> void:
	total_soul_embers = maxi(0, int(data.get("total_soul_embers", 0)))
	runs_played = maxi(0, int(data.get("runs_played", 0)))
	best_survival_time = maxf(0.0, float(data.get("best_survival_time", 0.0)))
	ads_removed = bool(data.get("ads_removed", false))


func _reset_stat_modifiers() -> void:
	stat_modifiers.clear()
	for key in BASE_STAT_DEFAULTS:
		stat_modifiers[key] = float(BASE_STAT_DEFAULTS[key])


func _trigger_next_level_up() -> void:
	_current_choices = roll_upgrade_choices(3)
	if _current_choices.is_empty():
		_pending_level_ups = 0
		return
	AudioManager.play_sfx(&"level_up", 0.0)
	EventBus.player_leveled_up.emit(level, _current_choices)
