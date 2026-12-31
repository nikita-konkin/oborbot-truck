extends SceneTree
## Live cab readings, dial placement and instance isolation across vehicle swaps.

# Independent expectations in garage order. Tesla and Volvo use screens only.
const DIAL_COUNTS := [4,0,4,4,2,4,0, 3,4,3,4,3,4,4,4,4,0,4,3,0,4,3]
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _run() -> void:
	var layouts := {}
	var wheels := {}
	var truck := TruckController.new()
	truck.economy = EconomyState.new()
	root.add_child(truck)
	truck.set_physics_process(false)
	truck.camera_mode = 1
	for i in TruckController.VEHICLES.size():
		truck.setup_vehicle(i)
		truck.speed_kmh = 80.9
		truck.linear_velocity = Vector3.FORWARD * (truck.speed_kmh / 3.6)
		truck.current_gear_idx = 4
		truck.rpm_norm = 0.68
		truck.throttle_load = 0.43
		truck.economy.fuel_pct = 23.5
		truck.headlights_on = true
		truck.is_handbraking = false
		truck._process(0.0)
		var instruments := truck._instruments
		var panel: MeshInstance3D = truck._visual.get_node("Instruments")
		var model := truck.vehicle_name
		var steering := truck._steering_node as MeshInstance3D
		_check(steering.find_children("*", "Label3D", true, false).is_empty(), model + " has lettering on the steering wheel")
		var shape := PackedVector3Array()
		for surface in steering.mesh.get_surface_count():
			if i == 4:
				_check(steering.mesh.surface_get_material(surface).resource_name != "Chrome", "K5 retains the raised chrome lettering")
			shape.append_array(steering.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
		_check(not wheels.has(hash(shape)), model + " repeats another steering wheel")
		wheels[hash(shape)] = model
		var count: int = DIAL_COUNTS[i]
		_check((instruments._needles != null) == (count > 0), model + " incorrect instrument type")
		var limit := 100.0 if i in [12, 15] else (120.0 if i in [0, 3, 5, 7, 13, 21] else 160.0)
		if count > 0:
			_check_dials(panel, instruments, count, model)
			_check(instruments._needles.get_shader_parameter("readings").is_equal_approx(
				Vector4(80.9 / limit, 0.68, 0.235, 0.43)), model + " incorrect needle inputs")
			_check(instruments._faces.get_shader_parameter("lights"), model + " missing backlight")
		if i >= 7:
			# All 15 previously had identical surfaces relative to the wheel.
			var signature := PackedVector3Array()
			for surface in panel.mesh.get_surface_count():
				var vertices: PackedVector3Array = panel.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for vertex in vertices:
					signature.append((vertex - truck._steering_node.position).snappedf(0.001))
			var wheel_mesh := (truck._steering_node as MeshInstance3D).mesh
			for surface in wheel_mesh.get_surface_count():
				signature.append_array(wheel_mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
			_check(not layouts.has(hash(signature)), model + " repeated dashboard and wheel geometry")
			layouts[hash(signature)] = model
		var screens := panel.find_children("*Display", "MeshInstance3D", true, false)
		var expected := 2 if i in [6, 16, 19] else (1 if truck.is_electric or i in [0, 4] else 0)
		_check(screens.size() == expected, model + " incorrect screen count")
		var nav := instruments.navigation_display
		_check((nav != null) == (i in [6, 16, 19]), model + " incorrect map assignment")
		if nav != null:
			_check(nav.position.x > truck._steering_node.position.x, model + " map obscures the primary display")
			_check(nav.basis.z.z > 0.0 and (nav.basis.z.x <= 0.0 if i == 6 else nav.basis.z.x < 0.0), model + " navigator faces away from the driver")
		for screen: MeshInstance3D in screens:
			_check(screen.mesh.material.get_shader_parameter("data") == Vector4(80, 23.5, 4, 1), model + " incorrect LCD data")
			_check(screen.layers & truck.VehicleLights.CAB_LAYER != 0, model + " missing cab layer")
		truck.headlights_on = false
		truck.is_handbraking = true
		truck.linear_velocity = Vector3.ZERO
		truck.speed_kmh = 0
		truck.economy.fuel_pct = 0
		truck._process(0.0)
		if count > 0:
			_check(not instruments._faces.get_shader_parameter("lights"), model + " lights stuck")
			var readings: Vector4 = instruments._needles.get_shader_parameter("readings")
			_check(readings.x == 0.0 and readings.z == 0.0, model + " speed or tank stuck")
		if expected > 0:
			_check(instruments._screen.get_shader_parameter("data") == Vector4(0, 0, 10, 2), model + " incorrect parked state")
		if i != 1:
			var wheel := truck._steering_node as MeshInstance3D
			_check(wheel.get_surface_override_material(0) is ShaderMaterial, model + " missing wheel cover")
		await process_frame
	truck.queue_free()
	await process_frame
	print("Cab instrument failures ", failures)
	quit(1 if failures else 0)


func _check_dials(panel: MeshInstance3D, instruments: TruckController.CabInstruments, count: int, model: String) -> void:
	var dials: PackedVector4Array = instruments._faces.get_shader_parameter("dials")
	var scales: Vector4 = instruments._faces.get_shader_parameter("scales")
	_check(dials.count(Vector4.ZERO) == 4 - count, model + " incorrect gauge count")
	_check(instruments._faces.get_shader_parameter("speed_scale") == instruments._speed_scale, model + " scale mismatch")
	var speed_count := 0
	for i in count:
		var dial := dials[i]
		_check(dial.z > 0.03 and dial.z < 0.1, model + " malformed face")
		if i > 0:
			_check(dial.x - dial.z > dials[i-1].x + dials[i-1].z, model + " overlapping gauges")
		if scales[i] == 0:
			speed_count += 1
	_check(speed_count == 1, model + " missing or duplicate speedometer")
	for surface in panel.mesh.get_surface_count():
		var original := panel.mesh.surface_get_material(surface)
		_check(not original is ShaderMaterial, model + " modified shared material")
		if original.resource_name == "Pointer":
			_check(panel.get_surface_override_material(surface) == instruments._needles, model + " missing pointer override")
		elif original.resource_name == "Speedometer":
			_check(panel.get_surface_override_material(surface) == instruments._faces, model + " missing face override")
