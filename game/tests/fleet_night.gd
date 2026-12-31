extends SceneTree
## Снимает ночной рейс и проверяет яркость каждой фары и каждого стоп-сигнала на кадре.

const Fleet := preload("res://scripts/fleet.gd")
var _directory := OS.get_environment("TEMP").path_join("oborbot-fleet-proof")
var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(_directory) != OK:
		push_error("Night checks require a display and a writable temporary directory")
		quit(1)
		return
	var world := WorldBuilder.new()
	root.add_child(world)
	world.update_time_of_day(1.4)
	var truck := TruckController.new()
	truck.world = world
	root.add_child(truck)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.far = 16000
	camera.fov = 43
	camera.make_current()
	var road := world.nearest_road_point(Vector3(0, 0, 14))
	var info := world.road_clearance_info(road.x, road.z)
	var yaw := atan2(info.tangent.x, info.tangent.y)
	await physics_frame
	for index in range(Fleet.FIRST, TruckController.VEHICLES.size()):
		truck.setup_vehicle(index)
		truck.teleport(road + Vector3.UP * .3, yaw)
		truck.set_test_controls(0, 0, true)
		truck.headlights_on = true
		for i in 95:
			await physics_frame
		var gap := truck.measure_wheel_ground_gap()
		if gap < 0 or gap >= .015:
			_failures += 1
			printerr(truck.vehicle_name, " has poor tyre contact on the road")
		var nose := truck.to_global(Vector3(0, 0, truck._lamps.head.z))
		camera.position = nose + truck.global_basis * Vector3(-4.5, 2.1, -5.7)
		camera.look_at(nose + truck.global_basis * Vector3(0, 1.30, -.24))
		var lit := await _shot("night%d" % index)
		truck.camera_mode = 1
		truck._camera.make_current()
		await _shot("cab%d" % index)
		camera.make_current()
		truck.camera_mode = 0
		truck.headlights_on = false
		var dark := await _shot("dark%d" % index)
		_compare(camera, truck, truck._lamps.head, lit, dark)
		if truck.vehicle_name == "ГАЗ-3309":
			_compare(camera, truck, Vector3(.945, .735, -3.185), lit, dark)
		camera.position = truck.to_global(Vector3(3.1, 1.5, truck._lamps.tail.z + 4.4))
		camera.look_at(truck.to_global(Vector3(0, 1.24, truck._lamps.tail.z)))
		var brake := await _shot("tail%d" % index)
		truck.set_test_controls(0, 0, false)
		await physics_frame
		_compare(camera, truck, truck._lamps.tail, brake, await _shot("released%d" % index))
		print("Contact ", index, " ", gap)
	print("Night failures ", _failures)
	quit(1 if _failures else 0)


func _shot(label: String) -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(_directory.path_join(label + ".png")) != OK:
		printerr("Cannot save ", label)
		_failures += 1
	return image


func _compare(camera: Camera3D, truck: TruckController, mount: Vector3, lit: Image, dark: Image) -> void:
	var scale := Vector2(lit.get_size()) / root.get_visible_rect().size
	for side in [-1, 1]:
		var point := truck._visual.to_global(Vector3(side * mount.x, mount.y, mount.z))
		var pixel := Vector2i(camera.unproject_position(point) * scale)
		var area := Rect2i(pixel - Vector2i(3, 3), Vector2i(7, 7)).intersection(Rect2i(Vector2i.ZERO, lit.get_size()))
		var difference := 0.0
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var delta := lit.get_pixel(x, y) - dark.get_pixel(x, y)
				difference = maxf(difference, delta.get_luminance() if mount.z < 0 else delta.r)
		if difference < .35:
			printerr(truck.vehicle_name, " has a dark lamp at ", point, " pixel ", pixel, " change ", difference)
			_failures += 1
