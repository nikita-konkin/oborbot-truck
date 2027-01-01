extends RefCounted
## Hands freshly built scenery to the GPU in portions, because the render thread on Android has a stack too small for the whole world at once.

var _tree: SceneTree
var _portion: int
var _flush: Callable
var _count := 0


func _init(tree: SceneTree, portion := 200, flush: Callable = RenderingServer.force_draw.bind(false)) -> void:
	_tree = tree
	_portion = portion
	_flush = flush


func open() -> void:
	_tree.root.disable_3d = true
	_tree.node_added.connect(_add)


func close() -> void:
	_tree.node_added.disconnect(_add)
	_flush.call()
	_tree.root.disable_3d = false


func _add(_node: Node) -> void:
	_count += 1
	if _count % _portion == 0:
		_flush.call()
