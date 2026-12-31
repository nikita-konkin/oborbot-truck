class_name Scenery
extends Node3D
## Fills the land between the landmarks: thicker forest, bushes and stones,
## power lines, guardrails, bus stops, and the clutter around every house.
##
## Build it after the snow banks, because their openings show where vehicles
## leave the road and nothing may stand there.

const SEED := 20330
const COMPANIONS := 2
const BELT_STEP_M := 11.0
const POLE_STEP_M := 42.0
const LAMP_STEP_M := 46.0
const LAMP_HEAD := Vector3(-2.34, 7.75, 0.0)
const DRIFT_EXIT_M := 16.0
const POI_CLEAR_M := 22.0
const RAIL_M := 4.0
const STOP_GAP_M := 900.0
const WIRE_X := [-0.9, 0.0, 0.9]
const WIRE_Y := 8.55
const RING := [Vector2(1.0, 0.0), Vector2(0.309017, 0.951057), Vector2(-0.809017, 0.587785), Vector2(-0.809017, -0.587785), Vector2(0.309017, -0.951057)]
const YARDS := {
	"dacha_winter": ["firewood_stack", "snowman", "bush_a", "mailbox", "snow_heap", "bench", "tyre_stack", "bush_c", "oil_drum"],
	"khrushchevka_panel": ["dumpster", "bench", "notice_board", "trash_bin", "snow_heap", "electric_cabinet", "phone_booth", "bush_b", "snowman"],
	"tower_2033": ["dumpster", "bench", "trash_bin", "snow_heap", "electric_cabinet", "notice_board", "phone_booth"],
	"industrial_hangar": ["container_20", "pallet_stack", "crate_stack", "drum_group", "scrap_heap", "cable_reel", "gas_cylinders", "tyre_stack", "concrete_barrier", "snow_heap"],
}
const FENCES := {"dacha_winter": ["fence_wood", "fence_mesh"], "industrial_hangar": ["fence_concrete", "fence_mesh"]}

var _world: WorldBuilder
var _luck := RandomNumberGenerator.new()
var _glades := FastNoiseLite.new()
var _plot := Plot.new()
var _props := PropBatch.new()
var _forest := Forest.new()
var _lanterns := Lanterns.new()
var _wires := PackedVector3Array()
var roadside := Roadside.new()


func build(world: WorldBuilder) -> void:
	name = "Scenery"
	_world = world
	_luck.seed = SEED
	_glades.seed = SEED
	_glades.frequency = 0.006
	_reserve()
	_delivery()
	var port := Port.new()
	add_child(port)
	port.build(world, _plot, _lanterns)
	var works := Works.new()
	add_child(works)
	works.build(world, _plot, _lanterns)
	add_child(roadside)
	roadside.build(self, world, _plot, _lanterns)
	var neo := Neo.new()
	add_child(neo)
	neo.build(world, _plot, _lanterns)
	var services := Station.new()
	add_child(services)
	services.build(world, _plot, _lanterns, roadside)
	_string_wires()
	_light_trails()
	_raise_rails()
	_place_stops()
	var transport := Transport.new()
	add_child(transport)
	transport.build(self, world, _plot)
	_furnish_yards()
	_build_towers()
	_land_pods()
	var details := StreetDetails.new()
	add_child(details)
	details.build(self)
	transport.markets(details)
	var people := People.new()
	add_child(people)
	people.build(self, details)
	_thicken()
	_dress_shore()
	world._build_solids(self, _props.lay(self))
	_forest.name = "Undergrowth"
	add_child(_forest)
	_forest.lay()
	world.settle(_forest)
	_hang_wires()
	_lanterns.name = "Lanterns"
	add_child(_lanterns)
	_lanterns.light()


func spots() -> Array[Dictionary]:
	return _props.spots()


