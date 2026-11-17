class_name Health
extends Node
## 可复用生命值组件：管理当前/最大生命值、受击无敌窗口及状态变更信号。

signal health_changed(current: int, maximum: int)
signal damaged(amount: int, current: int)
signal healed(amount: int, current: int)
signal died

@export var max_health: int = 100
@export var invulnerability_time: float = 0.0

var current_health: int = 0

var _invulnerable_for: float = 0.0


func _ready() -> void:
	current_health = max_health
	set_process(false)


func _process(delta: float) -> void:
	_invulnerable_for = maxf(_invulnerable_for - delta, 0.0)
	if _invulnerable_for <= 0.0:
		set_process(false)


func is_alive() -> bool:
	return current_health > 0


func is_invulnerable() -> bool:
	return _invulnerable_for > 0.0


func apply_damage(amount: int) -> bool:
	if amount <= 0 or not is_alive() or is_invulnerable():
		return false
	current_health = maxi(current_health - amount, 0)
	if invulnerability_time > 0.0 and current_health > 0:
		_invulnerable_for = invulnerability_time
		set_process(true)
	damaged.emit(amount, current_health)
	health_changed.emit(current_health, max_health)
	if current_health == 0:
		died.emit()
	return true


func heal(amount: int) -> void:
	if amount <= 0 or not is_alive():
		return
	current_health = mini(current_health + amount, max_health)
	healed.emit(amount, current_health)
	health_changed.emit(current_health, max_health)


func reset(new_max: int = -1) -> void:
	if new_max > 0:
		max_health = new_max
	current_health = max_health
	_invulnerable_for = 0.0
	set_process(false)
	health_changed.emit(current_health, max_health)


func ratio() -> float:
	if max_health <= 0:
		return 0.0
	return float(current_health) / float(max_health)
