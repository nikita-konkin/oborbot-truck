extends SceneTree
## Checks landmark budgets, road clearance and both directions through the southern toll gate.

const BUDGETS := {
	"garage_office": [14000, 600], "scrap_gate": [9000, 400], "park_pavilion": [7000, 300],
	"crystal_dome": [14000, 700], "toll_plaza": [14000, 600], "lock_gate": [15000, 600],
	"bridge_span": [6000, 250], "bridge_pier": [2000, 100], "icebreaker": [30000, 1200],
	"container_ship": [30000, 1200],
}
const HUBS := {
	"gsk_u_deda": "garage_office", "zelenogorsk": "garage_office", "kronstadt": "garage_office",
	"bronka": "scrap_gate", "peterhof": "park_pavilion", "crystal_island": "crystal_dome",
	"kpp_strelna": "toll_plaza",
}

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_detached()
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	var links := planner.links()
	world.raise_banks(links)
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	var landmarks := LandmarkBuilder.new()
	root.add_child(landmarks)
	landmarks.build_all(world)
	var infra := RoadInfrastructure.new()
	root.add_child(infra)
	infra.build_all(world)
	await physics_frame
	await physics_frame
	for model: String in BUDGETS:
		var copies := world.find_children(model + "_near", "MeshInstance3D", true, false)
		_check(not copies.is_empty(), "Missing landmark " + model)
		for near: MeshInstance3D in copies:
			var far := near.get_parent().get_node(model + "_far") as MeshInstance3D
			_check(near.global_transform == far.global_transform and near.visibility_range_end == far.visibility_range_begin, "Detail gap on " + model)
			_mesh(near, BUDGETS[model][0])
			_mesh(far, BUDGETS[model][1])
			if model != "toll_plaza":
				_clear(world, near, links)
			if model in ["icebreaker", "container_ship", "lock_gate", "garage_office", "park_pavilion", "scrap_gate", "crystal_dome"]:
				_vacancy(near)
			_check(not scenery._plot.vacant(near.global_position.x, near.global_position.z, 0.1), "Unreserved site at " + str(near.global_position))
	var bridge := world.get_node("Waterfront/StrelnaViaduct")
	_check(bridge.find_children("bridge_span_near", "MeshInstance3D", true, false).size() == 8, "Viaduct lost a span")
	for span: MeshInstance3D in bridge.find_children("bridge_span_near", "MeshInstance3D", true, false):
		_check(is_equal_approx(span.global_position.y, 12.0), "Viaduct misses pier tops")
	var city := world.get_node("Megalopolis")
	var towers := city.find_children("tower_*", "MeshInstance3D", false, false)
	_check(towers.size() == 22 and towers.all(func(tower: MeshInstance3D) -> bool: return tower.visibility_range_end == 0), "Wrong tower count or range")
	_check(_unboxed(city), "Old tower blocks remain")
	for id: String in HUBS:
		var hub := world.get_node("Hub_" + id)
		_check(_unboxed(hub), "Old depot blocks remain at " + id)
		var model := hub.find_child(HUBS[id] + "_near", true, false) as MeshInstance3D
		_check(model != null, "Missing hub building at " + id)
		if model == null:
			continue
		match HUBS[id]:
			"garage_office":
				var sign := model.get_parent().get_node_or_null("Plate") as Label3D
				_check(sign != null and not sign.text.is_empty() and sign.position.distance_to(Vector3(5.5, 5.88, 5.9)) < 0.1, "Missing garage plate at " + id)
				_check(_passage(model, 5.5, 3, 17), "Truck cannot enter " + id)
			"scrap_gate":
				_check(_passage(model, 0, -6, 8), "Trailer catches the scrap gate")
			"toll_plaza":
				await _tolls(world, landmarks, planner, model)
	print("Landmark failures ", _failures)
	quit(1 if _failures else 0)


func _detached() -> void:
	var hub := Node3D.new()
	hub.position = Vector3(481, 9, -327)
	hub.rotation.y = 0.63
	var sites := BaySites.new()
	var offset := Transform3D(Basis.IDENTITY, Vector3(13, 0, 27))
	sites.place(hub, "park_pavilion", offset)
	var plot := Plot.new()
	sites.reserve(plot)
	var spot := hub.transform * offset.origin
	hub.free()
	_check(not plot.vacant(spot.x, spot.z, 1), "Detached hub reserves the wrong ground")


