class_name CinderOrbitWeapon
extends Node2D
## 环绕型武器【余烬环刃】：环绕半径随提灯有效半径动态缩放，满级进化为【日冕火轮】。

@export var weapon_data: WeaponData

var orbit_radius: float = 120.0

var _blades: Array[Hitbox] = []
var _visuals: Array[Polygon2D] = []
var _angular_speed: float = 2.8

@onready var _orbit_pivot: Node2D = $OrbitPivot
@onready var _blade_1: Hitbox = $OrbitPivot/Blade1
@onready var _blade_2: Hitbox = $OrbitPivot/Blade2
@onready var _blade_3: Hitbox = $OrbitPivot/Blade3
@onready var _blade_4: Hitbox = $OrbitPivot/Blade4
@onready var _vis_1: Polygon2D = $OrbitPivot/Blade1/BladeVisual
@onready var _vis_2: Polygon2D = $OrbitPivot/Blade2/BladeVisual
@onready var _vis_3: Polygon2D = $OrbitPivot/Blade3/BladeVisual
@onready var _vis_4: Polygon2D = $OrbitPivot/Blade4/BladeVisual


func _ready() -> void:
	_blades = [_blade_1, _blade_2, _blade_3, _blade_4]
	_visuals = [_vis_1, _vis_2, _vis_3, _vis_4]
	apply_stats()


func _physics_process(delta: float) -> void:
	if not GameState.is_run_active or not visible:
		return
	_orbit_pivot.rotation = fposmod(_orbit_pivot.rotation + _angular_speed * delta, TAU)


func set_target_range(light_radius: float) -> void:
	orbit_radius = clampf(light_radius * 0.56, 56.0, 210.0)
	_layout_active_blades()


func apply_stats() -> void:
	var rank: int = roundi(GameState.get_stat(&"cinder_orbit_rank", 0.0))
	if rank <= 0:
		visible = false
		set_physics_process(false)
		for blade in _blades:
			if blade != null:
				blade.set_enabled(false)
		return
	visible = true
	set_physics_process(true)
	var evolved: bool = GameState.is_weapon_evolved(&"cinder_orbit")
	var base_dmg: int = weapon_data.base_damage if weapon_data != null else 10
	var bonus_dmg: int = roundi(GameState.get_stat(&"damage_bonus", 0.0))
	var final_dmg: int = maxi(1, (base_dmg + bonus_dmg + (rank - 1) * 4) * (2 if evolved else 1))
	var speed_bonus: float = GameState.get_stat(&"attack_speed_bonus", 0.0)
	_angular_speed = (2.8 + float(rank - 1) * 0.45) * (1.0 + speed_bonus * 0.5) * (1.55 if evolved else 1.0)
	var blade_color: Color = Color(1.0, 0.94, 0.48, 0.96) if evolved else Color(1.0, 0.52, 0.18, 0.92)
	for i in range(_blades.size()):
		if _blades[i] != null:
			_blades[i].damage = final_dmg
		if _visuals[i] != null:
			_visuals[i].color = blade_color
	_layout_active_blades()


func _layout_active_blades() -> void:
	var rank: int = roundi(GameState.get_stat(&"cinder_orbit_rank", 0.0))
	if rank <= 0 or _blades.is_empty():
		return
	var evolved: bool = GameState.is_weapon_evolved(&"cinder_orbit")
	var active_count: int = 4 if (evolved or rank >= 4) else (3 if rank >= 2 else 2)
	for i in range(_blades.size()):
		var blade: Hitbox = _blades[i]
		if blade == null:
			continue
		if i < active_count:
			var angle: float = TAU * float(i) / float(active_count)
			blade.position = Vector2(cos(angle) * orbit_radius, sin(angle) * orbit_radius)
			blade.rotation = angle + PI * 0.5
			blade.visible = true
			blade.set_enabled(true)
		else:
			blade.visible = false
			blade.set_enabled(false)
