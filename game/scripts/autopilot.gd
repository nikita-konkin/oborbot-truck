extends Node
## Oborbot at the wheel. Follows the planned route along the roads, waits behind
## other vehicles and backs out of trouble. A brain squeezed to Q4 weaves and
## sooner or later steers off the road or lets Borya turn to another place.

signal released(reason: String)

const Planner := preload("res://scripts/route_planner.gd")
const CRUISE_KMH := 60.0
const REVERSE_KMH := 14.0
const LANE_M := 2.2
const WIDE_M := -1.0
const PASS_M := -3.2
const LOOK_M := 7.5
const LOST_M := 45.0
const ROAD_M := 30.0
const STOP_M := 9.0
const YARD_M := 22.0
const GAP_M := 15.0
const PATIENCE := 5
const CAUTION := 2
const CALM_S := 60.0
const LAPSE_S := 1.7
const BEHIND := 1.9
const IDLE_S := 12.0
const TRAIL := 60
const STEP_M := 6.0
const SPUR := 8
const CORNER_M := 40.0
const FOLD := 0.7
const BENT := 0.75
const LONG_M := -3.0
const CRUMB_M := 2.0

var engaged := false
var troubles := 0
var lapse_in := 0.0
var tail: Node3D = null
var detour := Vector3.INF

var _world: WorldBuilder
var _truck: TruckController
var _planner: Planner
var _others: Callable
var _boris: Callable
var _goal := Vector3.INF
var _reach := STOP_M
var _zsd := false
var _path := PackedVector2Array()
var _leg := 0
var _stuck := 0.0
var _idle := 0.0
var _reached := 0
var _escape := 0.0
var _trail := PackedVector2Array()
var _retrace := false
var _swing := 0.0
var _passing := 0.0
var _side := 1.0
var _calm := 0.0
var _tries := 0
var _lapse := 0.0
var _swerve := 0.0
var _clock := 0.0


func _init(world: WorldBuilder, truck: TruckController, planner: Planner, others: Callable, boris: Callable) -> void:
	name = "Autopilot"
	_world = world
	_truck = truck
	_planner = planner
	_others = others
	_boris = boris


func near_road() -> bool:
	var road := _world.nearest_road_point(_truck.global_position)
	return Vector2(road.x - _truck.global_position.x, road.z - _truck.global_position.z).length() < ROAD_M


func engage(goal: Vector3, zsd: bool) -> void:
	engaged = true
	_tries = 0
	_stuck = 0.0
	_escape = 0.0
	_retrace = false
	_swing = 0.0
	_trail.clear()
	_passing = 0.0
	_lapse = 0.0
	detour = Vector3.INF
	lapse_in = randf_range(6.0, 16.0)
	_plan(goal, zsd)


func release(reason: String = "") -> void:
	if not engaged:
		return
	engaged = false
	detour = Vector3.INF
	_truck.clear_test_controls()
	released.emit(reason)


func step(delta: float, goal: Vector3, zsd: bool, dizzy: bool, wait: bool) -> void:
	if not engaged:
		return
	if goal != _goal or zsd != _zsd:
		_plan(goal, zsd)
		if not engaged:
			return
	_clock += delta
	if not dizzy:
		detour = Vector3.INF
	elif detour == Vector3.INF and not wait and _astray(delta):
		return
	var pos := Vector2(_truck.global_position.x, _truck.global_position.z)
	if _follow(pos) > LOST_M:
		_plan(goal, zsd)
		if not engaged:
			return
		_follow(pos)
	if pos.distance_to(_path[-1]) < _reach and _truck.speed_kmh < 3.0:
		release("arrived" if detour == Vector3.INF else "elsewhere")
		return
	_passing = maxf(0.0, _passing - delta)
	var turn := _turn(pos) + (0.14 * sin(_clock * 1.9) if dizzy and detour == Vector3.INF else 0.0)
	if wait or _world.rover_room(_truck) < _truck.speed_kmh * 0.3 + 1.0 or pos.distance_to(_path[-1]) < _reach:
		_truck.set_test_controls(-0.8 if _truck.speed_kmh > 4.0 and not _truck.is_reversing() else 0.0, _steer(turn), _truck.speed_kmh <= 4.0)
		return
	_watch(delta)
	if not engaged:
		return
	_swing -= delta
	if absf(turn) > BEHIND and _escape <= 0.0 and _swing <= 0.0 and _truck.speed_kmh < 25.0 and tail == null:
		_escape = 2.2
		_swing = 5.0
	if _escape > 0.0:
		_escape = 0.0 if absf(_fold()) > FOLD else _escape - delta
		_truck.set_test_controls(-0.8 if _speed() > -REVERSE_KMH else 0.0, _backwards(pos) if _retrace else -signf(turn))
		if _retrace and _escape <= 0.0:
			_retrace = false
			if _tries > 1:
				_plan(goal, zsd)
		return
	if _trail.is_empty() or _trail[-1].distance_to(pos) > CRUMB_M:
		_trail.append(pos)
		_trail = _trail.slice(-TRAIL)
	_truck.set_test_controls(clampf((_pace(pos, turn) - _speed()) * 0.12, -0.7, 1.0), _steer(turn))


