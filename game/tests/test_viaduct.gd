extends SceneTree
## Checks that the only road across the bay runs on the elevated deck.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var landmarks := LandmarkBuilder.new()
	root.add_child(landmarks)
	landmarks.build_all(world)
	await physics_frame
	await physics_frame
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	var north := world.poi_position("kpp_lakhta")
	var south := world.poi_position("kpp_strelna")
	var toll := planner.compute_route(north, south, true)
	var detour := planner.compute_route(north, south, false)
	var failures := 0
	if toll.size() < 3 or RoutePlanner.route_length_m(detour) < 2 * RoutePlanner.route_length_m(toll):
		printerr("No usable detour between the gates")
		failures += 1
	var space := world.get_world_3d().direct_space_state
	world.set_zsd_open(true)
	var pilot := preload("res://scripts/autopilot.gd").new(world, TruckController.new(), planner, func(): return [], func(): return Vector3.INF)
	pilot._zsd = true
	var path := pilot._smooth(toll)
	pilot._truck.free()
	pilot.free()
	var samples := 0
	for point in path:
		if point.y < 4300 or point.y > 7600:
			continue
		samples += 1
		var at := Vector3(point.x, 0, point.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at - Vector3.UP))
		var deck := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 13, at + Vector3.UP * 11))
		if deck.is_empty() or hit.is_empty() or hit.collider.name == "AsphaltCollider" or world.sample_surface(at.x, at.z) == "HIGHWAY" or world.sample_surface(at.x, at.z, 12.4) != "HIGHWAY":
			printerr("Missing deck or duplicate road at ", at)
			failures += 1
	if samples < 500:
		printerr("Autopilot misses the crossing")
		failures += 1
	var ice := Vector3(1453.97, 0, 5610.53)
	if world.distance_to_nearest_road(ice) < 50 or world.nearest_road_point(ice + Vector3.UP * 12.4).y < 11.9:
		printerr("Ice and deck snap to the same road")
		failures += 1
	quit(1 if failures else 0)
