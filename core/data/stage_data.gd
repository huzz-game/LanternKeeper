class_name StageData
extends Resource
## 关卡与刷怪节律配置资源。

@export var id: StringName = &"graveyard"
@export var display_name: String = "静默墓园"
@export var victory_time: float = 180.0
@export var arena_half_size: Vector2 = Vector2(1100.0, 1100.0)
@export var base_spawn_interval: float = 1.35
@export var min_spawn_interval: float = 0.40
@export var bat_unlock_time: float = 30.0
