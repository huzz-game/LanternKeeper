class_name CatalystChest
extends Node2D
## 池化地面【遗落古灯】圣物：零磁吸防误触，仅当玩家角色主动走近拾取时根据当前局内进度触发馈赠。

var age: float = 0.0

@onready var _glow: Sprite2D = $GroundGlow
@onready var _motes: CPUParticles2D = $AuraMotes
@onready var _sprite: Sprite2D = $RelicSprite
@onready var _animator: SpriteFrameAnimator = $FrameAnimator


func setup(pos: Vector2) -> void:
	position = pos
	age = 0.0
	visible = true
	if _sprite != null:
		_sprite.position = Vector2(0.0, -24.0)
	if _motes != null:
		_motes.emitting = true
	if _animator != null:
		_animator.reset()


func tick(delta: float, hero_pos: Vector2) -> bool:
	age += delta
	if _animator != null:
		_animator.advance(delta)
	if _sprite != null:
		_sprite.position.y = -24.0 + sin(age * 3.0) * 3.2
	if _glow != null:
		var pulse: float = 1.35 + 0.20 * sin(age * 3.6)
		_glow.scale = Vector2.ONE * pulse
		_glow.modulate.a = 0.42 + 0.12 * sin(age * 4.2)
	return position.distance_squared_to(hero_pos) <= 529.0


func on_pool_acquired() -> void:
	visible = true
	age = 0.0
	if _motes != null:
		_motes.emitting = true


func on_pool_released() -> void:
	visible = false
	age = 0.0
	if _motes != null:
		_motes.emitting = false
