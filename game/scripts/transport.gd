class_name Transport
extends Node3D
## Reserves parking spaces, loading areas and abandoned vehicles before the yards fill up.

const WRECKS := ["wreck_hatch", "wreck_sedan", "wreck_van"]
const TRAILERS := ["trailer_flatbed", "trailer_lowboy", "trailer_reefer", "trailer_container", "trailer_tanker", "trailer_logs"]
const LOADS := {"trailer_flatbed": ["cargo_generator", Vector3(0, 1.48, 0)], "trailer_lowboy": ["cargo_transformer", Vector3(0, 1.09, 1)]}

var _world: WorldBuilder
var _plot: Plot
var _cars := 0
var _wrecks := 0
var _delivery := false


func build(scene: Scenery, world: WorldBuilder, plot: Plot) -> void:
	name = "Transport"
	_world = world
	_plot = plot
	_harbour()
	_landmarks()
	for gate: MeshInstance3D in scene.get_node("Works").find_children("gatehouse_near_*", "MeshInstance3D", false, false):
		var yard := gate.transform
		for i in 3:
			_park("depot", TRAILERS[i], yard * Vector3(16 + i * 16, 0, -22), yard.basis.get_euler().y, 7.5)
		_park("depot", "forklift", yard * Vector3(11, 0, -10), yard.basis.get_euler().y + PI / 2, 2.2, 6)
	for motel: MeshInstance3D in scene.get_node("Services").find_children("motel_detail", "MeshInstance3D", true, false):
		_row("motel", motel.global_transform, 13, 9)
	for poi: Dictionary in world.pois.values():
		if poi.has("fuel"):
			_row("station", Transform3D(Basis(Vector3.UP, poi.get("yaw", 0.0)), world.poi_position(poi.id)), 25, -5)
	_houses()
	_edges(scene)


func markets(street: StreetDetails) -> void:
	for group: Array in street._groups.get("festive_tree", {}).values():
		for tree: Transform3D in group:
			for i in 12:
				var yaw := i * TAU / 12
				var point := tree.origin + Vector3.BACK.rotated(Vector3.UP, yaw) * 7
				if not _world._near_any_poi(point.x, point.z, 28) and _park("market", "cargo_trees", point, yaw + PI / 2, 2.8):
					break


func _harbour() -> void:
	var deck := Transform3D(Basis(Vector3.UP, PI), Port.BRONKA + Vector3.UP * 1.8)
	for item in [["cargo_servers", -58, 4], ["cargo_datacentre", -65, 2], ["forklift", -56, -3]]:
		_place("quay", item[0], deck.translated_local(Vector3(item[1], 0, item[2])), 3.5, 6 if item[0] == "forklift" else 0)
	_place("quay", "trailer_container", deck.translated_local(Vector3(68, 0, 0)), 7)
	var tug := deck.translated_local(Vector3(-32, -2.35, 18))
	tug.basis = tug.basis * Basis(Vector3.UP, PI / 2)
	_place("quay", "tug", tug, 15, 3)


func _landmarks() -> void:
	var frame := _world.passage.frame
	for i in range(-280, 281, 8):
		var middle := frame * Vector3(0, 0, i)
		_plot.take(middle.x, middle.z, 15)
	var shaft := frame * Vector3(-25, 0, -85)
	_park("tunnel", "vent_shaft", shaft, 0, 6)
	var island := _world.poi_position("crystal_island")
	for i in 16:
		var angle := i * TAU / 16
		if _park("island", "cargo_candy_arches", island + Vector3(cos(angle), 0, sin(angle)) * 32, PI / 2 - angle, 3.2):
			break
	for i in 16:
		var angle := PI + i * PI / 16
		var point := _world.poi_position("bronka") + Vector3(sin(angle), 0, cos(angle)) * (31 + i % 2 * 7)
		_wreck("scrap", point, angle * 3)


func _houses() -> void:
	var trailers := 0
	var farms := 0
	var dachas := 0
	var blocks := 0
	for house: Dictionary in _world._houses:
		var yard := Transform3D(Basis(Vector3.UP, house.yaw), Vector3(house.x, 0, house.z))
		var radius := Vector2(house.w, house.d).length() / 2
		if house.model == "factory":
			for side in [-1, 1]:
				var siding := yard * Vector3(side * (radius + 14), 0, 0)
				if _park("factory", "locomotive", siding, house.yaw, 12, 4):
					_rails(get_child(-1))
					break
			for i in TRAILERS.size():
				_park("factory", TRAILERS[i], yard * Vector3((i - 2.5) * 16, 0, -radius - 10), house.yaw, 7.5)
		elif house.model == "abandoned":
			_wreck("abandoned", yard * Vector3(radius + 4, 0, 3), house.yaw + 0.52)
		elif house.archetype == "industrial_hangar":
			if trailers < 24 and _park("depot", TRAILERS[trailers % TRAILERS.size()], yard * Vector3(radius + 9, 0, 0), house.yaw, 7.5):
				trailers += 1
		elif house.archetype == "dacha_winter":
			if farms < 8 and house.model == "izba" and _park("farm", "mtz_82", yard * Vector3(-radius - 4, 0, 3), house.yaw, 2.6, 3):
				farms += 1
			if dachas < 36 and _car("dacha", yard * Vector3(5, 0, radius + 3), house.yaw):
				dachas += 1
		elif blocks < 90 and roundi(house.x + house.z) % 3 == 0:
			var before := _cars
			_row("block", yard, 5, radius + 3)
			blocks += _cars - before


