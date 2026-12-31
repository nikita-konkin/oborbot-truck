extends SceneTree
## Проверяет посадку колёс, кабины и выход света через штатную оптику.

const Fleet := preload("res://scripts/fleet.gd")
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor.add_child(shape)
	root.add_child(floor)
	var truck := TruckController.new()
	root.add_child(truck)
	var trailer := TrailerController.new()
	root.add_child(trailer)
	trailer.set_active(false)
	var indices := OS.get_cmdline_user_args()
	for index in range(Fleet.FIRST, TruckController.VEHICLES.size()):
		if not indices.is_empty() and not str(index) in indices:
			continue
		var spec: Dictionary = TruckController.VEHICLES[index]
		if not ResourceLoader.exists(spec.path):
			_check(false, spec.name + " missing scene")
			continue
		truck.setup_vehicle(index)
		truck.teleport(Vector3(0, 0.12, 0), 0.0)
		truck.set_test_controls(0, 0, true)
		await process_frame
		var car := truck._visual
		var lamps := truck._lamps
		_check(car.has_node("Headlamp") and car.has_node("RearLamp"), spec.name + " missing lamp sockets")
		_check(lamps.head.z < 0 and lamps.tail.z > 0, spec.name + " inverted light sockets")
		_check(truck._wheels.all(func(w) -> bool: return absf(w.radius - w.rest_pos.y) < 0.003), spec.name + " tyre height differs")
		_check(truck._wheels.filter(func(w) -> bool: return w.driven).size() == int(spec.drive.right(1)), spec.name + " incorrect driven axles")
		_check(truck.has_fifth_wheel() == (index in [16, 18, 19]), spec.name + " incorrect tractor equipment")
		_check(truck._chassis_collider.shape.size.is_equal_approx(spec["size"]), spec.name + " wrong chassis dimensions")
		for side in [-1.0, 1.0]:
			var light := lamps.head_transform(side)
			var blocked := _occluder(car, light.origin, light.origin - light.basis.z * 1.0)
			_check(blocked.is_empty(), spec.name + " beam passes through " + blocked)
		lamps.set_state(false, true)
		_check(lamps._fog.get_shader_parameter("energy") == 0.0 and lamps._head_glow.get_shader_parameter("energy") == 0.0, spec.name + " running lights stayed on")
		_check(lamps._tail_glow.get_shader_parameter("energy") > 0.0, spec.name + " brake lights stayed dark")
		lamps.set_state(true, false)
		_check(lamps._head_glow.get_shader_parameter("energy") > 0.0, spec.name + " headlamps stayed dark")
		if truck.has_fifth_wheel():
			_check(trailer.couple_to(truck), spec.name + " failed to couple")
		for i in 95:
			await physics_frame
		var gap := truck.measure_wheel_ground_gap()
		_check(gap >= 0.0 and gap < 0.015 and truck._wheels.all(func(w) -> bool: return w.ray.is_colliding()), spec.name + " failed suspension contact")
		if truck.has_fifth_wheel():
			var hitch := truck.get_fifth_wheel_global_position().distance_to(trailer.get_kingpin_global_position())
			var rear := trailer.measure_wheel_ground_gap()
			_check(hitch < 0.05 and rear >= 0.0 and rear < 0.015, spec.name + " trailer did not settle on fifth wheel")
			trailer.uncouple()
			trailer.set_active(false)
		truck.set_test_controls(1, 0, false)
		for i in 50:
			await physics_frame
		_check(truck.speed_kmh > 2.0, spec.name + " cannot accelerate")
		print("Fleet ", index, " ", spec.name, " ", lamps.head, " gap ", gap, " speed ", truck.speed_kmh)
	trailer.queue_free()
	floor.queue_free()
	truck.queue_free()
	await process_frame
	print("Fleet failures ", failures)
	quit(1 if failures else 0)


func _occluder(car: Node3D, source: Vector3, target: Vector3) -> String:
	for child in car.get_children():
		if not child is MeshInstance3D:
			continue
		var part := child as MeshInstance3D
		var a := part.transform.affine_inverse() * source
		var b := part.transform.affine_inverse() * target
		if part.get_aabb().intersects_segment(a, b) == null:
			continue
		for surface in part.mesh.get_surface_count():
			var data := part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for i in range(0, order.size(), 3):
				if Geometry3D.segment_intersects_triangle(a, b, points[order[i]], points[order[i+1]], points[order[i+2]]) != null:
					return str(part.name, "/", part.mesh.surface_get_material(surface).resource_name)
	return ""


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
