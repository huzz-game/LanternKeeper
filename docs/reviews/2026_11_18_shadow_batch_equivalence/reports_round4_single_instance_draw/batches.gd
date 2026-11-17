extends Node2D
## Experimental ordered shadow batches. Isolated visual-equivalence probe only.

const SINGLE_BATCH: PackedScene = preload("res://tools/shadow_batch_probe/single_batch.tscn")

@export var enabled: bool = false
@export var points: PackedVector2Array = PackedVector2Array()

var pool: Node2D
var hero: Node2D
var trail: Node2D
var actors: Array[Node2D] = []
var ordered: Array[Node2D] = []
var batches: Array[MultiMeshInstance2D] = []
var counts: PackedInt32Array = PackedInt32Array([0, 0, 0])
var original_layers: Dictionary[int, int] = {}


func bind(actor_pool: Node2D, hero_anchor: Node2D, trail_anchor: Node2D) -> void:
	pool = actor_pool
	hero = hero_anchor
	trail = trail_anchor
	for child: Node in pool.get_children():
		if child is ShadowEnemy:
			var actor: Node2D = child as Node2D
			actors.append(actor)
			original_layers[actor.get_instance_id()] = actor.get_node("Shadow").visibility_layer
	for child: Node in get_children():
		batches.append(child as MultiMeshInstance2D)
	for index: int in range(actors.size() - batches.size()):
		var item: MultiMeshInstance2D = SINGLE_BATCH.instantiate() as MultiMeshInstance2D
		add_child(item)
		batches.append(item)
	counts.resize(batches.size())
	var mesh: ArrayMesh = batches[0].multimesh.mesh as ArrayMesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(points)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for batch: MultiMeshInstance2D in batches:
		batch.multimesh.mesh = mesh
		batch.multimesh.instance_count = actors.size()
		batch.multimesh.visible_instance_count = 0
	sync()


func _process(_delta: float) -> void:
	if pool != null:
		sync()


func sync() -> void:
	ordered.clear()
	counts.fill(0)
	for actor: Node2D in actors:
		var shadow: Polygon2D = actor.get_node("Shadow") as Polygon2D
		shadow.visibility_layer = 0 if enabled else original_layers[actor.get_instance_id()]
		if enabled and actor.alive and actor.is_visible_in_tree() and shadow.visible:
			ordered.append(actor)
	ordered.sort_custom(_before)
	for actor: Node2D in ordered:
		var y: float = to_local(actor.global_position).y
		var hero_y: float = to_local(hero.global_position).y
		var trail_y: float = to_local(trail.global_position).y
		# The trail precedes EnemyPool; Hero follows it at equal Y in NightWorld.
		var after_trail: bool = y > trail_y or is_equal_approx(y, trail_y)
		var after_hero: bool = y > hero_y and not is_equal_approx(y, hero_y)
		var group: int = ordered.find(actor)
		assert(after_trail or not after_trail or after_hero)
		var batch: MultiMeshInstance2D = batches[group]
		if counts[group] == 0:
			batch.position = to_local(actor.global_position)
		var shadow: Polygon2D = actor.get_node("Shadow") as Polygon2D
		var relative: Transform2D = batch.global_transform.affine_inverse() * shadow.global_transform
		batch.multimesh.set_instance_transform_2d(counts[group], relative)
		batch.multimesh.set_instance_color(counts[group],
			_polygon_color(shadow.color) * shadow.modulate * shadow.self_modulate * actor.modulate)
		counts[group] += 1
	for index: int in range(batches.size()):
		batches[index].multimesh.visible_instance_count = counts[index]


func _before(a: Node2D, b: Node2D) -> bool:
	var ay: float = to_local(a.global_position).y
	var by: float = to_local(b.global_position).y
	if is_equal_approx(ay, by):
		return a.get_index() < b.get_index()
	return ay < by


func _polygon_color(value: Color) -> Color:
	return Color(floorf(value.r * 255.0) / 255.0, floorf(value.g * 255.0) / 255.0,
		floorf(value.b * 255.0) / 255.0, floorf(value.a * 255.0) / 255.0)
