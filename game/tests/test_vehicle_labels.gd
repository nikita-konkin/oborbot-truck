extends SceneTree
## Проверяет, что по углам и в центре каждой наклейки за ней есть борт машины.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for filename in VehicleLabels.SPECS:
		_check(filename, VehicleLabels.SPECS[filename])
	_check("trailer_curtain.glb", VehicleLabels.TRAILER_SPECS.curtain)
	print("Vehicle label failures ", failures)
	quit(int(failures > 0))


func _check(filename: String, spec: Array) -> void:
	var model := load("res://assets/models/vehicles/" + filename).instantiate() as Node3D
	root.add_child(model)
	var surfaces := []
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh != null:
			surfaces.append([part.global_transform, part.mesh.generate_triangle_mesh()])
	model.free()
	var worst := 0.0
	for side in [-1, 1]:
		for height in [-0.48, 0.0, 0.48]:
			for length in [-0.48, 0.0, 0.48]:
				var at := Vector3(side * 3, spec[2] + height * spec[5], spec[3] + length * spec[4])
				var face := 0.0
				for surface in surfaces:
					var frame: Transform3D = surface[0]
					var hit: Dictionary = surface[1].intersect_ray(frame.affine_inverse() * at, frame.basis.inverse() * Vector3(-side, 0, 0))
					if not hit.is_empty():
						face = maxf(face, (frame * hit.position).x * side)
				worst = maxf(worst, absf(spec[1] - face))
	if worst > 0.045:
		failures += 1
		printerr("%s label misses body by %d mm" % [filename, roundi(worst * 1000)])
