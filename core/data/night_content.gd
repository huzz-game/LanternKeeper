class_name NightContent
extends Resource
## 新版灯守的可调内容目录；战斗与经济参数只来自资源。

@export var night_seconds: float = 600.0
@export var arena_size: float = 2048.0
@export var cell_size: float = 32.0
@export var light_radius: float = 200.0
@export var fuel_decay: float = 1.5
@export var flower_refill: float = 3.0
@export var trail_seconds: float = 5.0
@export var loop_min_area: float = 4096.0
@export var loop_damage: float = 30.0
@export var loop_fuel: float = 10.0
@export var max_enemies: int = 180
@export var spawn_interval: float = 1.0
@export var wave_interval_start: float = 7.5
@export var wave_interval_end: float = 4.2
@export var wave_min_count: int = 10
@export var wave_max_count: int = 20
@export var tide_interval: float = 90.0
@export var early_worm_depth: int = 6
@export var early_worm_seconds: float = 60.0
@export var boss_cycle_seconds: float = 3.8
@export var boss_harass_interval: float = 1.9
@export var boss_windup_seconds: float = 1.0
@export var boss_second_phase_ratio: float = 0.5
@export var boss_third_phase_depth: int = 8
@export var boss_third_phase_ratio: float = 0.25
@export var boss_eclipse_seconds: float = 2.0
@export var boss_eclipse_multiplier: float = 0.5
@export var boss_fog_seconds: float = 3.0
@export var boss_fog_radius: float = 160.0
@export var boss_fog_tick_seconds: float = 0.2
@export var boss_ring_count: int = 6
@export var boss_ring_radius: float = 310.0
@export var boss_third_phase_worms: int = 3
@export var ultimate_charge: float = 300.0
@export var active_costs: Dictionary[String, float] = {
	"ah_ying": 20.0, "hua_ling": 15.0, "xing_chuan": 20.0, "tong_hu": 15.0}
@export var active_cooldowns: Dictionary[String, float] = {
	"ah_ying": 8.0, "hua_ling": 7.0, "xing_chuan": 9.0, "tong_hu": 6.0}
@export var ultimate_durations: Dictionary[String, float] = {
	"ah_ying": 6.0, "hua_ling": 1.5, "xing_chuan": 8.0, "tong_hu": 15.0}
@export var flare_boost_seconds: float = 3.0
@export var flare_radius_multiplier: float = 1.3
@export var sun_brightness_multiplier: float = 1.5
@export var meteor_count: int = 24
@export var meteor_damage: float = 90.0
@export var dash_distance: float = 240.0
@export var dash_seconds: float = 0.3
@export var beam_seconds: float = 1.2
@export var seed_root_seconds: float = 1.5
@export var bell_refill_hits: int = 5
@export var bell_refill_fuel: float = 5.0
@export var river_interval: float = 0.12
@export var sunwheel_count: int = 10
@export var art_rank_power_gain: float = 0.35
@export var awakened_power_multiplier: float = 1.8
@export var awakened_cooldown_multiplier: float = 0.55
@export var ribbon_power_gain: float = 0.1
@export var bell_cooldown_reduction: float = 0.06
@export var bottle_experience_gain: float = 0.18
@export var barrier_recharge_delay: float = 6.0
@export var constellation_fraction: float = 0.6
@export var beacon_base_limit: int = 3
@export var beacon_lifetime: float = 12.0
@export var beacon_leyline_seconds: float = 3.0
@export var beacon_cooldown_refund: float = 0.6
@export var shadow_core_lifetime: float = 9.0
@export var shadow_core_vacuum_radius: float = 180.0
@export var moth_windup_seconds: float = 0.45
@export var moth_dash_seconds: float = 0.38
@export var moth_dash_speed: float = 420.0
@export var bat_shot_interval: float = 2.6
@export var bat_shot_speed: float = 260.0
@export var abyss_orb_speed: float = 235.0
@export var elite_attack_range: float = 640.0
@export var shield_charge_speed: float = 350.0
@export var hazard_windup_seconds: float = 0.6
@export var hazard_duration: float = 3.5
@export var hazard_radius: float = 68.0
@export var shield_front_multiplier: float = 0.25
@export var shield_cleave_windup: float = 0.75
@export var elite_pulse_windup: float = 0.65
@export var elite_pulse_radius: float = 170.0
@export var tong_hu_shield_cooldown: float = 10.0
@export var hua_ling_step_distance: float = 260.0
@export var characters: Array[Dictionary] = []
@export var signatures: Array[Dictionary] = []
@export var arts: Array[Dictionary] = []
@export var wicks: Array[Dictionary] = []
@export var enemies: Array[Dictionary] = []
@export var buildings: Array[Dictionary] = []
@export var maps: Array[Dictionary] = []


func find_entry(entries: Array[Dictionary], id: String) -> Dictionary:
	for entry: Dictionary in entries:
		if str(entry.get("id", "")) == id:
			return entry
	return {}
