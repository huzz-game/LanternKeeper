class_name WorldVfxLayer
extends Node2D
## 场景优先预置的地面 Shader 特效层：承接暗雾瘴气池、敌方/首领符文充能预警与星隙涡旋，
## 运行时零 Node.new() 分配，彻底取代裸 draw_circle / draw_arc。

var _hazard_slots: Array[Sprite2D] = []
var _telegraph_slots: Array[Sprite2D] = []
var _rift_slots: Array[Sprite2D] = []

@onready var _hazards_root: Node2D = $Hazards
@onready var _telegraphs_root: Node2D = $Telegraphs
@onready var _rifts_root: Node2D = $Rifts


func _ready() -> void:
	for child: Node in _hazards_root.get_children():
		var sp: Sprite2D = child as Sprite2D
		if sp != null:
			_hazard_slots.append(sp)
	for child: Node in _telegraphs_root.get_children():
		var sp: Sprite2D = child as Sprite2D
		if sp != null:
			_telegraph_slots.append(sp)
	for child: Node in _rifts_root.get_children():
		var sp: Sprite2D = child as Sprite2D
		if sp != null:
			_rift_slots.append(sp)


func clear_all() -> void:
	for sp: Sprite2D in _hazard_slots:
		sp.visible = false
	for sp: Sprite2D in _telegraph_slots:
		sp.visible = false
	for sp: Sprite2D in _rift_slots:
		sp.visible = false


func sync_hazards(hazards: Array[Dictionary], max_duration: float) -> void:
	var count: int = mini(hazards.size(), _hazard_slots.size())
	for i: int in range(_hazard_slots.size()):
		var sp: Sprite2D = _hazard_slots[i]
		if i >= count:
			sp.visible = false
			continue
		var h: Dictionary = hazards[i]
		var h_pos: Vector2 = h["position"]
		var h_rad: float = float(h["radius"])
		var fade: float = clampf(float(h["left"]) / maxf(0.1, max_duration), 0.18, 1.0)
		sp.visible = true
		sp.position = h_pos
		sp.scale = Vector2.ONE * (h_rad * 2.55 / 192.0)
		var mat: ShaderMaterial = sp.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"alpha_fade", fade)


func sync_telegraphs(items: Array[Dictionary]) -> void:
	var count: int = mini(items.size(), _telegraph_slots.size())
	for i: int in range(_telegraph_slots.size()):
		var sp: Sprite2D = _telegraph_slots[i]
		if i >= count:
			sp.visible = false
			continue
		var item: Dictionary = items[i]
		var center: Vector2 = item["position"]
		var rad: float = float(item["radius"])
		var prog: float = clampf(float(item["progress"]), 0.0, 1.0)
		var tint: Color = item["tint"]
		var mode: int = int(item.get("mode", 0))
		sp.visible = true
		sp.position = center
		sp.scale = Vector2.ONE * (rad * 2.65 / 256.0)
		var mat: ShaderMaterial = sp.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"progress", prog)
			mat.set_shader_parameter(&"tint_color", tint)
			mat.set_shader_parameter(&"telegraph_mode", mode)
			mat.set_shader_parameter(&"cone_angle", float(item.get("angle", 0.0)))
			mat.set_shader_parameter(&"cone_half_span", float(item.get("half_span", 0.95)))


func sync_rifts(rifts: Array[Dictionary]) -> void:
	var count: int = mini(rifts.size(), _rift_slots.size())
	for i: int in range(_rift_slots.size()):
		var sp: Sprite2D = _rift_slots[i]
		if i >= count:
			sp.visible = false
			continue
		var r: Dictionary = rifts[i]
		var r_pos: Vector2 = r["position"]
		var r_rad: float = float(r["radius"])
		var prog: float = 1.0 - clampf(float(r["left"]) / 0.42, 0.0, 1.0)
		sp.visible = true
		sp.position = r_pos
		sp.scale = Vector2.ONE * (r_rad * 2.15 / 64.0)
		var mat: ShaderMaterial = sp.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"progress", prog * 0.85)
