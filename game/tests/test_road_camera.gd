extends SceneTree

func _init() -> void:
	var model := PropBatch.shape("roadside", "camera")
	var camera := preload("res://scripts/road_camera.gd").new()
	camera.mount(model)
	var errors := []
	if camera.mesh.get_faces().size() + camera.head.mesh.get_faces().size() != model.get_faces().size():
		errors.append("missing triangles")
	for point in camera.head.mesh.get_faces():
		if point.y < 4.09 or (point.y < 4.78 and Vector2(point.x, point.z).length() < 0.12):
			errors.append("moving pole")
			break
	camera.track(1.0, Vector3(-9, 2, 20))
	if camera.head.basis.z.dot(Vector3(-9, -2.55, 19.54).normalized()) < 0.99 or camera.basis != Basis.IDENTITY:
		errors.append("missed target")
	if not camera.track(0.5, Vector3(-9, 2, 4)) or not camera.flashing():
		errors.append("no flash")
	if camera.track(0.02, Vector3(-9, 2, 4)):
		errors.append("duplicate ticket during flash")
	camera.track(0.5, Vector3(-9, 2, 3))
	if camera.flashing():
		errors.append("repeat flash")
	camera.track(2.0, Vector3(-9, 2, -50))
	if absf(camera.head.rotation.y) > 0.6:
		errors.append("stuck")
	if not camera.track(1.0, Vector3(-9, 2, 9)):
		errors.append("missed next pass")
	camera.free()
	print("Camera failures ", errors)
	quit(0 if errors.is_empty() else 1)
