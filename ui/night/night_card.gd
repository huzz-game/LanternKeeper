class_name NightCard
extends Button
## 卡片只展示数据并发出选择意图。

signal selected(id: String)

const PORTRAITS: Dictionary[String, Texture2D] = {
	"ah_ying": preload("res://entities/player/ah_ying/ah_ying.png"),
	"hua_ling": preload("res://entities/player/ah_ying/hua_ling_portrait.tres"),
	"xing_chuan": preload("res://entities/player/ah_ying/xing_chuan_portrait.tres"),
	"tong_hu": preload("res://entities/player/ah_ying/tong_hu_portrait.tres"),
}

var entry_id: String = ""
var _motion: Tween
var _selection: bool = false


func setup(id: String, heading: String, body: String, available: bool = true) -> void:
	entry_id = id
	icon = PORTRAITS.get(id, null)
	text = heading + "\n\n" + body
	disabled = not available
	tooltip_text = body
	_selection = false
	modulate = Color.WHITE
	scale = Vector2.ONE


func set_art(id: String) -> void:
	var art: Texture2D = NightIcons.texture_for(id)
	if art != null:
		icon = art


func reveal(delay: float) -> void:
	if _motion != null:
		_motion.kill()
	pivot_offset = size * 0.5
	modulate.a = 0.0
	scale = Vector2(0.08, 0.94)
	_motion = create_tween().set_ignore_time_scale(true)
	_motion.tween_interval(delay)
	_motion.tween_property(self, "modulate:a", 1.0, 0.12)
	_motion.parallel().tween_property(self, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_focus_entered() -> void:
	if _selection or disabled:
		return
	if _motion != null:
		_motion.kill()
	pivot_offset = size * 0.5
	_motion = create_tween().set_ignore_time_scale(true)
	_motion.tween_property(self, "scale", Vector2(1.035, 1.035), 0.14)
	modulate.a = 1.0


func _on_focus_exited() -> void:
	if _selection:
		return
	if _motion != null:
		_motion.kill()
	_motion = create_tween().set_ignore_time_scale(true)
	_motion.tween_property(self, "scale", Vector2.ONE, 0.14)


func _on_pressed() -> void:
	if _selection:
		return
	_selection = true
	if _motion != null:
		_motion.kill()
	_motion = create_tween().set_ignore_time_scale(true)
	_motion.tween_property(self, "scale", Vector2(0.93, 0.93), 0.07)
	_motion.tween_property(self, "modulate", Color(1.0, 0.86, 0.56, 0.1), 0.1)
	await _motion.finished
	selected.emit(entry_id)
