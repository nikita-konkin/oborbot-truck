extends SceneTree
## Проверяет подъезды к базам, заправки на кольце и уступчивость трафика.

const Patience := preload("res://scripts/patience.gd")
const TANK_M := 6000.0
const YARDS := ["sestroretsk_garage", "gsk_u_deda", "zelenogorsk", "kronstadt", "bronka", "peterhof", "kpp_strelna", "pesochny", "sertolovo"]

var failures := 0
var world: WorldBuilder
var planner := RoutePlanner.new()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	world = WorldBuilder.new()
	root.add_child(world)
	planner.build_graph(world)
	await physics_frame
	await physics_frame
	for id: String in YARDS:
		_road_reaches(id)
	_route_leaves_the_garage_by_the_driveway()
	for id: String in world.pois:
		if world.pois[id].has("fuel"):
			_truck_refuels_from_the_road(id)
			var pump := world.poi_position(id)
			_check(world.fuel_station_near(pump + Vector3(19.99, 50, 0)) == id, "Station rejected a truck inside its horizontal radius")
			_check(world.fuel_station_near(pump + Vector3(20.01, 0, 0)).is_empty(), "Station served a truck outside its radius")
	for mission in StoryDirector.MISSIONS:
		_tank_lasts_until_a_station(mission)
	for town in ["pesochny", "sertolovo", "arfa", "chernaya_rechka"]:
		_check(_nearest_station(world.poi_position(town)) * 2.0 < TANK_M, "Cannot return from " + town + " on a full tank")
	var last := "pesochny_azs"
	var length := 0.0
	for stop in ["pesochny", "sertolovo", "chernaya_rechka", "arfa_azs", "arfa", "sestroretsk_azs"]:
		length += _metres(world.poi_position(last), world.poi_position(stop))
		if stop.ends_with("_azs"):
			_check(length < TANK_M, "The northern loop runs out of fuel before %s at %d m" % [stop, length])
			length = 0.0
		last = stop
	for pair in [["sestroretsk_azs","pesochny_azs"], ["gsk_u_deda","sestroretsk_azs"], ["bronka_azs","kpp_strelna"]]:
		var origin := world.poi_position(pair[0])
		var target := world.poi_position(pair[1])
		var served := false
		for id in world.pois:
			if not world.pois[id].has("fuel"):
				continue
			var stop := world.poi_position(id)
			if _metres(origin, stop) < 4000 and _metres(stop, target) < 4000:
				served = true
		_check(served, "No intermediate stop between %s and %s" % pair)
	_fuel_is_not_sold_far_from_stations()
	_blocked_driver_backs_off()
	_free_driver_keeps_going()
	world.queue_free()
	await process_frame
	print("Roads and fuel failures ", failures)
	quit(1 if failures else 0)


func _road_reaches(id: String) -> void:
	_check(world.distance_to_nearest_road(world.poi_position(id)) < 20.0, "No road reaches " + id)


func _route_leaves_the_garage_by_the_driveway() -> void:
	var route := planner.compute_route(world.spawn_pos, world.poi_position("sestroretsk_azs"))
	_check(Array(route).all(func(p: Vector2) -> bool: return p.y > 10.0), "Route from the garage crosses its walls")


func _truck_refuels_from_the_road(id: String) -> void:
	_check(world.fuel_station_near(world.nearest_road_point(world.poi_position(id))) == id, "Truck on the road cannot refuel at " + id)


func _tank_lasts_until_a_station(mission: Dictionary) -> void:
	var from := world.poi_position(mission.from_poi)
	var to := world.poi_position(mission.to_poi)
	_check(_metres(from, to) < TANK_M or _nearest_station(from) + _nearest_station(to) < TANK_M, "No fuel on the way of " + mission.id)


func _fuel_is_not_sold_far_from_stations() -> void:
	_check(world.fuel_station_near(world.poi_position("crystal_island")).is_empty(), "Fuel is sold on the empty cape")


func _blocked_driver_backs_off() -> void:
	_check(_retreat(true) > 6.0, "Driver blocked by the player never backs off")


func _free_driver_keeps_going() -> void:
	_check(_retreat(false) == 0.0, "Driver on a free road backs off")


func _retreat(blocked: bool) -> float:
	var patience := Patience.new()
	var way := 0.0
	for i in 470:
		way += patience.retreat(1.0 / 60.0, blocked)
	return way


func _nearest_station(from: Vector3) -> float:
	var best := INF
	for id: String in world.pois:
		if world.pois[id].has("fuel"):
			best = minf(best, _metres(from, world.poi_position(id)))
	return best


func _metres(from: Vector3, to: Vector3) -> float:
	return RoutePlanner.route_length_m(planner.compute_route(from, to))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
