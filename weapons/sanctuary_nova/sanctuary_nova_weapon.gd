class_name SanctuaryNovaWeapon
extends Node2D
## 光圈脉冲武器【净火圣环】：周期性对光圈内全体敌人释放净化冲击波，满级进化为【破晓极光】。

signal nova_pulsed(hit_count: int, evolved: bool)

const WAVE_SEGMENTS: int = 28

@export var weapon_data: WeaponData

var pulse_radius: float = 200.0

@onready var _pulse_timer: Timer = $PulseTimer
@onready var _wave_line: Line2D = $WaveLine


func _ready() -> void:
	_rebuild_wave_points(pulse_radius)
	apply_stats()


func set_target_range(light_radius: float) -> void:
	pulse_radius = maxf(64.0, light_radius * 0.92)
	_rebuild_wave_points(pulse_radius)


func apply_stats() -> void:
	var rank: int = roundi(GameState.get_stat(&"sanctuary_nova_rank", 0.0))
	if rank <= 0:
		visible = false
		if _pulse_timer != null:
			_pulse_timer.stop()
		return
	visible = true
	var evolved: bool = GameState.is_weapon_evolved(&"sanctuary_nova")
	var base_cd: float = weapon_data.cooldown if weapon_data != null else 2.2
	var speed_bonus: float = GameState.get_stat(&"attack_speed_bonus", 0.0)
	var rank_reduction: float = float(rank - 1) * 0.12 + (0.35 if evolved else 0.0)
	var eff_cd: float = maxf(0.55, base_cd / (1.0 + maxf(0.0, speed_bonus + rank_reduction)))
	if _pulse_timer != null:
		_pulse_timer.wait_time = eff_cd
		if _pulse_timer.is_stopped():
			_pulse_timer.start()


func _on_pulse_timer_timeout() -> void:
	var rank: int = roundi(GameState.get_stat(&"sanctuary_nova_rank", 0.0))
	if rank <= 0 or not GameState.is_run_active:
		return
	var evolved: bool = GameState.is_weapon_evolved(&"sanctuary_nova")
	var base_dmg: int = weapon_data.base_damage if weapon_data != null else 15
	var dmg_bonus: int = roundi(GameState.get_stat(&"damage_bonus", 0.0))
	var final_dmg: int = maxi(1, roundi(float(base_dmg + dmg_bonus + (rank - 1) * 5) * (1.8 if evolved else 1.0)))
	var hits: int = _damage_enemies_in_pulse(final_dmg)
	_play_pulse_visual(evolved)
	nova_pulsed.emit(hits, evolved)


func _damage_enemies_in_pulse(damage: int) -> int:
	var hits: int = 0
	var max_dist_sq: float = pulse_radius * pulse_radius
	var origin: Vector2 = global_position
	for candidate in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := candidate as Node2D
		if enemy == null or not enemy.visible:
			continue
		if enemy.has_method(&"is_alive") and not bool(enemy.call(&"is_alive")):
			continue
		if origin.distance_squared_to(enemy.global_position) > max_dist_sq:
			continue
		var hurtbox: Hurtbox = enemy.get_node_or_null("Hurtbox") as Hurtbox
		if hurtbox != null and hurtbox.take_hit(damage) > 0:
			hits += 1
	return hits


func _play_pulse_visual(evolved: bool) -> void:
	if _wave_line == null or not is_inside_tree():
		return
	_wave_line.visible = true
	_wave_line.scale = Vector2(0.25, 0.25)
	_wave_line.default_color = (
		Color(0.65, 0.96, 1.0, 0.92) if evolved else Color(1.0, 0.86, 0.42, 0.85)
	)
	var tween: Tween = create_tween()
	tween.tween_property(_wave_line, "scale", Vector2.ONE, 0.24)
	tween.tween_callback(_hide_wave_line)


func _hide_wave_line() -> void:
	if _wave_line != null:
		_wave_line.visible = false


func _rebuild_wave_points(radius: float) -> void:
	if _wave_line == null:
		return
	var pts := PackedVector2Array()
	pts.resize(WAVE_SEGMENTS + 1)
	for i in range(WAVE_SEGMENTS + 1):
		var angle: float = TAU * float(i) / float(WAVE_SEGMENTS)
		pts[i] = Vector2(cos(angle) * radius, sin(angle) * radius)
	_wave_line.points = pts
