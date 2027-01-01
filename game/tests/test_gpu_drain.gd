extends SceneTree
## Checks that loading hands scenery to the GPU in portions and gives the picture back afterwards.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var portions := [0]
	var script := load("res://scripts/gpu_drain.gd") as GDScript
	if script == null:
		_fail("The loading drain is missing")
		return
	var drain = script.new(self, 7, func() -> void: portions[0] += 1)
	drain.open()
	if not root.disable_3d:
		_fail("Loading did not stop the 3D picture")
		return
	for index in 22:
		root.add_child(Node.new())
	if portions[0] != 3:
		_fail("22 nodes in portions of 7 were not handed over 3 times")
		return
	drain.close()
	if root.disable_3d or portions[0] != 4:
		_fail("Closing did not hand over the rest and restore the picture")
		return
	for index in 9:
		root.add_child(Node.new())
	if portions[0] != 4:
		_fail("A closed drain did not stop counting nodes")
		return
	print("Drain checks passed")
	quit()


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