func _row(site: String, yard: Transform3D, x: float, z: float) -> void:
	for side in [-1, 1]:
		for i in 2:
			_car(site, yard * Vector3(side * (x + 6 * i), 0, z), yard.basis.get_euler().y)


func _car(site: String, point: Vector3, yaw: float) -> bool:
	var spec: Dictionary = TrafficManager.CARS[_cars % TrafficManager.CARS.size()]
	if _park(site, spec.path.get_file().get_basename(), point, yaw, 2.8, _cars % 6):
		_cars += 1
		return true
	return false


func _wreck(site: String, point: Vector3, yaw: float) -> void:
	if _park(site, WRECKS[_wrecks % 3], point, yaw, 3.1, _wrecks % 6):
		_wrecks += 1


func _edges(scene: Scenery) -> void:
	scene._walk(["forest_trail"], 1700, func(at: Vector3, way: Vector3, half: float) -> void:
		if _wrecks < 30 and _world.sample_height(at.x, at.z) > 1:
			_wreck("forest", at + way.cross(Vector3.UP) * (half + 8), atan2(way.x, way.z) + 0.48))
	var works := 0
	for road in _world.get_map_roads():
		if road.kind != "highway" or road.pts.size() < 5 or works >= 8:
			continue
		var mid: Array = road.pts[road.pts.size() / 2]
		var lane := _world.road_clearance_info(mid[0], mid[2])
		var shoulder: Vector2 = lane.nearest + lane.tangent.orthogonal() * (lane.half_w + 10)
		if _park("works", "excavator", Vector3(shoulder.x, 0, shoulder.y), atan2(lane.tangent.x, lane.tangent.y), 4.8, 6):
			works += 1


func _park(site: String, model: String, point: Vector3, yaw: float, radius: float, paint := 0) -> bool:
	if not _plot.vacant(point.x, point.z, radius) or _world.banks.trodden(point.x, point.z):
		return false
	if _world.road_clearance_info(point.x, point.z).edge_dist <= radius + 0.5:
		return false
	var pose := Station.grade(_world, point, yaw)
	if pose.origin.y < 0.1 and site not in ["island", "tunnel"]:
		return false
	if radius >= 7:
		for side in [-1, 1]:
			var end := pose * Vector3(0, 0, side * (radius - 1))
			if absf(_world.sample_height(end.x, end.z) - end.y) > 0.18:
				return false
	if pose.basis.y.y < 0.99:
		return false
	_place(site, model, pose, radius, paint)
	if model in LOADS:
		var cargo: Array = LOADS[model]
		var trees := model == "trailer_flatbed" and not _delivery
		_place(site, "cargo_trees" if trees else cargo[0], pose.translated_local(cargo[1]), 2.5, 6)
		_delivery = _delivery or trees
	return true


func _place(site: String, model: String, pose: Transform3D, radius: float, paint := 0) -> void:
	_plot.take(pose.origin.x, pose.origin.z, radius)
	var body := StaticBody3D.new()
	body.name = model + "_" + str(get_child_count())
	body.transform = pose
	body.collision_layer = WorldBuilder.WORLD_LAYER
	body.collision_mask = WorldBuilder.WORLD_LAYER
	body.set_meta("model", model)
	body.set_meta("site", site)
	body.set_meta("radius", radius)
	var bounds := TransportModel.pair(body, model, paint)
	var box := BoxShape3D.new()
	box.size = bounds.size
	var shape := CollisionShape3D.new()
	shape.name = "Box"
	shape.shape = box
	shape.position = bounds.get_center()
	body.add_child(shape)
	add_child(body)


func _rails(body: StaticBody3D) -> void:
	body.position += body.basis.y * 0.13
	for side in [-1, 1]:
		_beam(body, Vector3(side * 0.76, -0.06, 0), Vector3(0.1, 0.12, 23), "steel")
	var tie := BoxMesh.new()
	tie.size = Vector3(2.6, 0.10, 0.25)
	tie.material = Surfaces.cladding("planks")
	var poses: Array[Transform3D] = []
	for i in range(-11, 12):
		poses.append(Transform3D(Basis.IDENTITY, Vector3(0, -0.14, i)))
	var ties := PropBatch.batch(tie, poses, Vector3.ZERO, 210.0)
	ties.visibility_range_end = 210.0
	ties.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(ties)


func _beam(body: Node3D, at: Vector3, size: Vector3, material: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = Surfaces.cladding(material)
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.position = at
	beam.visibility_range_end = 210
	body.add_child(beam)
