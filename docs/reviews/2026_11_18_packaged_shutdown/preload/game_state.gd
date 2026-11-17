extends Node
## 局内状态 (RunState) 与局外永久进度 (MetaProfile) 分离管理：支持 4 把超武合成、危级难度阶梯、圣火盆与 8 项里程碑成就。

const RNG_SCRIPT: Script = preload("res://core/utils/seeded_rng.gd")

const DEFAULT_UPGRADES: Array[UpgradeData] = [
	preload("res://upgrades/upgrade_lantern_wick.tres"),
	preload("res://upgrades/upgrade_oil_flask.tres"),
	preload("res://upgrades/upgrade_searing_bolt.tres"),
	preload("res://upgrades/upgrade_rapid_chant.tres"),
	preload("res://upgrades/upgrade_fleet_boots.tres"),
	preload("res://upgrades/upgrade_cinder_orbit.tres"),
	preload("res://upgrades/upgrade_sanctuary_nova.tres"),
	preload("res://upgrades/upgrade_solar_cross.tres"),
	preload("res://upgrades/upgrade_bolt_mastery.tres"),
	preload("res://upgrades/upgrade_iron_ward.tres"),
	preload("res://upgrades/upgrade_soul_siphon.tres"),
]

const META_TALENTS: Array[MetaTalentData] = [
	preload("res://upgrades/meta/meta_radiance.tres"),
	preload("res://upgrades/meta/meta_vitality.tres"),
	preload("res://upgrades/meta/meta_might.tres"),
	preload("res://upgrades/meta/meta_greed.tres"),
]

const CHARACTERS: Array[CharacterData] = [
	preload("res://entities/player/player_data.tres"),
	preload("res://entities/player/char_pyromancer.tres"),
	preload("res://entities/player/char_templar.tres"),
]

const STAGES: Array[StageData] = [
	preload("res://stages/graveyard/graveyard_data.tres"),
	preload("res://stages/abyssal_ruins/abyssal_ruins_data.tres"),
]