func _mesh(copy: MeshInstance3D, budget: int) -> void:
	_check(copy.mesh.get_faces().size() <= 3 * budget, "Triangle budget exceeded on " + copy.name)
	for i in copy.mesh.get_surface_count():
		var material := copy.get_active_material(i)
		_check(material != null and material.resource_name.is_empty(), "Unresolved material on %s surface %d" % [copy.name, i])


func _unboxed(site: Node) -> bool:
	for item: MeshInstance3D in site.find_children("*", "MeshInstance3D", false, false):
		if item.mesh is BoxMesh:
			return false
	return true


func _clear(world: WorldBuilder, mesh: MeshInstance3D, links: PackedVector2Array) -> void:
	var bounds := mesh.mesh.get_aabb()
	for i in range(13):
		for j in range(25):
			var at := mesh.to_global(bounds.position + bounds.size * Vector3(i / 12.0, 0, j / 24.0))
			if world.road_clearance_info(at.x, at.z).edge_dist < 0:
				_check(false, "%s crosses a road at %s" % [mesh.name, at])
				return
	if mesh.name not in ["container_ship_near", "icebreaker_near", "lock_gate_near", "bridge_pier_near"]:
		return
	for z in range(floori(bounds.position.z), ceili(bounds.end.z) + 1, 4):
		var spot := mesh.to_global(Vector3(0, 0, z))
		var point := Vector2(spot.x, spot.z)
		_check(world.sample_height(spot.x, spot.z) < 0.1, "%s stranded ashore at %s" % [mesh.name, spot])
		for i in range(0, links.size(), 2):
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point, links[i], links[i + 1])) < bounds.size.x * 0.5 + 4:
				_check(false, "%s blocks a route at %s" % [mesh.name, point])
				return


func _vacancy(mesh: MeshInstance3D) -> void:
	var shape := BoxShape3D.new()
	var bounds := mesh.mesh.get_aabb()
	shape.size = bounds.size - Vector3.UP
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = mesh.global_transform.translated_local(bounds.get_center() + Vector3.UP * 0.5)
	query.exclude = [mesh.get_node("../Shell").get_rid()]
	var hits := mesh.get_world_3d().direct_space_state.intersect_shape(query)
	_check(hits.is_empty(), "%s overlaps another structure at %s" % [mesh.name, mesh.global_position])


func _tolls(world: WorldBuilder, landmarks: LandmarkBuilder, planner: RoutePlanner, gate: MeshInstance3D) -> void:
	var lane := world.road_clearance_info(gate.global_position.x, gate.global_position.z)
	_check(lane.center_dist < 0.2 and gate.global_basis.z.dot(Vector3(lane.tangent.x, 0, lane.tangent.y)) > 0.999, "Plaza misaligned with ZSD")
	_check(landmarks.get_zsd_gate_positions()[1].distance_to(gate.global_position) < 2, "Southern toll trigger misses the plaza")
	_check(world._zsd_barriers.size() == 2 and world._zsd_lights.size() >= 2, "Missing toll arms or signals")
	for open in [true, false]:
		world.set_zsd_open(open)
		await physics_frame
		await physics_frame
		if open:
			_approach(world, planner, gate)
		for x in [-3.9, 3.9]:
			_check(_passage(gate, x, -12, 12) == open, "Wrong clearance at lane %s when open=%s" % [x, open])
		for signal_lamp in world._zsd_lights:
			var color: Color = signal_lamp.material_override.emission
			_check((color.g > color.r) == open, "Wrong gate colour when open=%s" % open)


func _approach(world: WorldBuilder, planner: RoutePlanner, gate: MeshInstance3D) -> void:
	var truck := TruckController.new()
	var pilot := preload("res://scripts/autopilot.gd").new(world, truck, planner, func(): return [], func(): return Vector3.INF)
	for side in [-1, 1]:
		pilot._path.clear()
		for i in range(-10, 11):
			var point := gate.to_global(Vector3(0, 0, i * side * 6))
			pilot._path.append(Vector2(point.x, point.z))
		_check(_passage(gate, -side * pilot._berth(10), -12, 12), "Autopilot steers a trailer into the median")
	pilot.free()
	truck.free()


func _passage(gate: Node3D, x: float, start: int, end: int) -> bool:
	var trailer := BoxShape3D.new()
	trailer.size = Vector3(2.6, 4.1, 14)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = trailer
	query.collision_mask = WorldBuilder.WORLD_LAYER
	for z in range(start, end + 1):
		query.transform = gate.global_transform.translated_local(Vector3(x, 2.55, z))
		if not gate.get_world_3d().direct_space_state.intersect_shape(query).is_empty():
			return false
	return true


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr(message)