func _astray(delta: float) -> bool:
	lapse_in -= delta
	if lapse_in > 0.0:
		return false
	if _lapse <= 0.0:
		detour = _boris.call()
		if detour != Vector3.INF:
			return false
		_lapse = LAPSE_S
		_swerve = [-0.6, 0.6].pick_random()
	_lapse -= delta
	_truck.set_test_controls(0.5, _swerve)
	if _lapse <= 0.0:
		release("ditch")
	return true


func _plan(goal: Vector3, zsd: bool) -> void:
	_goal = goal
	_zsd = zsd
	_reach = YARD_M if _world.is_yard(goal) and _world.fuel_station_near(goal).is_empty() else STOP_M
	var route := _planner.compute_route(_gate(), goal, zsd)
	if route.is_empty():
		release()
		return
	route[0] = Vector2(_truck.global_position.x, _truck.global_position.z)
	_path = _smooth(route)
	_leg = 0
	_reached = 0
	_idle = 0.0


# A yard has its own way out through the snow bank. The nearest road may lie
# behind the bank, so the trip starts from the middle of the yard.
func _gate() -> Vector3:
	for id: String in _world.pois:
		var yard := _world.poi_position(id)
		if Vector2(yard.x - _truck.global_position.x, yard.z - _truck.global_position.z).length() < ROAD_M:
			return yard
	return _truck.global_position


