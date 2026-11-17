class_name EnemyData
extends Resource
## 敌人属性配置资源：支持暗处加速、蚀光吸油与 Boss 冲锋机制。

@export var id: StringName = &"slime"
@export var display_name: String = "幽暗史莱姆"
@export var max_health: int = 24
@export var move_speed: float = 58.0
@export var contact_damage: int = 10
@export var xp_value: int = 5
@export var fuel_value: float = 6.0
@export var tint_color: Color = Color(0.55, 0.85, 0.55, 1.0)
@export var visual_scale: float = 1.0
@export var dark_speed_multiplier: float = 1.0
@export var fuel_drain_on_hit: float = 0.0
@export var is_boss: bool = false
@export var charge_interval: float = 0.0
@export var charge_speed_multiplier: float = 2.2
