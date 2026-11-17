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
@export var tide_interval: float = 90.0
@export var ultimate_charge: float = 300.0
@export var characters: Array[Dictionary] = []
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
