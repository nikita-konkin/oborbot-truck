extends SceneTree
## Проверяет в основной сцене, что в закрытый город нельзя попасть.

const SPEED := 28.0

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _checkpoint_stops_the_truck("highway east of Lakhta", Vector3(2110, 0, 3315), Vector3(2321, 0, 3353))
	await _checkpoint_stops_the_truck("highway east of Strelna", Vector3(2000, 0, 8213), Vector3(2090, 0, 8213))
	await _checkpoint_stops_the_truck("open ice", Vector3(2050, 0, 5600), Vector3(2200, 0, 5600))
	await _checkpoint_stops_the_truck("forest", Vector3(2700, 0, 2720), Vector3(2760, 0, 2900))
	await _city_stalls_the_engine()
	await _patrol_returns_the_truck()
	_every_hub_stays_outside()
	_teleport_into_the_city_is_refused()
	_tow_never_leads_into_the_city()
	_routes_avoid_the_city()
	_traffic_avoids_the_city()
	_lakhta_checkpoint_stands_at_the_city_gate()
	_lakhta_checkpoint_stands_on_the_highway()
	_toll_road_leaves_from_the_checkpoint()
	_no_second_checkpoint_stands_in_the_field()
	_teleport_lands_on_the_road_to_the_gate()
	game.queue_free()
	await process_frame
	print("City perimeter failures ", failures)
	quit(1 if failures else 0)


func _checkpoint_stops_the_truck(place: String, from: Vector3, to: Vector3) -> void:
	var way := from.direction_to(to)
	from.y = game.world.sample_height(from.x, from.z) + 0.4
	game.relocate_truck(from, atan2(-way.x, -way.z))
	await physics_frame
	for i in 300:
		var pace: float = game.truck.linear_velocity.dot(way)
		if i < 150 and pace < SPEED and game.truck.last_jolt < 9.0:
			game.truck.linear_velocity += way * minf(SPEED - pace, 1.5)
		await physics_frame
		if game.world.is_city(game.truck.global_position):
			break
	_check(not game.world.is_city(game.truck.global_position), "Truck entered the city through the " + place)


func _city_stalls_the_engine() -> void:
	game.relocate_truck(_inside(), 0.0)
	await physics_frame
	await physics_frame
	_check(game.truck.pull_modifier == 0.0, "Engine still runs inside the city")


func _patrol_returns_the_truck() -> void:
	game.relocate_truck(_inside(), 0.0)
	for i in 420:
		await physics_frame
	_check(not game.world.is_city(game.truck.global_position) and game.truck.pull_modifier > 0.0, "Patrol left the truck inside the city")


func _every_hub_stays_outside() -> void:
	_check(not CareerManager.HUBS.any(func(id: String): return game.world.is_city(game.world.poi_position(id))), "Some delivery point is locked inside the city")


func _teleport_into_the_city_is_refused() -> void:
	game.relocate_truck(game.world.spawn_pos, 0.0)
	for town: String in MapOverlay.TOWNS:
		var hub: Vector3 = game.world.poi_position(MapOverlay.TOWNS[town])
		_check(not game.world.is_city(hub), town + " leads into the closed city")
	game.map_overlay.set_open(true)
	game._travel("Мегалополис")
	game.map_overlay.set_open(false)
	_check(game.truck.global_position.distance_to(game.world.spawn_pos) < 5.0, "Map teleport leads into the city")


func _tow_never_leads_into_the_city() -> void:
	var tow: Dictionary = game.story.request_tow_rescue(_inside(), game.world, game.economy)
	_check(not game.world.is_city(tow.pos), "Tow truck delivers into the city")


func _routes_avoid_the_city() -> void:
	for target: String in ["kpp_lakhta", "kpp_strelna", "peterhof"]:
		var route: PackedVector2Array = game.route_planner.compute_route(game.world.poi_position("zelenogorsk"), game.world.poi_position(target))
		_check(not Array(route).any(func(p: Vector2): return game.world.is_city(Vector3(p.x, 0, p.y))), "Route to %s crosses the city" % target)


func _traffic_avoids_the_city() -> void:
	var inside := false
	for vehicle in game.traffic._vehicles:
		for i in vehicle.road.point_count:
			inside = inside or game.world.is_city(vehicle.road.get_point_position(i))
	_check(not inside, "Traffic drives through the closed perimeter")


func _lakhta_checkpoint_stands_at_the_city_gate() -> void:
	var post: Vector3 = game.world.poi_position("kpp_lakhta")
	var gate: Vector3 = game.perimeter.gate_near(post)
	_check(Vector2(gate.x - post.x, gate.z - post.z).length() < 60.0, "Lakhta checkpoint stands away from the city gate")


func _lakhta_checkpoint_stands_on_the_highway() -> void:
	var post: Vector3 = game.world.poi_position("kpp_lakhta")
	_check(_highway_gap(post) < 2.0, "Lakhta checkpoint does not stand on the highway")


func _toll_road_leaves_from_the_checkpoint() -> void:
	var post: Vector3 = game.world.poi_position("kpp_lakhta")
	var roads: Array = game.world.get_map_roads().filter(func(road: Dictionary): return road.kind == "zsd")
	_check(Vector2(roads[0].pts[0][0] - post.x, roads[0].pts[0][2] - post.z).length() < 1.0, "Toll road does not leave from the checkpoint")


func _no_second_checkpoint_stands_in_the_field() -> void:
	_check(game.world.find_child("KPPLakhta*", true, false) == null, "A second checkpoint stands next to the city gate")


func _teleport_lands_on_the_road_to_the_gate() -> void:
	game.relocate_truck(game.world.spawn_pos, 0.0)
	game._teleport_to_poi("kpp_lakhta")
	var pos: Vector3 = game.truck.global_position
	_check(game.world._road_kind_at(pos.x, pos.z) == "highway", "Teleport to the Lakhta checkpoint misses the highway")


func _highway_gap(pos: Vector3) -> float:
	var spot := Vector2(pos.x, pos.z)
	var best := INF
	for road: Dictionary in game.world.get_map_roads():
		if road.kind != "highway":
			continue
		for i in range(1, road.pts.size()):
			var a := Vector2(road.pts[i - 1][0], road.pts[i - 1][2])
			var b := Vector2(road.pts[i][0], road.pts[i][2])
			best = minf(best, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, a, b)))
	return best


func _inside() -> Vector3:
	return Vector3(2821, game.world.sample_height(2821, 3452) + 0.4, 3452)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
