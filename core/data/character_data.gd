class_name CharacterData
extends Resource
## 守夜人角色配置资源：包含基础属性、初始武器组合与解锁费用。

@export var id: StringName = &"keeper"
@export var display_name: String = "提灯守夜人 · 亚伦"
@export var description: String = "均衡型守夜人，提灯续航稳定，初始携带【提灯光弹】。"
@export var unlock_cost: int = 0
@export var max_health: int = 100
@export var move_speed: float = 185.0
@export var pickup_radius: float = 85.0
@export var base_light_radius: float = 220.0
@export var min_light_radius: float = 90.0
@export var max_fuel: float = 100.0
@export var fuel_decay_per_sec: float = 1.8
@export var starting_weapon_id: StringName = &"lantern_bolt"
@export var secondary_weapon_id: StringName = &""
@export var body_color: Color = Color(0.28, 0.44, 0.72, 1.0)
@export var sprite_texture: Texture2D
@export var sprite_frames: SpriteFrames
