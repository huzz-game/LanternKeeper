class_name StageData
extends Resource
## 关卡与波次导演配置资源。

@export var id: StringName = &"graveyard"
@export var display_name: String = "静默墓园"
@export var description: String = "荒芜墓园，适合熟悉提灯视野与明暗机制（灵魂火种 1.0x）。"
@export var stage_scene_path: String = "res://stages/graveyard/graveyard_stage.tscn"
@export var victory_time: float = 180.0
@export var arena_half_size: Vector2 = Vector2(1100.0, 1100.0)
@export var base_spawn_interval: float = 1.35
@export var min_spawn_interval: float = 0.40
@export var bat_unlock_time: float = 25.0
@export var wisp_unlock_time: float = 55.0
@export var boss_spawn_times: PackedFloat32Array = PackedFloat32Array([75.0, 150.0])
@export var ember_reward_multiplier: float = 1.0
