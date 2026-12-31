extends SceneTree
## Surveys the built carriageways and both sides of each transfer to a structure.

var world := WorldBuilder.new()
var structures := LandmarkBuilder.new()
var failures := PackedStringArray()
var notes := PackedStringArray()
var space: PhysicsDirectSpaceState3D


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	root.add_child(structures)
	structures.build_all(world)
	structures.set_zsd_gates_open(true)
	await physics_frame
	await physics_frame
	space = world.get_world_3d().direct_space_state
	var roads := world.get_map_roads()
	for i in roads.size():
		var road: Dictionary = roads[i]
		var strip := world._subdivide_strip(road.pts, 8, road.kind != "zsd")
		if strip.size() < 2:
			notes.append("Road %d lacks a usable segment" % i)
			continue
		for end in [0, -1]:
			var point := strip[end] * Vector3(1, 0, 1)
			var away := (strip[1 if end == 0 else -2] * Vector3(1, 0, 1)).direction_to(point)
			var title := "%s %d/%d" % [road.kind, i, end]
			_ground(title, point - away * 0.18)
			_lanes(title, strip, end, world._road_half_width(road.kind) * 0.5)
			_gap(title, point, away, road.kind == "zsd")
		if road.kind == "dam":
			for point in strip:
				_ground("Dam %d" % i, point)
	for junction: Dictionary in world._junctions:
		_ground("Junction", Vector3(junction.x, 0, junction.z))
	for name in ["Entrance", "Exit"]:
		var mouth := structures.get_node("TunnelS1/" + name) as Node3D
		_walk("Tunnel " + name, mouth, 0, 11, 2.5, true)
		var gap: float = world.road_clearance_info(mouth.global_position.x, mouth.global_position.z).edge_dist
		if gap > 0.3:
			failures.append("Tunnel %s opens on ice at %s" % [name, mouth.global_position])
	for gate: Node3D in [structures.get_node("ZsdViaduct/ZsdGateNorth"), world.plaza]:
		var at := gate.global_position
		var lane := world.road_clearance_info(at.x, at.z)
		if lane.center_dist > 0.3 or absf(gate.global_basis.z.dot(Vector3(lane.tangent.x, 0, lane.tangent.y))) < 0.999:
			failures.append("%s off axis by %.2f m at %s" % [gate.name, lane.center_dist, at])
		_walk(gate.name, gate, -32, 32, 3.9)
	for id in ["gorskaya_dam_entry", "dam_dps_post"]:
		var dam := structures.get_node("DamSluiceGantry/" + id) as Node3D
		_walk(id, dam, -30, 30, 2.7)
	_bridge()
	print("Surveyed %d ends, %d junctions, dams, portals and tolls, %d observations" % [roads.size() * 2, world._junctions.size(), notes.size()])
	for note in notes:
		print(note)
	for failure in failures:
		printerr(failure)
	quit(1 if failures else 0)


func _ground(title: String, point: Vector3) -> void:
	if world.banks.heap(point).y > 0.15:
		failures.append("%s bank at %s" % [title, point])
	for shift: float in [0.0, 0.1, -0.1]:
		var spot := world.above_ground(point + Vector3.RIGHT * shift, 0)
		var hit := _hit(spot)
		if hit.is_empty():
			continue
		if hit.collider.name not in ["AsphaltCollider", "TrailCollider"] and not structures.get_node("TunnelS1").is_ancestor_of(hit.collider):
			continue
		if absf(hit.position.y - spot.y) > 0.15:
			failures.append("%s step above the adjoining terrain at %s" % [title, spot])
		return
	notes.append("%s lacks pavement at %s" % [title, point])


func _lanes(title: String, strip: PackedVector3Array, end: int, width: float) -> void:
	var distance := 0.0
	var index := end
	var step := 1 if end == 0 else -1
	while distance < 12 and absi(index - end) < strip.size() - 1:
		var a := strip[index]
		index += step
		var b := strip[index]
		var side := a.direction_to(b).cross(Vector3.UP).normalized() * width
		var length := a.distance_to(b)
		for i in ceili(length):
			var spot := a.move_toward(b, i)
			if world.banks.heap(spot + side).y > 0.15 or world.banks.heap(spot - side).y > 0.15:
				failures.append("%s bank across a lane near %s" % [title, spot])
				return
		distance += length


func _paved(point: Vector3) -> bool:
	var hit := _hit(world.above_ground(point, 0))
	return not hit.is_empty() and hit.collider.name in ["AsphaltCollider", "TrailCollider"]


func _hit(point: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.38, point - Vector3.UP * 0.38, WorldBuilder.WORLD_LAYER))


func _gap(title: String, point: Vector3, away: Vector3, toll: bool) -> void:
	if _paved(point + away * 0.15):
		return
	for i in range(2, 81):
		var spot := point + away * (i * 0.15)
		if _paved(spot):
			if i > 2:
				var message := "%s forward gap %.2f m at %s" % [title, i * 0.15, point]
				if toll:
					failures.append(message)
				else:
					notes.append(message)
			return
	if toll:
		failures.append("%s lacks a connection at %s" % [title, point])


func _bridge() -> void:
	var bridge := structures.get_node("ZsdViaduct")
	var count := 0
	var tip := Vector3.INF
	for span: Node3D in bridge.get_children():
		if not span.name.begins_with("Span"):
			continue
		count += 1
		var deck := span.get_child(0).get_child(0) as CollisionShape3D
		var length: float = deck.shape.size.z - 1.7
		var start := span.to_global(Vector3.FORWARD * length * 0.5)
		if tip.is_finite() and (absf(tip.y - start.y) > 0.15 or Vector2(tip.x - start.x, tip.z - start.z).length() > 0.3):
			failures.append("ZSD spans separate at %s" % start)
		tip = span.to_global(Vector3.BACK * length * 0.5)
		for lane: float in [-3.9, 3.9]:
			var last := INF
			for i in ceili(length * 5) + 1:
				var point := span.to_global(Vector3(lane, 0, i * 0.2 - length * 0.5))
				var hit := _hit(point)
				if hit.is_empty() or is_finite(last) and absf(hit.position.y - last) > 0.15:
					failures.append("ZSD deck gap or step at %s" % point)
					break
				last = hit.position.y
	if count < 3:
		failures.append("ZSD lacks both ramps and a deck")
	var waterfront := world.get_node("Waterfront/StrelnaViaduct") as Node3D
	_walk("Waterfront", waterfront, -159, 159, 3.5, false, 12.0)
	for end in [-168, 168]:
		var point := waterfront.to_global(Vector3(0, 12, end))
		if _hit(point).is_empty():
			notes.append("Isolated waterfront span ends at %s" % point)


func _walk(title: String, frame: Node3D, start: int, end: int, offset: float, ice := false, height := 0.0) -> void:
	for lane: float in [-offset, offset]:
		var previous := INF
		for index in range(end * 5, start * 5 - 1, -1):
			var spot := frame.to_global(Vector3(lane, 0, index * 0.2))
			spot.y = world.sample_height(spot.x, spot.z) + height if not is_finite(previous) else previous
			var hit := _hit(spot)
			if hit.is_empty() or not ice and hit.collider.name in ["TerrainCollider", "IceExtensionCollider"]:
				failures.append("%s missing surface at %s" % [title, spot])
				break
			if world.banks.heap(spot).y > 0.15 or is_finite(previous) and absf(hit.position.y - previous) > 0.15:
				failures.append("%s bank or step at %s" % [title, spot])
				break
			previous = hit.position.y