const BASE_STAT_DEFAULTS: Dictionary[StringName, float] = {
	&"radius_multiplier": 1.0,
	&"decay_multiplier": 1.0,
	&"damage_bonus": 0.0,
	&"attack_speed_bonus": 0.0,
	&"move_speed_multiplier": 1.0,
	&"pickup_radius_multiplier": 1.0,
	&"armor_bonus": 0.0,
	&"ember_gain_multiplier": 1.0,
	&"bonus_max_health": 0.0,
	&"lantern_bolt_rank": 1.0,
	&"cinder_orbit_rank": 0.0,
	&"sanctuary_nova_rank": 0.0,
	&"solar_cross_rank": 0.0,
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
var revives_used: int = 0
var active_stage_reward_mult: float = 1.0
var upgrade_ranks: Dictionary[StringName, int] = {}
var stat_modifiers: Dictionary[StringName, float] = {}
var evolved_weapons: Dictionary[StringName, bool] = {}
var rng: SeededRng = SeededRng.new()
var available_upgrades: Array[UpgradeData] = []
var _pending_level_ups: int = 0
var _current_choices: Array[UpgradeData] = []

# --- 局外永久状态（MetaProfile） ---
var total_soul_embers: int = 0
var runs_played: int = 0
var best_survival_time: float = 0.0
var ads_removed: bool = false
var selected_difficulty_tier: int = 1
var total_kills_all_time: int = 0
var braziers_lit_all_time: int = 0
var bosses_defeated_all_time: int = 0
var evolutions_unlocked_all_time: int = 0
var meta_talent_ranks: Dictionary[StringName, int] = {}
var unlocked_characters: Array[StringName] = [&"keeper"]
var unlocked_achievements: Array[StringName] = []
var selected_character_id: StringName = &"keeper"
var selected_stage_id: StringName = &"graveyard"


func _ready() -> void:
	available_upgrades = DEFAULT_UPGRADES.duplicate()
	_reset_stat_modifiers()
	SaveService.load_game()


func get_difficulty_hp_multiplier() -> float:
	if selected_difficulty_tier == 2:
		return 1.35
	if selected_difficulty_tier >= 3:
		return 1.75
	return 1.0


func get_difficulty_reward_multiplier() -> float:
	if selected_difficulty_tier == 2:
		return 1.35
	if selected_difficulty_tier >= 3:
		return 1.80
	return 1.0


func get_difficulty_name() -> String:
	if selected_difficulty_tier == 2:
		return "危级 II · 永夜危境 (怪物HP 1.35x | 收益 1.35x)"
	if selected_difficulty_tier >= 3:
		return "危级 III · 深渊极夜 (怪物HP 1.75x | 收益 1.80x)"
	return "危级 I · 标准守夜 (怪物HP 1.0x | 收益 1.0x)"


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
	revives_used = 0
	_pending_level_ups = 0
	_current_choices.clear()
	upgrade_ranks.clear()
	evolved_weapons.clear()
	var stg: StageData = get_selected_stage()
	active_stage_reward_mult = (
		(stg.ember_reward_multiplier if stg != null else 1.0) * get_difficulty_reward_multiplier()
	)
	_reset_stat_modifiers()
	_apply_character_starting_loadout()
	rng.init_with_seed(seed_value)
	EventBus.run_started.emit(run_seed)
	EventBus.xp_changed.emit(current_xp, required_xp, level)
	EventBus.run_time_updated.emit(elapsed_time, victory_time)


func add_xp(amount: int) -> void:
	if not is_run_active or amount <= 0:
		return
	var mult: float = maxf(0.1, get_stat(&"ember_gain_multiplier", 1.0))
	var scaled_xp: int = maxi(1, roundi(float(amount) * mult))
	current_xp += scaled_xp
	while current_xp >= required_xp:
		current_xp -= required_xp
		level += 1
		required_xp = SeededRng.xp_for_level(level)
		_pending_level_ups += 1
	EventBus.xp_changed.emit(current_xp, required_xp, level)
	if _pending_level_ups > 0 and _current_choices.is_empty():
		_trigger_next_level_up()


func trigger_bonus_blessing() -> void:
	if not is_run_active:
		return
	_pending_level_ups += 1
	if _current_choices.is_empty():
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
	if upgrade.id == &"iron_ward":
		var prev_hp: float = get_stat(&"bonus_max_health", 0.0)
		stat_modifiers[&"bonus_max_health"] = prev_hp + 25.0
	check_and_trigger_evolutions()


func check_and_trigger_evolutions() -> void:
	if (
			not is_weapon_evolved(&"lantern_bolt")
			and get_stat(&"lantern_bolt_rank", 1.0) >= 4.0
			and get_upgrade_rank(&"searing_bolt") >= 1
	):
		_register_evolution(&"lantern_bolt", "曜阳圣裁")
	if (
			not is_weapon_evolved(&"cinder_orbit")
			and get_stat(&"cinder_orbit_rank", 0.0) >= 4.0
			and get_upgrade_rank(&"lantern_wick") >= 1
	):
		_register_evolution(&"cinder_orbit", "日冕火轮")
	if (
			not is_weapon_evolved(&"sanctuary_nova")
			and get_stat(&"sanctuary_nova_rank", 0.0) >= 4.0
			and get_upgrade_rank(&"oil_flask") >= 1
	):
		_register_evolution(&"sanctuary_nova", "破晓极光")
	if (
			not is_weapon_evolved(&"solar_cross")
			and get_stat(&"solar_cross_rank", 0.0) >= 4.0
			and get_upgrade_rank(&"bolt_mastery") >= 1
	):
		_register_evolution(&"solar_cross", "审判天轮")


func _register_evolution(weapon_id: StringName, evolved_title: String) -> void:
	evolved_weapons[weapon_id] = true
	evolutions_unlocked_all_time += 1
	_try_unlock_achievement(&"ach_first_evolution", 20)
	EventBus.weapon_evolved.emit(weapon_id, evolved_title)


func is_weapon_evolved(weapon_id: StringName) -> bool:
	return bool(evolved_weapons.get(weapon_id, false))


func record_kill(world_pos: Vector2, xp_value: int, fuel_value: float) -> void:
	if not is_run_active:
		return
	kills += 1
	total_kills_all_time += 1
	if total_kills_all_time >= 100:
		_try_unlock_achievement(&"ach_slayer_100", 15)
	EventBus.kill_recorded.emit(kills, world_pos, xp_value, fuel_value)


func record_brazier_lit() -> void:
	braziers_lit_all_time += 1
	if braziers_lit_all_time >= 5:
		_try_unlock_achievement(&"ach_brazier_keeper", 15)


func record_boss_defeated() -> void:
	bosses_defeated_all_time += 1
	_try_unlock_achievement(&"ach_colossus_bane", 25)


func add_bonus_soul_embers(amount: int) -> void:
	if amount > 0:
		bonus_soul_embers += amount


func can_revive_run() -> bool:
	return revives_used < 1


func revive_current_run() -> bool:
	if revives_used >= 1:
		return false
	revives_used += 1
	is_run_active = true
	EventBus.player_revived.emit()
	return true


func finish_run(victory: bool) -> int:
	if not is_run_active:
		return 0
	is_run_active = false
	var victory_bonus: int = 15 if victory else 0
	var base_embers: int = maxi(
		1,
		floori(float(kills) / 5.0) + level * 2 + bonus_soul_embers + victory_bonus
	)
	var total_mult: float = active_stage_reward_mult * maxf(1.0, get_stat(&"ember_gain_multiplier", 1.0))
	var embers_earned: int = maxi(1, roundi(float(base_embers) * total_mult))
	total_soul_embers += embers_earned
	runs_played += 1
	if elapsed_time > best_survival_time:
		best_survival_time = elapsed_time
	_try_unlock_achievement(&"ach_first_watch", 10)
	if victory:
		_try_unlock_achievement(&"ach_dawn_victor", 30)
		if selected_stage_id == &"abyssal_ruins":
			_try_unlock_achievement(&"ach_abyss_conqueror", 40)
		if selected_difficulty_tier >= 2:
			_try_unlock_achievement(&"ach_nightmare_master", 50)
	SaveService.save_game()
	EventBus.run_ended.emit(victory, embers_earned)
	return embers_earned


func is_achievement_unlocked(ach_id: StringName) -> bool:
	return unlocked_achievements.has(ach_id)


func _try_unlock_achievement(ach_id: StringName, reward_embers: int) -> void:
	if unlocked_achievements.has(ach_id):
		return
	unlocked_achievements.append(ach_id)
	if reward_embers > 0:
		total_soul_embers += reward_embers
	PlatformServices.unlock_achievement(str(ach_id))


func grant_bonus_meta_embers(amount: int) -> void:
	if amount <= 0:
		return
	total_soul_embers += amount
	SaveService.save_game()


func get_meta_talent_rank(talent_id: StringName) -> int:
	if meta_talent_ranks.has(talent_id):
		return int(meta_talent_ranks[talent_id])
	return 0


func buy_meta_talent(talent: MetaTalentData) -> bool:
	if talent == null:
		return false
	var current_rank: int = get_meta_talent_rank(talent.id)
	if current_rank >= talent.max_rank:
		return false
	var cost: int = talent.get_cost_for_rank(current_rank)
	if total_soul_embers < cost:
		return false
	total_soul_embers -= cost
	meta_talent_ranks[talent.id] = current_rank + 1
	_reset_stat_modifiers()
	SaveService.save_game()
	return true


func is_character_unlocked(char_id: StringName) -> bool:
	return char_id == &"keeper" or unlocked_characters.has(char_id)


func unlock_character(char_data: CharacterData) -> bool:
	if char_data == null:
		return false
	if is_character_unlocked(char_data.id):
		return true
	if total_soul_embers < char_data.unlock_cost:
		return false
	total_soul_embers -= char_data.unlock_cost
	unlocked_characters.append(char_data.id)
	SaveService.save_game()
	return true


func get_selected_character() -> CharacterData:
	for ch in CHARACTERS:
		if ch != null and ch.id == selected_character_id:
			return ch
	return CHARACTERS[0]


func get_selected_stage() -> StageData:
	for stg in STAGES:
		if stg != null and stg.id == selected_stage_id:
			return stg
	return STAGES[0]


func get_stat(key: StringName, default_val: float = 0.0) -> float:
	if stat_modifiers.has(key):
		return float(stat_modifiers[key])
	return default_val


func get_upgrade_rank(upgrade_id: StringName) -> int:
	if upgrade_ranks.has(upgrade_id):
		return int(upgrade_ranks[upgrade_id])
	return 0


func to_meta_dict() -> Dictionary:
	var talent_dict: Dictionary = {}
	for k in meta_talent_ranks:
		talent_dict[str(k)] = int(meta_talent_ranks[k])
	var unlocked_list: Array[String] = []
	for cid in unlocked_characters:
		unlocked_list.append(str(cid))
	var ach_list: Array[String] = []
	for aid in unlocked_achievements:
		ach_list.append(str(aid))
	return {
		"total_soul_embers": total_soul_embers,
		"runs_played": runs_played,
		"best_survival_time": best_survival_time,
		"ads_removed": ads_removed,
		"selected_difficulty_tier": selected_difficulty_tier,
		"total_kills_all_time": total_kills_all_time,
		"braziers_lit_all_time": braziers_lit_all_time,
		"bosses_defeated_all_time": bosses_defeated_all_time,
		"evolutions_unlocked_all_time": evolutions_unlocked_all_time,
		"meta_talents": talent_dict,
		"unlocked_characters": unlocked_list,
		"unlocked_achievements": ach_list,
		"selected_character_id": str(selected_character_id),
		"selected_stage_id": str(selected_stage_id),
	}


func apply_meta_dict(data: Dictionary) -> void:
	total_soul_embers = maxi(0, int(data.get("total_soul_embers", 0)))
	runs_played = maxi(0, int(data.get("runs_played", 0)))
	best_survival_time = maxf(0.0, float(data.get("best_survival_time", 0.0)))
	ads_removed = bool(data.get("ads_removed", false))
	selected_difficulty_tier = clampi(int(data.get("selected_difficulty_tier", 1)), 1, 3)
	total_kills_all_time = maxi(0, int(data.get("total_kills_all_time", 0)))
	braziers_lit_all_time = maxi(0, int(data.get("braziers_lit_all_time", 0)))
	bosses_defeated_all_time = maxi(0, int(data.get("bosses_defeated_all_time", 0)))
	evolutions_unlocked_all_time = maxi(0, int(data.get("evolutions_unlocked_all_time", 0)))
	meta_talent_ranks.clear()
	var raw_talents: Variant = data.get("meta_talents", {})
	if raw_talents is Dictionary:
		var t_dict: Dictionary = raw_talents as Dictionary
		for k in t_dict:
			meta_talent_ranks[StringName(str(k))] = maxi(0, int(t_dict[k]))
	unlocked_characters = [&"keeper"]
	var raw_unlocked: Variant = data.get("unlocked_characters", [])
	if raw_unlocked is Array:
		for item in (raw_unlocked as Array):
			var cname := StringName(str(item))
			if not unlocked_characters.has(cname):
				unlocked_characters.append(cname)
	unlocked_achievements.clear()
	var raw_ach: Variant = data.get("unlocked_achievements", [])
	if raw_ach is Array:
		for item in (raw_ach as Array):
			var aname := StringName(str(item))
			if not unlocked_achievements.has(aname):
				unlocked_achievements.append(aname)
	var sel_char := StringName(str(data.get("selected_character_id", "keeper")))
	selected_character_id = sel_char if is_character_unlocked(sel_char) else &"keeper"
	var sel_stage := StringName(str(data.get("selected_stage_id", "graveyard")))
	selected_stage_id = sel_stage if not sel_stage.is_empty() else &"graveyard"
	_reset_stat_modifiers()


func _reset_stat_modifiers() -> void:
	stat_modifiers.clear()
	for key in BASE_STAT_DEFAULTS:
		stat_modifiers[key] = float(BASE_STAT_DEFAULTS[key])
	for talent in META_TALENTS:
		if talent == null or talent.stat_key.is_empty():
			continue
		var rank: int = get_meta_talent_rank(talent.id)
		if rank > 0:
			var prev: float = float(stat_modifiers.get(talent.stat_key, 0.0))
			stat_modifiers[talent.stat_key] = prev + float(rank) * talent.stat_delta_per_rank


func _apply_character_starting_loadout() -> void:
	var ch: CharacterData = get_selected_character()
	if ch == null:
		return
	if ch.secondary_weapon_id == &"cinder_orbit":
		stat_modifiers[&"cinder_orbit_rank"] = 1.0
		upgrade_ranks[&"cinder_orbit"] = 1
	elif ch.secondary_weapon_id == &"sanctuary_nova":
		stat_modifiers[&"sanctuary_nova_rank"] = 1.0
		upgrade_ranks[&"sanctuary_nova"] = 1


func _trigger_next_level_up() -> void:
	_current_choices = roll_upgrade_choices(3)
	if _current_choices.is_empty():
		_pending_level_ups = 0
		return
	AudioManager.play_sfx(&"level_up", 0.0)
	EventBus.player_leveled_up.emit(level, _current_choices)
