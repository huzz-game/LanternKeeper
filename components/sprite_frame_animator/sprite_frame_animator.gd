class_name SpriteFrameAnimator
extends Node
## Advances a SpriteFrames library on an existing Sprite2D; the parent supplies delta.

@export var target: Sprite2D
@export var library: SpriteFrames
@export var fallback_animation: StringName = &"idle"

var _animation: StringName = &""
var _frame_index: int = 0
var _elapsed: float = 0.0
var _locked: bool = false


func _ready() -> void:
	if library != null and target != null:
		set_library(library, fallback_animation)


func set_library(value: SpriteFrames, fallback: StringName = &"idle") -> void:
	library = value
	fallback_animation = fallback
	_animation = &""
	_frame_index = 0
	_elapsed = 0.0
	_locked = false
	if target != null:
		target.hframes = 1
		target.vframes = 1
	_play(fallback_animation)


func set_locomotion(animation: StringName) -> void:
	fallback_animation = animation
	if not _locked:
		_play(animation)


func trigger(animation: StringName) -> bool:
	if library == null or not library.has_animation(animation):
		return false
	_locked = true
	_animation = &""
	_play(animation)
	return true


func advance(delta: float) -> void:
	if library == null or target == null or not library.has_animation(_animation):
		return
	var count: int = library.get_frame_count(_animation)
	if count == 0:
		return
	var speed: float = maxf(0.01, library.get_animation_speed(_animation))
	_elapsed += maxf(0.0, delta)
	var duration: float = maxf(0.001, library.get_frame_duration(_animation, _frame_index) / speed)
	while _elapsed >= duration:
		_elapsed -= duration
		_frame_index += 1
		if _frame_index >= count:
			if library.get_animation_loop(_animation):
				_frame_index = 0
			else:
				_locked = false
				_animation = &""
				_play(fallback_animation)
				return
		duration = maxf(0.001, library.get_frame_duration(_animation, _frame_index) / speed)
		target.texture = library.get_frame_texture(_animation, _frame_index)


func reset() -> void:
	_animation = &""
	_locked = false
	_play(fallback_animation)


func _play(animation: StringName) -> void:
	if library == null or target == null or not library.has_animation(animation):
		return
	if _animation == animation:
		return
	_animation = animation
	_frame_index = 0
	_elapsed = 0.0
	if library.get_frame_count(animation) > 0:
		target.texture = library.get_frame_texture(animation, 0)
