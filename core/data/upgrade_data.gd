class_name UpgradeData
extends Resource
## 局内三选一赐福升级配置资源：支持属性加成、即时回血回油与武器解锁。

@export var id: StringName = &""
@export var title: String = ""
@export var description: String = ""
@export var weight: float = 1.0
@export var stat_key: StringName = &""
@export var stat_delta: float = 0.0
@export var instant_fuel: float = 0.0
@export var instant_heal: int = 0
@export var weapon_unlock_id: StringName = &""
@export var max_rank: int = 4
