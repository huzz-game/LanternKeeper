class_name GlimmerShot
extends Node2D
## 萤弹、回旋星、蒲公英共用的池化弹体。

var direction: Vector2 = Vector2.RIGHT
var damage: float = 10.0
var speed: float = 400.0
var life: float = 0.0
var age: float = 0.0
var kind: String = "firefly"
var hits: Dictionary[int, bool] = {}

@onready var sprite: Polygon2D = $Sprite
@onready var trail: Line2D = $Trail


func setup(pos: Vector2, dir: Vector2, amount: float, velocity: float, type: String) -> void:
	position = pos
	direction = dir
	damage = amount
	speed = velocity
	kind = type
	life = 1.8 if kind == "star" else 1.0
	age = 0.0
	hits.clear()
	sprite.color = Color(1, 0.82, 0.4) if kind != "dandelion" else Color(0.6, 1, 0.8)
	visible = true


func tick(delta: float, hero_pos: Vector2) -> void:
	age += delta
	life -= delta
	if kind == "star" and age > 0.7:
		direction = position.direction_to(hero_pos)
	position += direction * speed * delta
	sprite.rotation += delta * 10.0
	trail.rotation = direction.angle()


func on_pool_acquired() -> void:
	visible = true


func on_pool_released() -> void:
	visible = false
	hits.clear()
