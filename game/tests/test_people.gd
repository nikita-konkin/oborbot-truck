extends SceneTree
## Checks the winter crowd against the roads, terrain, shelters and service buildings.

const ROLES := {
	"attendant": 6, "mechanic": 12, "inspector": 1, "trucker_smoke": 10, "trucker_lean": 2,
	"loader": 15, "welder_man": 2, "walker_a": 12, "walker_b": 12, "walker_c": 12,
	"waiting_a": 3, "waiting_b": 3, "shoveler": 6, "fisherman": 5,
}

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for role in ROLES:
		_mesh(role, 5000)
		_mesh(role + "_far", 250)
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var landmarks := LandmarkBuilder.new()
	root.add_child(landmarks)
	landmarks.build_all(world)
	var roads := RoadInfrastructure.new()
	root.add_child(roads)
	roads.build_all(world)
	var street := Scenery.new()
	root.add_child(street)
	street.build(world)
	await physics_frame
	await physics_frame
	_market(street)
	var people := street.get_node_or_null("People")
	_check(people != null, "The streets lack people")
	if people:
		_crowd(people, street, world, planner.links())
	print("People failures ", _failures)
	quit(1 if _failures else 0)


func _mesh(model: String, limit: int) -> void:
	if not ResourceLoader.exists("res://assets/models/people/%s.glb" % model):
		_check(false, model + " is missing")
		return
	var mesh := PropBatch.shape("people", model)
	var triangles := 0
	for i in mesh.get_surface_count():
		triangles += mesh.surface_get_array_index_len(i) / 3
		var material := mesh.surface_get_material(i)
		_check(material != null, model + " lacks a material")
		if material is StandardMaterial3D:
			_check(material.albedo_color != Color(0.5, 0.5, 0.5), model + " has an unresolved material")
	_check(triangles > 0 and triangles <= limit, model + " misses its triangle budget")
	_check(absf(mesh.get_aabb().position.y) < 0.005, model + " has no ground contact")


func _market(street: Scenery) -> void:
	var yard := street.get_node("Transport")
	var stalls := 0
	var loads := 0
	for pallet: StaticBody3D in yard.find_children("cargo_trees_*", "StaticBody3D", false, false):
		if pallet.get_meta("site") == "market":
			stalls += 1
		else:
			for trailer: StaticBody3D in yard.find_children("trailer_flatbed_*", "StaticBody3D", false, false):
				if trailer.to_local(pallet.global_position).distance_to(Vector3.UP * 1.48) < 0.01:
					loads += 1
	_check(stalls == 4, "A town lacks its New Year tree market")
	_check(loads == 1, "The tree delivery lacks a single flatbed")


func _crowd(people: Node, street: Scenery, world: WorldBuilder, links: PackedVector2Array) -> void:
	var counts := {}
	var neighbours := {}
	var near := people.find_children("*_near_*", "MeshInstance3D", false, false)
	for person: MeshInstance3D in near:
		var role := person.name.get_slice("_near_", 0)
		var plot: Plot = neighbours.get_or_add(role, Plot.new())
		_check(plot.vacant(person.position.x, person.position.z, 0), str(person.name) + " stands next to a twin")
		plot.take(person.position.x, person.position.z, 10)
		counts[role] = counts.get(role, 0) + 1
		var far := people.get_node(person.name.replace("_near_", "_far_")) as MeshInstance3D
		_check(far.transform == person.transform and far.custom_aabb == person.custom_aabb, role + " moves at the range change")
		_check(person.visibility_range_end == 45 and far.visibility_range_begin == 45 and far.visibility_range_end == 220, role + " exceeds the draw range")
		_site(person, world, links)
		if role == "waiting_b":
			_seat(person, street)
		if role == "trucker_lean":
			_wall(person)
	print("People ", near.size(), " ", counts)
	_check(near.size() >= 120 and near.size() <= 160, "The crowd misses its population budget")
	_check(people.find_children("*", "CollisionObject3D", true, false).is_empty(), "A pedestrian blocks the truck")
	for role: String in ROLES:
		_check(counts.get(role, 0) >= ROLES[role], "Too few people for " + role)
	_check(counts.get("fisherman", 0) in range(5, 11), "The fishing party has the wrong size")


func _site(person: MeshInstance3D, world: WorldBuilder, links: PackedVector2Array) -> void:
	var at := person.global_position
	var point := Vector2(at.x, at.z)
	var label := str(person.name, " at ", at)
	_check(world.road_clearance_info(at.x, at.z).edge_dist > 1, label + " stands on a road")
	_check(world.banks.heap(at).y < 0.05 and world._drift_depth(at.x, at.z) < 0.05, label + " stands in a snowbank")
	if person.name.begins_with("fisherman"):
		_check(world.sample_surface(at.x, at.z) == "OPEN_ICE" and at.z > 3000, label + " leaves the ice south of the marked crossings")
	_check(at.distance_to(world.spawn_pos) > 5, label + " crowds the spawn")
	_check(at.distance_to(world.kronstadt_service_position()) > WorldBuilder.KRONSTADT_SERVICE_RADIUS, label + " blocks the service pad")
	for hub in world.find_children("Hub_*", "Node3D", false, false):
		_check(point.distance_to(Vector2(hub.position.x, hub.position.z)) > 25, label + " enters a loading ring")
	for i in range(0, links.size(), 2):
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, links[i], links[i + 1])) < 2:
			_check(false, label + " obstructs an autopilot approach")
			break
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at - Vector3.UP * 0.3, WorldBuilder.WORLD_LAYER)
	var floor := world.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not floor.is_empty() and absf(floor.position.y - at.y) < 0.05, label + " misses the floor " + str(floor.get("position")))
	if not person.name.begins_with("waiting_b"):
		var shape := CapsuleShape3D.new()
		shape.radius = 0.31
		shape.height = 1.53
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform.origin = at + Vector3.UP * 0.88
		query.collision_mask = WorldBuilder.WORLD_LAYER
		var hits := world.get_world_3d().direct_space_state.intersect_shape(query)
		_check(hits.is_empty(), label + " clips scenery " + str(hits))


func _wall(person: MeshInstance3D) -> void:
	var shoulder := person.to_global(Vector3(0, 1.35, 0))
	var ray := PhysicsRayQueryParameters3D.create(shoulder, shoulder + person.basis.x * 0.55, WorldBuilder.WORLD_LAYER)
	var wall := person.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not wall.is_empty() and absf(shoulder.distance_to(wall.position) - person.mesh.get_aabb().end.x) < 0.03, str(person.name) + " misses the wall")


func _seat(person: MeshInstance3D, street: Scenery) -> void:
	var seat := person.to_global(Vector3(0, 0.45, -0.25))
	var boards := PropBatch.shape("props", "bus_stop").get_faces()
	for stop in street._props.poses("bus_stop"):
		var point := stop.affine_inverse() * seat
		if point.length() < 2:
			for i in range(0, boards.size(), 3):
				var contact = Geometry3D.segment_intersects_triangle(point + Vector3.UP * 0.01, point - Vector3.UP * 0.01,
					boards[i], boards[i + 1], boards[i + 2])
				if contact != null:
					return
	_check(false, str(person.name) + " misses the bench")


func _check(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		push_error(message)