func _reserve() -> void:
	_world.sites.reserve(_plot)
	for courier in _world.couriers:
		for path in courier.rounds:
			for i in range(1, path.size()):
				var count := ceili(path[i - 1].distance_to(path[i]))
				for step in count + 1:
					var at := path[i - 1].lerp(path[i], float(step) / count)
					_plot.take(at.x, at.z, 1.6)
	for house: Dictionary in _world._houses:
		_plot.take(house.x, house.z, Vector2(house.w, house.d).length() * 0.5)
		if house.archetype == "dacha_winter":
			var gate: Vector3 = Vector3(house.x, 0, house.z) + Basis(Vector3.UP, house.yaw).z * (house.d * 0.5 + 2.6)
			_plot.take(gate.x, gate.z, 1.6)
	for place: Dictionary in _world.pois.values():
		_plot.take(place.x, place.z, POI_CLEAR_M)
	for spot in _world.tree_spots:
		_plot.take(spot.x, spot.z, 1.0)
	for i in _world.snowdrift_centers.size():
		_plot.take(_world.snowdrift_centers[i].x, _world.snowdrift_centers[i].z, _world.snowdrift_radii[i] + DRIFT_EXIT_M)
	for spot in _world.streetlight_positions:
		_plot.take(spot.x, spot.z, 1.5)


func _delivery() -> void:
	for index in _world.couriers.size():
		var path := _world.couriers[index].rounds[0]
		var back := path[0] - path[1]
		back.y = 0
		var model: String = ["bread_kiosk", "post_kiosk", "rover_dock"][index % 3]
		_counter(model, path[0], back.normalized())


func _counter(model: String, start: Vector3, back: Vector3) -> void:
	for distance: float in [5.2, 7.5, 10.0, 13.0]:
		for offset in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
			var way := back.rotated(Vector3.UP, offset * PI / 6)
			var at := start + way * distance
			if _put(model, at.x, at.z, _facing(-way), 3.2, 3.0):
				return


func _open(x: float, z: float, radius: float, verge: float) -> bool:
	if not _plot.vacant(x, z, radius) or _world.banks.trodden(x, z):
		return false
	if _world._road_index.has_road(x, z, 1.0):
		return false
	for dir: Vector2 in RING:
		if _world._road_index.has_road(x + dir.x * verge, z + dir.y * verge, 1.0):
			return false
	return true


func _put(model: String, x: float, z: float, basis: Basis, radius: float, verge := 1.5, sink := 0.05) -> bool:
	if not _open(x, z, radius, verge):
		return false
	_plot.take(x, z, radius)
	_props.add(model, Transform3D(basis, Vector3(x, _world.sample_height(x, z) - sink, z)))
	return true


func _facing(way: Vector3) -> Basis:
	return Basis(Vector3.UP.cross(way).normalized(), Vector3.UP, way.normalized())


func _spun(size := 1.0) -> Basis:
	return Basis(Vector3.UP, _luck.randf() * TAU).scaled(Vector3.ONE * size)


# Calls visit(point, direction, half width) every step along the roads.
func _walk(kinds: Array, step: float, visit: Callable) -> void:
	for road: Dictionary in _world.get_map_roads():
		if not road.kind in kinds:
			continue
		var half: float = _world._road_half_width(road.kind)
		var ahead := step * 0.5
		for i in range(1, road.pts.size()):
			var a := Vector3(road.pts[i - 1][0], 0.0, road.pts[i - 1][2])
			var b := Vector3(road.pts[i][0], 0.0, road.pts[i][2])
			var length := a.distance_to(b)
			while ahead < length:
				visit.call(a.lerp(b, ahead / length), (b - a) / length, half)
				ahead += step
			ahead -= length


func _string_wires() -> void:
	var line := {"last": Vector3.INF, "count": 0}
	_walk(["secondary", "forest_trail"], POLE_STEP_M, func(at: Vector3, way: Vector3, half: float) -> void:
		var spot := at + Vector3(way.z, 0.0, -way.x) * (half + 5.2)
		if _glades.get_noise_2d(at.x * 0.4 + 900.0, at.z * 0.4) < -0.05 or _world.sample_height(spot.x, spot.z) < 0.6 or _world.is_city(spot):
			line.last = Vector3.INF
			return
		var braced: bool = line.count % 6 == 0
		if not _put("power_pole_braced" if braced else "power_pole", spot.x, spot.z, _facing(way), 0.8, 2.5, 0.2):
			line.last = Vector3.INF
			return
		line.count += 1
		var foot := Vector3(spot.x, _world.sample_height(spot.x, spot.z), spot.z)
		if line.last.is_finite() and line.last.distance_to(foot) < POLE_STEP_M * 1.4:
			_sag(line.last, foot)
		line.last = foot)


