extends RefCounted
## Borya, the ghost trucker who takes the wheel when Oborbot is down to Q4. He
## knows the roads but not where Mikha is going, so he turns to another place
## nearby. A ghost needs no fuel, but the tank has to last for the way back.

const Planner := preload("res://scripts/route_planner.gd")
const EXCUSED := ["gsk_u_deda", "zelenogorsk", "kronstadt", "bronka", "peterhof"]
const PLACES := EXCUSED + ["sestroretsk_garage", "gorskaya_dam_entry", "crystal_island", "kpp_lakhta", "kpp_strelna"]
const NEAR_M := 400.0
const FAR_M := 3000.0
const FUEL_M := 85.0
const RESERVE_PCT := 5.0

var mood := 0.5

var _world: WorldBuilder
var _planner: Planner


func _init(world: WorldBuilder, planner: Planner) -> void:
	_world = world
	_planner = planner


func place(from: Vector3, trip: Vector3, fuel_pct: float) -> String:
	if randf() >= mood:
		return ""
	var reach := minf(FAR_M, (fuel_pct - RESERVE_PCT) * FUEL_M)
	var places := PLACES.filter(func(id: String) -> bool:
		var way := Planner.route_length_m(_planner.compute_route(from, _world.poi_position(id)))
		return _world.poi_position(id) != trip and way > NEAR_M and way < reach)
	return "" if places.is_empty() else places.pick_random()


func excuse(id: String) -> String:
	return "boris_" + (id if id in EXCUSED else "shortcut")
