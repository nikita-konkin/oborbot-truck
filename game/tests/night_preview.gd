extends SceneTree
## Снимает одни и те же участки дороги и измеряет медианное время отрисовки.

const ROAD := Vector3(198.4, 0, -2053.15)
const FOREST := Vector3(226.1556, 0, -3029.315)
const VIEWS := {
	"forest": FOREST,
	"trail": Vector3(730.5335, 0, -2075.13),
	"stop": Vector3(-4128.58, 0, -3489.47),
	"beam": ROAD,
	"unlit": ROAD,
	"high": ROAD,
	"road": ROAD,
	"dark": ROAD,
	"roof": ROAD,
	"cab": ROAD,
	"storm": ROAD,
	"day": FOREST,
	"bay": Vector3(-1130, 0, 4100),
	"city": Vector3(545, 0, 5110),
	"village": Vector3(123, 0, 141),
	"station": Vector3(98, 0, 154),
	"garage": Vector3(10, 0, 19),
	"traffic": ROAD,
}
const TARGETS := {
	"city": Vector3(4545, 263, 5110),
	"village": Vector3(83, 2, 146),
	"station": Vector3(83, 2, 134),
	"garage": Vector3(0, 2, 0),
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var folder := OS.get_environment("NIGHT_FRAMES")
	if folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	seed(2033)
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	var landmarks := LandmarkBuilder.new()
	root.add_child(landmarks)
	landmarks.build_all(world)
	var perimeter := CityPerimeter.new()
	root.add_child(perimeter)
	perimeter.build(world)
	var weather := WeatherSystem.new()
	root.add_child(weather)
	var truck := TruckController.new()
	truck.world = world
	root.add_child(truck)
	truck.freeze = true
	truck.set_test_controls(0, 0, true)
	var camera := Camera3D.new()
	camera.far = 16000
	root.add_child(camera)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("Viewport ", root.size)
	for key: String in VIEWS:
		if not OS.get_cmdline_user_args().is_empty() and not key in OS.get_cmdline_user_args():
			continue
		world.update_time_of_day(12.0 if key == "day" else 1.4)
		weather.blizzard_intensity = 1.0 if key == "storm" else 0.0
		weather._apply_world_visuals(world)
		truck.visible = not TARGETS.has(key)
		var point: Vector3 = VIEWS[key]
		if truck.visible:
			var tangent: Vector2 = world.road_clearance_info(point.x, point.z).tangent
			point.y = world.road_transform(point, Vector3.FORWARD).origin.y + 0.06
			truck.teleport(point, -PI / 2 if key == "bay" else atan2(-tangent.x, -tangent.y))
			truck.headlights_on = key not in ["dark", "unlit"]
			truck.set_roof_lightbar(key in ["roof", "high"])
			truck.camera_mode = 1 if key == "cab" else 0
			truck._camera.make_current()
			world.follow_target = truck
			if key == "traffic":
				_traffic(world, truck)
			if key in ["beam", "unlit", "high"]:
				camera.global_transform = truck.global_transform.translated_local(Vector3(0, 2.4, -4))
				camera.fov = 33
				camera.make_current()
				for d in [20, 40, 60, 85, 100, 120]:
					var land := truck.to_global(Vector3(0, 0, -d - 4))
					land.y = world.road_transform(land, Vector3.FORWARD).origin.y
					print(d, " m ", camera.unproject_position(land) * Vector2(root.size) / root.get_visible_rect().size)
		else:
			var target: Vector3 = TARGETS[key]
			if key != "city":
				target.y += world.sample_height(target.x, target.z)
			camera.position = point + Vector3.UP * (world.sample_height(point.x, point.z) + 3.0)
			camera.look_at(target)
			camera.fov = 30 if key == "city" else 55
			camera.make_current()
			world.follow_target = camera
		await _capture(folder, key)
	quit()


func _traffic(world: WorldBuilder, truck: TruckController) -> void:
	var traffic := TrafficManager.new()
	traffic.vr_ar_visible = false
	traffic.player = truck
	root.add_child(traffic)
	traffic.set_physics_process(false)
	var vehicle := TrafficManager.Vehicle.new()
	vehicle.body = traffic._make_real_vehicle(0, 1, vehicle)
	traffic.add_child(vehicle.body)
	vehicle.body.transform = world.road_transform(truck.to_global(Vector3(-3.3, 0, -26)), truck.basis.z)
	vehicle.cached_pos = vehicle.body.position
	vehicle.lamps.set_state(true, false)
	traffic._vehicles.append(vehicle)
	traffic._update_headlight_pool(truck.position, 0.2)


func _capture(folder: String, key: String) -> void:
	for i in 25:
		await process_frame
	var times := PackedFloat64Array()
	for i in 61:
		await RenderingServer.frame_post_draw
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	times.sort()
	print("%s %.3f ms" % [key, times[30]])
	if root.get_texture().get_image().save_png(folder.path_join(key + ".png")) != OK:
		quit(1)