# Old wooden lamps keep to the side of the road that the wires leave free.
func _light_trails() -> void:
	_walk(["forest_trail", "secondary"], LAMP_STEP_M, func(at: Vector3, way: Vector3, half: float) -> void:
		var out := Vector3(-way.z, 0.0, way.x)
		var spot := at + out * (half + 2.6)
		if _glades.get_noise_2d(at.x * 0.5 - 700.0, at.z * 0.5) < (0.0 if half < 3.0 else 0.16) or _world.sample_height(spot.x, spot.z) < 0.6 or _world.is_city(spot):
			return
		var turn := _facing(-way)
		if _put("lamp_pole", spot.x, spot.z, turn, 1.2, 1.4, 0.12):
			_lanterns.heads.append(Vector3(spot.x, _world.sample_height(spot.x, spot.z), spot.z) + turn * LAMP_HEAD))


func _sag(from: Vector3, to: Vector3) -> void:
	var side := Vector3.UP.cross(to - from).normalized()
	for aside: float in WIRE_X:
		var a := from + side * aside + Vector3.UP * WIRE_Y
		var b := to + side * aside + Vector3.UP * WIRE_Y
		for k in 8:
			for t: float in [k / 8.0, (k + 1) / 8.0]:
				_wires.append(a.lerp(b, t) - Vector3.UP * 3.2 * t * (1.0 - t))


func _hang_wires() -> void:
	var chunks := {}
	for i in range(0, _wires.size(), 2):
		var home := Vector2i(floori(_wires[i].x / 400.0), floori(_wires[i].z / 400.0))
		if not chunks.has(home):
			chunks[home] = PackedVector3Array()
		chunks[home].append_array([_wires[i], _wires[i + 1]])
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.03, 0.035, 0.045)
	for home: Vector2i in chunks:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = chunks[home]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
		mesh.surface_set_material(0, ink)
		var wires := MeshInstance3D.new()
		wires.name = "Wires_%d_%d" % [home.x, home.y]
		wires.mesh = mesh
		wires.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wires.visibility_range_end = 480.0
		add_child(wires)


# Rails stand where the land falls away beside a fast road.
func _raise_rails() -> void:
	_walk(["highway", "secondary"], RAIL_M, func(at: Vector3, way: Vector3, half: float) -> void:
		for side: float in [-1.0, 1.0]:
			var out := Vector3(-way.z, 0.0, way.x) * side
			var spot := at + out * (half + 1.35)
			var brink := at + out * (half + 9.0)
			var level := _world.sample_height(spot.x, spot.z)
			if level - _world.sample_height(brink.x, brink.z) < 0.9 or level < 0.3 or _mouth(at, way, out, half):
				continue
			var ahead := spot + way * RAIL_M * 0.5
			var back := spot - way * RAIL_M * 0.5
			var slope := (_world.sample_height(ahead.x, ahead.z) - _world.sample_height(back.x, back.z)) / RAIL_M
			var along := (way + Vector3.UP * slope).normalized() * side * -1.0
			var face := -out
			_put("guardrail", spot.x, spot.z, Basis(along, face.cross(along), face), 0.4, 0.2))


# A side road, a yard or a stop needs room to swing a trailer.
func _mouth(at: Vector3, way: Vector3, out: Vector3, half: float) -> bool:
	for along: float in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		for aside: float in [3.5, 7.0]:
			var probe := at + way * along + out * (half + aside)
			if _world.banks.trodden(probe.x, probe.z) or not _world._road_kind_at(probe.x, probe.z, 1.0).is_empty():
				return true
	return false


func _place_stops() -> void:
	var stops: Array[Vector3] = []
	_walk(["highway", "secondary"], 60.0, func(at: Vector3, way: Vector3, half: float) -> void:
		if _plot.vacant(at.x, at.z, 45.0) or stops.any(func(stop: Vector3) -> bool: return stop.distance_to(at) < STOP_GAP_M):
			return
		var out := Vector3(-way.z, 0.0, way.x)
		var spot := at + out * (half + 4.6)
		if _mouth(at, way, out, half) or not _put("bus_stop", spot.x, spot.z, _facing(-out), 3.0, 2.2, 0.17):
			return
		stops.append(at)
		var bin := spot + way * 4.0
		_put("trash_bin", bin.x, bin.z, _facing(-out), 0.4))


