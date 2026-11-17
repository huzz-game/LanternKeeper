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


func setup(id: String, heading: String, body: String, available: bool = true) -> void:
	entry_id = id
	icon = PORTRAITS.get(id, null)
	text = heading + "\n\n" + body
	disabled = not available
	tooltip_text = body


func _on_pressed() -> void:
	selected.emit(entry_id)
