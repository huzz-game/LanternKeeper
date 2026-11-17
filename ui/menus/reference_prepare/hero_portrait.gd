class_name ReferenceHeroPortrait
extends Button
## A fixed portrait control. It displays data and emits selection intent only.

signal hero_requested(id: String)

@export var hero_id: String = "ah_ying"

@onready var portrait: TextureRect = $Portrait
@onready var hero_name: Label = $Name
@onready var lock_label: Label = $Lock
@onready var lock_icon: TextureRect = $LockIcon


func _ready() -> void:
	_on_portrait_resized()


func fill(data: Dictionary, texture: Texture2D) -> void:
	hero_id = str(data.get("id", hero_id))
	hero_name.text = str(data.get("name", hero_id))
	portrait.texture = texture
	var owned: bool = bool(data.get("owned", true))
	lock_label.visible = not owned
	lock_icon.visible = not owned
	lock_label.text = "未解锁" if int(data.get("cost", 0)) == 0 \
		else "◇ %d" % int(data.get("cost", 0))
	portrait.modulate = Color.WHITE if owned else Color(0.48, 0.46, 0.58, 1.0)
	set_pressed_no_signal(bool(data.get("selected", false)))
	tooltip_text = "%s · %s\n%s" % [hero_name.text, str(data.get("subtitle", "")),
		str(data.get("passive", ""))]
	if not owned:
		tooltip_text += "\n未解锁" if int(data.get("cost", 0)) == 0 \
			else "\n解锁需要 %d 灯芯碎片" % int(data.get("cost", 0))
	accessibility_name = hero_name.text + ("，未解锁" if not owned else "")
	accessibility_description = tooltip_text


func _on_pressed() -> void:
	hero_requested.emit(hero_id)


func _on_portrait_resized() -> void:
	if is_instance_valid(portrait):
		(portrait.material as ShaderMaterial).set_shader_parameter("rect_size", portrait.size)