# The planner thins roads out, so its line is laid back onto the asphalt.
func _smooth(raw: PackedVector2Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in range(1, raw.size()):
		var steps := maxi(1, int(raw[i - 1].distance_to(raw[i]) / STEP_M))
		for k in steps:
			line.append(_snap(raw[i - 1].lerp(raw[i], float(k) / steps)))
	line.append(raw[-1])
	line = _cut(_join(line))
	for turn in 2:
		var soft := line.duplicate()
		for i in range(1, line.size() - 1):
			soft[i] = (line[i - 1] + line[i] * 2.0 + line[i + 1]) / 4.0
		line = soft
	return _even(line)


# Between two roads the line jumps over the corner. The turn is where they cross.
func _join(line: PackedVector2Array) -> PackedVector2Array:
	var joined := line.slice(0, 2)
	var i := 2
	while i < line.size():
		if i < line.size() - 1 and line[i - 1].distance_to(line[i]) > STEP_M * 1.5:
			var cross: Variant = Geometry2D.line_intersects_line(line[i - 1], line[i - 1] - line[i - 2], line[i], line[i + 1] - line[i])
			if cross is Vector2 and cross.distance_to(line[i - 1]) < CORNER_M and cross.distance_to(line[i]) < CORNER_M and not _world._road_kind_at(cross.x, cross.y).is_empty():
				joined.append(cross)
				for k in range(i, mini(i + SPUR, line.size())):
					if line[k].distance_to(cross) < line[i].distance_to(cross):
						i = k
		joined.append(line[i])
		i += 1
	return joined


# A thinned point may lie past a turn. The line must not run there and back.
func _cut(line: PackedVector2Array) -> PackedVector2Array:
	var cut := PackedVector2Array()
	for spot in line:
		var near := cut.size() - 1
		for i in range(maxi(0, cut.size() - SPUR), cut.size()):
			if cut[i].distance_to(spot) < cut[near].distance_to(spot):
				near = i
		cut.resize(near + 1)
		cut.append(spot)
	return cut


# Points pile up where the line was laid onto a road. A wide gap between two of
# them would make the truck turn back to the one it has just passed.
func _even(line: PackedVector2Array) -> PackedVector2Array:
	var even := PackedVector2Array([line[0]])
	for spot in line:
		while even[-1].distance_to(spot) >= STEP_M:
			even.append(even[-1].move_toward(spot, STEP_M))
	even.append(line[-1])
	return even


func _snap(spot: Vector2) -> Vector2:
	var road := _world.nearest_road_point(Vector3(spot.x, 0.0, spot.y), _zsd)
	var near := Vector2(road.x, road.z)
	return near if near.distance_to(spot) < ROAD_M else spot


func _follow(pos: Vector2) -> float:
	var best := INF
	for i in range(_leg, mini(_leg + 25, _path.size())):
		var gap := pos.distance_to(_path[i])
		if gap < best:
			best = gap
			_leg = i
	return best


func _turn(pos: Vector2) -> float:
	var aim := _leg
	while aim < _path.size() - 1 and pos.distance_to(_path[aim]) < LOOK_M + _truck.speed_kmh * 0.18:
		aim += 1
	var along := (_path[aim] - _path[maxi(0, aim - 1)]).normalized()
	var lane := 0.0 if aim >= _path.size() - 6 else (_berth(aim) if _passing <= 0.0 else PASS_M * _side)
	return _heading().angle_to(_path[aim] + Vector2(-along.y, along.x) * lane - pos)


# How far the tractor is turned from its semi-trailer, positive to the left.
func _fold() -> float:
	return 0.0 if tail == null else tail.global_basis.z.signed_angle_to(_truck.global_basis.z, Vector3.UP)


# The tractor stops turning before its semi-trailer folds up against it.
func _steer(turn: float) -> float:
	var steer := clampf(turn * 2.2, -1.0, 1.0)
	return steer * clampf((BENT - absf(_fold())) * 5.0, 0.0, 1.0) if steer * _fold() < 0.0 else steer


# Steers the tail along the track the truck has just left, which is known to be
# free. A semi-trailer folds up in reverse, so the tractor follows it instead.
func _backwards(pos: Vector2) -> float:
	if tail != null:
		return clampf(-_fold() * 3.0, -1.0, 1.0)
	while not _trail.is_empty() and (_trail[-1].distance_to(pos) < 4.0 or (_trail[-1] - pos).dot(_heading()) > 0.0):
		_trail.remove_at(_trail.size() - 1)
	return 0.0 if _trail.is_empty() else clampf(-(-_heading()).angle_to(_trail[-1] - pos) * 2.2, -1.0, 1.0)


# A long truck swings wide before a right turn, or its side catches the corner.
func _berth(aim: int) -> float:
	if _world.plaza:
		var point := _path[aim]
		var offset := _world.plaza.to_local(Vector3(point.x, _world.plaza.global_position.y, point.y))
		if absf(offset.x) < 6.0 and absf(offset.z) < 65.0:
			return lerpf(WorldBuilder.PLAZA_LANE_M, LANE_M, smoothstep(25.0, 65.0, absf(offset.z)))
	var bend := 0.0
	for i in range(maxi(2, aim - 1), mini(aim + 4, _path.size() - 2)):
		bend = maxf(bend, (_path[i] - _path[i - 2]).angle_to(_path[i + 2] - _path[i]))
	return lerpf(LANE_M, WIDE_M if tail == null else LONG_M, clampf((bend - 0.25) / 0.5, 0.0, 1.0))


func _speed() -> float:
	return -_truck.speed_kmh if _truck.is_reversing() else _truck.speed_kmh


func _heading() -> Vector2:
	return Vector2(-_truck.global_basis.z.x, -_truck.global_basis.z.z).normalized()


func _pace(pos: Vector2, turn: float) -> float:
	var pace := CRUISE_KMH
	for i in range(_leg + 2, mini(_leg + 14, _path.size() - 2)):
		var bend := absf((_path[i] - _path[i - 2]).angle_to(_path[i + 2] - _path[i])) / maxf(_path[i - 1].distance_to(_path[i + 1]), 4.0)
		pace = minf(pace, sqrt(5.0 / maxf(bend, 0.002) + 6.0 * pos.distance_to(_path[i])) * 3.6)
	if pos.distance_to(_path[-1]) < 60.0:
		pace = minf(pace, 15.0)
	pace = clampf(pace - absf(turn) * 40.0, 14.0, 30.0 if _passing > 0.0 else CRUISE_KMH)
	if _tries > 0 and _calm < 14.0:
		pace = minf(pace, 16.0)
	return pace if _passing > 0.0 else minf(pace, maxf(0.0, _room(pos) - GAP_M) * 2.4)


func _room(pos: Vector2) -> float:
	var room := INF
	for other: Vector3 in _others.call():
		var spot := Vector2(other.x, other.z)
		if spot.distance_to(pos) < room and absf(_beside(spot) - LANE_M) < 2.0:
			room = spot.distance_to(pos)
	return room


# How far to the right of the route a vehicle ahead stands.
func _beside(spot: Vector2) -> float:
	var near := 12.0
	var beside := INF
	for i in range(_leg + 1, mini(_leg + 9, _path.size())):
		var gap := spot - _path[i]
		if gap.length() < near:
			near = gap.length()
			beside = gap.dot((_path[i] - _path[i - 1]).normalized().orthogonal() * -1.0)
	return beside


# An oncoming truck stands to the left and is passed on the right.
func _free_side() -> float:
	return -1.0 if _others.call().any(func(other: Vector3) -> bool: return _beside(Vector2(other.x, other.z)) < 0.0) else 1.0


func _watch(delta: float) -> void:
	_calm += delta
	if _calm > CALM_S:
		_tries = 0
	_idle += delta
	if _leg > _reached:
		_reached = _leg
		_idle = 0.0
	_stuck = 0.0 if _truck.speed_kmh >= 3.0 or _escape > 0.0 else _stuck + delta
	if _stuck < 3.0 and _idle < IDLE_S:
		return
	_idle = 0.0
	troubles += 1
	_tries += 1
	_calm = 0.0
	_stuck = 0.0
	_escape = 2.5 * _tries
	_retrace = true
	_side = -_side if _passing > 0.0 else _free_side()
	_passing = 11.0
	if _tries > (PATIENCE if tail == null else CAUTION):
		release("lost")