func _furnish_yards() -> void:
	for house: Dictionary in _world._houses:
		var kind: String = house.archetype
		var turn := Basis(Vector3.UP, house.yaw)
		if kind == "dacha_winter":
			var sill := Vector3(-0.8, 2.19, 7.1) if house.model == "izba" else Vector3(0, 2.15, 4.75)
			_lanterns.window(Vector3(house.x, house.y, house.z) + turn * sill, turn.z)
		var stock: Array = YARDS[kind]
		var reach := 3.4 if kind == "industrial_hangar" else 2.3
		for i in _luck.randi_range(2, 5):
			var side := Basis(Vector3.UP, _luck.randi_range(0, 3) * PI * 0.5)
			var depth: float = (house.d if absf(side.z.z) > 0.5 else house.w) * 0.5 + reach
			var width: float = (house.w if absf(side.z.z) > 0.5 else house.d) * 0.42
			var spot := Vector3(house.x, 0.0, house.z) + turn * side * Vector3(_luck.randf_range(-width, width), 0.0, depth)
			var model: String = stock[_luck.randi() % stock.size()]
			_put(model, spot.x, spot.z, turn * side * Basis(Vector3.UP, _luck.randf_range(-0.12, 0.12)), 1.6)
		if FENCES.has(kind) and _luck.randf() < 0.7:
			_enclose(house, turn, FENCES[kind][_luck.randi() % 2])
		elif kind == "khrushchevka_panel" and _luck.randf() < 0.3:
			var back := Vector3(house.x, 0.0, house.z) + turn * Vector3(0.0, 0.0, -house.d * 0.5 - 13.0)
			_put("garage_row", back.x, back.z, turn, 6.0, 7.0, 0.15)


# Three sides are fenced and the front stays open. Gaps come free wherever
# a road, a way or a neighbour is in the line.
func _enclose(house: Dictionary, turn: Basis, model: String) -> void:
	var wide := ceili((house.w * 0.5 + 6.0) / 1.5) * 1.5
	var deep := ceili((house.d * 0.5 + 6.0) / 1.5) * 1.5
	var center := Vector3(house.x, 0.0, house.z)
	for side: Array in [[Vector3(0, 0, -deep), wide, PI], [Vector3(-wide, 0, 0), deep, -PI * 0.5], [Vector3(wide, 0, 0), deep, PI * 0.5]]:
		var basis := turn * Basis(Vector3.UP, side[2])
		var count := roundi(side[1] * 2.0 / 3.0)
		for i in count:
			var spot: Vector3 = center + turn * side[0] + basis.x * ((i + 0.5) * 3.0 - count * 1.5)
			var rise := basis.x * 1.5
			var slope := (_world.sample_height(spot.x + rise.x, spot.z + rise.z) - _world.sample_height(spot.x - rise.x, spot.z - rise.z)) / 3.0
			if absf(slope) < 0.4:
				_put(model, spot.x, spot.z, basis * Basis(Vector3(1, slope, 0), Vector3.UP, Vector3.BACK), 0.35, 1.6, 0.12)


func _build_towers() -> void:
	var towers: Array[Vector3] = []
	for house: Dictionary in _world._houses:
		var at := Vector3(house.x, 0.0, house.z)
		if house.archetype != "industrial_hangar" or towers.any(func(tower: Vector3) -> bool: return tower.distance_to(at) < 1300.0):
			continue
		var turn := Basis(Vector3.UP, house.yaw)
		var spot: Vector3 = at + turn.x * (house.w * 0.5 + 12.0)
		if not _put("water_tower", spot.x, spot.z, turn, 3.0, 5.0):
			continue
		towers.append(at)
		for i in 12:
			var joint := at + turn * Vector3(i * 6.0 - 36.0, 0.0, -house.d * 0.5 - 10.0)
			_put("heat_pipe", joint.x, joint.z, turn, 1.5, 3.0, 0.1)


# The experimental plastic houses of the seventies ended up in dacha woods.
func _land_pods() -> void:
	var pods: Array[Vector3] = []
	for house: Dictionary in _world._houses:
		var at := Vector3(house.x, 0.0, house.z)
		if house.archetype != "dacha_winter" or pods.any(func(pod: Vector3) -> bool: return pod.distance_to(at) < 1500.0):
			continue
		var turn := Basis(Vector3.UP, house.yaw)
		var spot: Vector3 = at + turn.x * (house.w * 0.5 + 13.0)
		if _put("moon_house", spot.x, spot.z, turn, 5.0, 7.0):
			pods.append(at)


