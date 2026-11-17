extends Node2D
## Experimental batches for the current NightWorld ground-order contract.

@export var enabled: bool = false:
	set(value):
		enabled = value
		if not enabled:
			_restore_originals()
@export var points: PackedVector2Array = PackedVector2Array()
@export_node_path("Node2D") var pool_path: NodePath
@export_node_path("Node2D") var hero_path: NodePath
@export_node_path("Node2D") var trail_path: NodePath

var pool: Node2D
var hero: Node2D
var trail: Node2D
var actors: Array[ShadowEnemy] = []
var ordered: Array[ShadowEnemy] = []
var batches: Array[MultiMeshInstance2D] = []
var counts: PackedInt32Array = PackedInt32Array([0, 0, 0])
var original_layers: Dictionary[int, int] = {}
var contract_reason: String = "unbound"
var runtime_reason: String = ""
var processed_frames: int = 0
var batched_frames: int = 0
var fallback_frames: int = 0
var fallback_counts: Dictionary[String, int] = {
	"contract": 0, "pool": 0, "near_anchor": 0, "near_enemy": 0}
var _sort_y: Dictionary[int, float] = {}
var _sort_callable: Callable
var _audit_pending: bool = false


func _ready() -> void:
	if not pool_path.is_empty():
		call_deferred("_bind_paths")


func _exit_tree() -> void:
	_restore_originals()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		_restore_originals()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_restore_originals()


func _bind_paths() -> void:
	if pool == null:
		bind(get_node(pool_path) as Node2D, get_node(hero_path) as Node2D,
			get_node(trail_path) as Node2D)


func bind(actor_pool: Node2D, hero_anchor: Node2D, trail_anchor: Node2D) -> void:
	assert(pool == null, "Shadow batch binding is once per scene instance")
	pool = actor_pool
	hero = hero_anchor
	trail = trail_anchor
	for child: Node in pool.get_children():
		if child is ShadowEnemy:
			var actor: ShadowEnemy = child as ShadowEnemy
			actors.append(actor)
			original_layers[actor.get_instance_id()] = actor.shadow.visibility_layer
			_sort_y[actor.get_instance_id()] = 0.0
	ordered.resize(actors.size())
	_sort_callable = _before
	for child: Node in get_children():
		batches.append(child as MultiMeshInstance2D)
	var mesh: ArrayMesh = batches[0].multimesh.mesh as ArrayMesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(points)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for batch: MultiMeshInstance2D in batches:
		batch.multimesh.use_custom_data = true
		batch.multimesh.instance_count = actors.size()
		batch.multimesh.visible_instance_count = 0
	get_tree().tree_changed.connect(_tree_changed)
	audit_contract()
	sync()


func _tree_changed() -> void:
	if not _audit_pending:
		_audit_pending = true
		call_deferred("audit_contract")


func audit_contract() -> void:
	_audit_pending = false
	contract_reason = _contract_failure()


func _contract_failure() -> String:
	var world: Node2D = get_parent() as Node2D
	if (world == null or pool.get_parent() != world or hero.get_parent() != world
			or trail.get_parent() != world):
		return "Expected sibling world anchors"
	if (not world.y_sort_enabled or not pool.y_sort_enabled or not y_sort_enabled
			or hero.y_sort_enabled or trail.y_sort_enabled):
		return "Unexpected Y-sort boundary"
	if not (trail.get_index() < get_index() and get_index() < pool.get_index()
			and pool.get_index() < hero.get_index()):
		return "Expected Trail, batches, EnemyPool, Hero scene order"
	if pool.get_child_count() != actors.size():
		return "Pool grew or contains an unregistered child"
	if pool.transform != Transform2D.IDENTITY or transform != Transform2D.IDENTITY:
		return "Expected identity pool and batch transforms"
	if pool.modulate != Color.WHITE:
		return "Unsupported pool modulation"
	for actor: ShadowEnemy in actors:
		var shadow: Polygon2D = actor.shadow
		if (actor.y_sort_enabled or shadow.polygon != points or shadow.offset != Vector2.ZERO
				or shadow.texture != null or shadow.material != null or shadow.antialiased
				or shadow.z_index != -1 or shadow.z_as_relative):
			return "Unsupported original shadow geometry or canvas state"
	# Audit only on binding/structural changes, never traverse the tree per frame.
	for node: Node in world.find_children("*", "CanvasItem", true, false):
		var item: CanvasItem = node as CanvasItem
		if _absolute_z(item) != -1:
			continue
		if (item == trail or trail.is_ancestor_of(item) or hero.is_ancestor_of(item)
				or pool.is_ancestor_of(item) or is_ancestor_of(item)):
			continue
		return "Unregistered z=-1 canvas item: " + str(world.get_path_to(item))
	return ""


