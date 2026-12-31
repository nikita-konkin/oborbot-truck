extends SceneTree
## Drives against the snow line, checks its corners and forces a cargo rescue.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	var game := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(game)
	await process_frame
	await physics_frame
	var world: WorldBuilder = game.world
	var edge := world.terrain_x_min
	var outside := Vector3(edge - 50, -9, -3295)
	var space := world.get_world_3d().direct_space_state
	for side in [[Vector3(edge, 0, -3295), Vector3.LEFT], [Vector3(0, 0, world.terrain_z_min), Vector3.FORWARD], [Vector3(0, 0, world.terrain_z_max), Vector3.BACK], [Vector3(world.terrain_x_max, 0, 250), Vector3.RIGHT], [Vector3(edge, 0, world.terrain_z_max), Vector3(-1, 0, 1).normalized()]]:
		var at := world.above_ground(side[0], 10)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at - side[1] * 36, at + side[1] * 4))
		_check(not hit.is_empty(), "Truck can jump the edge at %s" % at)
	_check(world.has_node("SnowLine/AbandonedPlough"), "Western highway lacks the abandoned plough")
	_check(game.route_planner.compute_route(world.spawn_pos, outside).is_empty(), "Route leaves the snow line")
	game.autopilot.engage(outside, false)
	_check(not game.autopilot.engaged, "Autopilot accepted an unreachable waypoint")
	for road: Dictionary in world.get_map_roads():
		for p: Array in road.pts:
			_check(world.interior.has_point(Vector2(p[0], p[2])), "Road extends beyond the snow line")
	world._winch_anchors.append(outside)
	_check(not world.get_winch_anchors(outside + Vector3.RIGHT * 60, 75).has(outside), "Winch reaches beyond the drifts")
	game.truck.teleport(world.above_ground(Vector3(edge + 30, 0, -3295), 0.4), PI / 2)
	world._winch_anchors.clear()
	_check(not game.winch.attach(game.truck, world), "Ice screw reaches beyond the drifts")
	game.cargo.set_cargo("crates", 1587.0, game.truck)
	game.relocate_truck(world.above_ground(Vector3(edge + 42, 0, -3292), 0.4), PI / 2)
	await physics_frame
	game.truck.linear_velocity = Vector3.LEFT * 56
	var closest := INF
	for i in 90:
		await physics_frame
		closest = minf(closest, game.truck.global_position.x - edge)
	_check(closest > 16 and closest < 30, "Truck missed the western drifts or crossed them at %.2f m" % closest)
	game.truck.teleport(outside, 0)
	await physics_frame
	await physics_frame
	_check(game.achievements.is_unlocked("world_edge"), "Falling past the snow line did not unlock the map-edge medal")
	_check(game._off_map, "Falling past the snow line did not arm the H return")
	Input.action_press("tow_rescue")
	await physics_frame
	Input.action_release("tow_rescue")
	await physics_frame
	var here: Vector3 = game.truck.global_position
	_check(here.x > edge + 18 and world.distance_to_nearest_road(here) < 1 and here.distance_to(outside) < 120, "Truck was not returned to the nearest road")
	_check(game.cargo.is_loaded(), "Return lost the cargo")
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
