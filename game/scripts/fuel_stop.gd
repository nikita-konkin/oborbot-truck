extends RefCounted
## Chooses the filling station Oborbot turns off to on a trip. A station on the
## way is taken early, a distant one only while the truck can still reach it. If
## it is too late for that, the nearest one is the best hope. After the first stop
## only stations closer to the goal count, or the truck would go to and fro.

const Planner := preload("res://scripts/route_planner.gd")
const FUEL_M := 65.0
const TOKEN_M := 58.0
const RESERVE_M := 450.0
const MARGIN_M := 1350.0
const ASIDE_M := 650.0
const SLEEPY_PCT := 15.0
const CHECK_PCT := 2.5
const FULL_PCT := 85.0
const PURSE := 150.0

var station := ""

var _world: WorldBuilder
var _planner: Planner
var _economy: EconomyState
var _trip := Vector3.INF
var _visited := ""
var _reserve := 0.0
var _zsd := false
var _checked := INF


func _init(world: WorldBuilder, planner: Planner, economy: EconomyState) -> void:
	_world = world
	_planner = planner
	_economy = economy


func forget() -> void:
	station = ""
	_trip = Vector3.INF
	_visited = ""
	_checked = INF


func leave() -> void:
	_visited = station
	station = ""
	_checked = INF


func at(pos: Vector3) -> bool:
	return not station.is_empty() and _world.fuel_station_near(pos) == station


func goal(pos: Vector3, trip: Vector3, zsd: bool, ram: bool) -> Vector3:
	if trip != _trip or zsd != _zsd:
		forget()
		_trip = trip
		_zsd = zsd
		_reserve = INF
		for id: String in _world.pois:
			if _world.pois[id].has("fuel"):
				_reserve = minf(_reserve, _road_m(trip, _world.poi_position(id), zsd))
	var level := minf(_economy.fuel_pct, _economy.tokens_pct)
	if station.is_empty() and _checked - level > CHECK_PCT:
		_checked = level
		station = _choice(pos, zsd, ram) if level < FULL_PCT and _economy.rubles > PURSE else ""
	if station.is_empty():
		return trip
	var pump := _world.poi_position(station)
	var road := _world.nearest_road_point(pump)
	return road if _world.fuel_station_near(road) == station else pump


func allocation(units: float, ram: bool) -> float:
	var total := _economy.fuel_pct + _economy.tokens_pct + units
	var reserve := minf(5.0 if ram else SLEEPY_PCT, total * 0.25)
	var distance := TOKEN_M * (1.8 if ram else 1.0)
	return (total - reserve) * distance / (FUEL_M + distance) - _economy.fuel_pct


func _choice(pos: Vector3, zsd: bool, ram: bool) -> String:
	var direct := _road_m(pos, _trip, zsd)
	var thought := (_economy.tokens_pct - (5.0 if ram else SLEEPY_PCT)) * TOKEN_M * (1.8 if ram else 1.0)
	var reach := minf(_economy.fuel_pct * FUEL_M, thought)
	if direct + _reserve + RESERVE_M < reach:
		return ""
	var found := ""
	var best := INF
	var nearest := INF
	var closest := ""
	for id: String in _world.pois:
		if id == _visited or not _world.pois[id].has("fuel"):
			continue
		var stop := _world.poi_position(id)
		var there := _road_m(pos, stop, zsd)
		var onward := _road_m(stop, _trip, zsd)
		if onward >= direct and (not _visited.is_empty() or direct + _reserve < reach or there > MARGIN_M):
			continue
		if there < nearest:
			nearest = there
			closest = id
		if there + RESERVE_M < reach and there + onward < best:
			best = there + onward
			found = id
	if found.is_empty():
		return closest if nearest < direct or nearest < MARGIN_M and direct + _reserve > reach else ""
	return found if best - direct < ASIDE_M or nearest + MARGIN_M > reach or direct > reach else ""


func _road_m(from: Vector3, to: Vector3, zsd: bool) -> float:
	return Planner.route_length_m(_planner.compute_route(from, to, zsd))
