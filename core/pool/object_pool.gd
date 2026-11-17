class_name ObjectPool
extends Node
## 树内驻留式对象池。预热后的节点保持在目标容器内，避免物理回调 remove_child 与孤儿节点泄漏。

@export var scene: PackedScene
@export var initial_size: int = 16
@export var grow: bool = true
@export var container_path: NodePath = ^""

var _free: Array[Node] = []
var _in_use: Array[Node] = []
var _container: Node = null


func _ready() -> void:
	if not container_path.is_empty():
		_container = get_node_or_null(container_path)
	if _container == null:
		_container = self
	if scene != null and initial_size > 0:
		prewarm(initial_size)


func prewarm(count: int) -> void:
	if scene == null:
		push_error("ObjectPool '%s': scene is null." % name)
		return
	if _container == null:
		_container = self
	for _i in range(count):
		var node: Node = scene.instantiate()
		_container.add_child(node)
		_deactivate_node(node)
		_free.append(node)


func acquire() -> Node:
	if _free.is_empty():
		if not grow:
			return null
		prewarm(1)
	if _free.is_empty():
		return null
	var node: Node = _free.pop_back()
	_in_use.append(node)
	_activate_node(node)
	return node


func release(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var idx: int = _in_use.find(node)
	if idx == -1:
		return
	_in_use.remove_at(idx)
	_deactivate_node(node)
	_free.append(node)


func release_all() -> void:
	var active_copy: Array[Node] = _in_use.duplicate()
	for node in active_copy:
		release(node)


func free_count() -> int:
	return _free.size()


func in_use_count() -> int:
	return _in_use.size()


func _activate_node(node: Node) -> void:
	# Match release's deferred change so same-frame reuse ends in the newest state.
	node.set_deferred(&"process_mode", Node.PROCESS_MODE_INHERIT)
	if node is CanvasItem:
		(node as CanvasItem).visible = true
	if node.has_method(&"on_pool_acquired"):
		node.call(&"on_pool_acquired")


func _deactivate_node(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).visible = false
	if node.has_method(&"on_pool_released"):
		node.call(&"on_pool_released")
	node.set_deferred(&"process_mode", Node.PROCESS_MODE_DISABLED)
