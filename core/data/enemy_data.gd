class_name EnemyData
extends Resource
## 敌人静态配置数据（继承自 Resource，数值通过 .tres 驱动）。

@export var id: StringName = &"slime"
@export var display_name: String = "腐化史莱姆"
@export var max_health: int = 24
@export var move_speed: float = 58.0
@export var contact_damage: int = 10
@export var xp_value: int = 5
@export var fuel_value: float = 6.0
@export var tint_color: Color = Color(0.55, 0.85, 0.55, 1.0)
@export var sprite_texture: Texture2D = null
@export var sprite_frames: SpriteFrames = null
@export var dark_speed_multiplier: float = 1.0
@export var fuel_drain_on_hit: float = 0.0
@export var is_boss: bool = false
@export var charge_interval: float = 0.0
@export var charge_speed_multiplier: float = 2.2
@export var eclipse_fuel_drain: float = 0.0
@export var visual_scale: float = 1.0