func _absolute_z(item: CanvasItem) -> int:
	var result: int = item.z_index
	var current: CanvasItem = item
	while current.z_as_relative and current.get_parent() is CanvasItem:
		current = current.get_parent() as CanvasItem
		result = clampi(result + current.z_index, -4096, 4096)
	return result


func _process(_delta: float) -> void:
	if pool != null:
		sync()
		if enabled and is_visible_in_tree():
			processed_frames += 1
			if runtime_reason.is_empty():
				batched_frames += 1
			elif fallback_counts.has(runtime_reason):
				fallback_frames += 1
				fallback_counts[runtime_reason] += 1


func sync() -> void:
	counts.fill(0)
	runtime_reason = ""
	var supported: bool = enabled and contract_reason.is_empty() and is_inside_tree()
	supported = supported and is_visible_in_tree() and process_mode != Node.PROCESS_MODE_DISABLED
	if not supported:
		runtime_reason = "contract" if not contract_reason.is_empty() else "inactive"
		_restore_originals()
		return
	if pool.get_child_count() != actors.size():
		runtime_reason = "pool"
		_restore_originals()
		return
	var active_count: int = 0
	var hero_y: float = hero.position.y
	var trail_y: float = trail.position.y
	for actor: ShadowEnemy in actors:
		if actor.alive and actor.is_visible_in_tree() and actor.shadow.visible:
			_sort_y[actor.get_instance_id()] = actor.position.y
			ordered[active_count] = actor
			active_count += 1
	for index: int in range(active_count, ordered.size()):
		ordered[index] = null
	ordered.sort_custom(_sort_callable)
	for index: int in range(active_count):
		var y: float = _sort_y[ordered[index].get_instance_id()]
		if _ambiguous(y, hero_y) or _ambiguous(y, trail_y):
			runtime_reason = "near_anchor"
			_restore_originals()
			return
		if (index > 0 and _ambiguous(y, _sort_y[ordered[index - 1].get_instance_id()])
				and not _same_shadow_factors(ordered[index], ordered[index - 1])):
			runtime_reason = "near_enemy"
			_restore_originals()
			return
	for actor: ShadowEnemy in actors:
		actor.shadow.visibility_layer = 0
	for index: int in range(active_count):
		var actor: ShadowEnemy = ordered[index]
		var y: float = _sort_y[actor.get_instance_id()]
		var group: int = int(y >= trail_y) + int(y > hero_y)
		var batch: MultiMeshInstance2D = batches[group]
		if counts[group] == 0:
			batch.position = actor.position
		var shadow: Polygon2D = actor.shadow
		var relative: Transform2D = (batch.global_transform.affine_inverse()
			* shadow.global_transform)
		batch.multimesh.set_instance_transform_2d(counts[group], relative)
		batch.multimesh.set_instance_color(counts[group],
			shadow.modulate * shadow.self_modulate * actor.modulate)
		batch.multimesh.set_instance_custom_data(counts[group], _polygon_color(shadow.color))
		counts[group] += 1
	for index: int in range(batches.size()):
		batches[index].multimesh.visible_instance_count = counts[index]


func _ambiguous(a: float, b: float) -> bool:
	# Conservative guard around the engine's approximate-Y comparison.
	# Exact ties preserve original sibling order; unequal near ties use original polygons.
	return a != b and absf(a - b) <= maxf(maxf(absf(a), absf(b)), 1.0) * 0.00002


func _restore_originals() -> void:
	counts.fill(0)
	for actor: ShadowEnemy in actors:
		if is_instance_valid(actor) and is_instance_valid(actor.shadow):
			actor.shadow.visibility_layer = original_layers[actor.get_instance_id()]
	for batch: MultiMeshInstance2D in batches:
		if is_instance_valid(batch):
			batch.multimesh.visible_instance_count = 0


func _before(a: ShadowEnemy, b: ShadowEnemy) -> bool:
	if a == null:
		return false
	if b == null:
		return true
	var ay: float = _sort_y[a.get_instance_id()]
	var by: float = _sort_y[b.get_instance_id()]
	if ay == by:
		return a.get_index() < b.get_index()
	return ay < by


func _polygon_color(value: Color) -> Color:
	# Exact byte-valued payload survives Compatibility's half-precision instance data.
	return Color(floorf(value.r * 255.0), floorf(value.g * 255.0),
		floorf(value.b * 255.0), floorf(value.a * 255.0))


func _same_shadow_factors(a: ShadowEnemy, b: ShadowEnemy) -> bool:
	return (a.shadow.color == b.shadow.color
		and a.shadow.modulate == b.shadow.modulate
		and a.shadow.self_modulate == b.shadow.self_modulate
		and a.modulate == b.modulate)