func _thicken() -> void:
	for tree in _world.tree_spots.duplicate():
		for i in COMPANIONS:
			var spot: Vector2 = Vector2(tree.x, tree.z) + Vector2.from_angle(_luck.randf() * TAU) * _luck.randf_range(4.0, 17.0)
			_plant(spot.x, spot.y)
	_walk(["highway", "secondary"], BELT_STEP_M, func(at: Vector3, way: Vector3, half: float) -> void:
		var out := Vector3(-way.z, 0.0, way.x)
		for side: float in [-1.0, 1.0]:
			var glade := _glades.get_noise_2d(at.x + side * 300.0, at.z)
			var brush := at + out * side * (half + _luck.randf_range(4.0, 12.0))
			if _luck.randf() < 0.22:
				_undergrow(brush)
			if glade > -0.02:
				_stand(at, way, side * half, 2))
	_walk(["forest_trail"], BELT_STEP_M, func(at: Vector3, way: Vector3, half: float) -> void:
		for side: float in [-1.0, 1.0]:
			var brush := at + Vector3(-way.z, 0.0, way.x) * side * (half + _luck.randf_range(3.0, 11.0))
			if _luck.randf() < 0.45:
				_undergrow(brush)
			_stand(at, way, side * half, 4))


# Trees of one step along a road, thickest at its edge. A minus in front of the
# half width means the left side.
func _stand(at: Vector3, way: Vector3, half: float, count: int) -> void:
	var out := Vector3(-way.z, 0.0, way.x) * signf(half)
	for i in count:
		var spot := at + out * (absf(half) + 5.5 + 38.0 * _luck.randf() * _luck.randf_range(0.3, 1.0)) + way * _luck.randf_range(-0.5, 0.5) * BELT_STEP_M
		_plant(spot.x, spot.z)
	if _luck.randf() < 0.5:
		var edge := at + out * (absf(half) + _luck.randf_range(4.5, 13.0)) + way * _luck.randf_range(-0.5, 0.5) * BELT_STEP_M
		_plant(edge.x, edge.z, true)


func _plant(x: float, z: float, young := false) -> void:
	var level := _world.sample_height(x, z)
	if level < 0.9 or _world.is_city(Vector3(x, level, z)) or not _open(x, z, 1.7, 5.0):
		return
	_plot.take(x, z, 1.0)
	_forest.plant(Vector3(x, level, z), _luck.randf_range(0.18, 0.45) if young else _luck.randf_range(0.8, 1.25), young)


func _undergrow(at: Vector3) -> void:
	if _world.sample_height(at.x, at.z) < 0.5:
		return
	var model: String = ["bush_a", "bush_b", "bush_c", "dry_grass", "dry_grass", "dry_grass", "stump", "log_fallen", "rock_a", "rock_b"][_luck.randi() % 10]
	_put(model, at.x, at.z, _spun(_luck.randf_range(0.75, 1.3)), 0.7, 2.6, 0.06)


# Reeds and boulders follow the waterline, pressure ridges lie just off it.
func _dress_shore() -> void:
	var step := (_world.terrain_x_max - _world.terrain_x_min) / float(_world.terrain_grid_size - 1)
	for row in _world.terrain_grid_size - 1:
		for column in _world.terrain_grid_size - 1:
			var dry := _world._height_at(row, column) > 0.05
			if dry == (_world._height_at(row, column + 1) > 0.05) and dry == (_world._height_at(row + 1, column) > 0.05):
				continue
			for i in 4:
				var x := _world.terrain_x_min + (column + _luck.randf()) * step
				var z := _world.terrain_z_min + (row + _luck.randf()) * step
				var level := _world.sample_height(x, z)
				if level < 0.02:
					if i == 0 and _luck.randf() < 0.35:
						_put("ice_hummock", x, z, _spun(_luck.randf_range(0.6, 1.3)), 2.5, 9.0, 0.02)
				elif level < 1.3:
					_put(["reeds", "reeds", "rock_b", "rock_c"][_luck.randi() % 4], x, z, _spun(_luck.randf_range(0.8, 1.4)), 1.0, 4.0, 0.1)
