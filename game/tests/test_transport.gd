extends SceneTree
## Checks the fleet against the geometry and material slots of the imported models.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var traffic := TrafficManager.new()
	traffic.world = world
	root.add_child(traffic)
	traffic.set_physics_process(false)
	var models := {}
	var cars := 0
	var haulers := 0
	for car in traffic.fleet():
		var path: String = TrafficManager.TRAFFIC_MODELS[car.model_index].path
		if preload("res://scripts/haulage.gd").eligible(path):
			haulers += 1
		_check(not path.contains("chevrolet"), "The unique Chevrolet drives in traffic")
		if not path.contains("/transport/"):
			continue
		var model := path.get_file().get_basename()
		models[model] = true
		if car.wheel_radius <= 0.4 and model != "gazelle":
			cars += 1
		_vehicle(car, model)
		traffic._place_vehicle(car, 0.1, traffic._leg_length(car.road))
		_check(not car.wheels[0].basis.is_equal_approx(Basis.IDENTITY), model + " wheels do not turn")
	_check(haulers == 12, "Traffic cannot staff the freight market")
	_check(cars >= 12 and cars <= 15, "The fleet lacks a balanced share of cars")
	_check(models.size() == 16, "The fleet omits new vehicles")
	traffic.free()
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	_yards(world, scenery)
	var landmarks := LandmarkBuilder.new()
	root.add_child(landmarks)
	landmarks.build_all(world)
	await physics_frame
	await physics_frame
	_passage(landmarks)
	landmarks.free()
	scenery.free()
	world.free()
	print("Transport failures %d" % failures)
	quit(1 if failures else 0)


func _vehicle(car: TrafficManager.Vehicle, model: String) -> void:
	var visual := car.body.get_node("Visual")
	_check(car.wheels.size() == (6 if model == "kamaz_plow" else 4), model + " lacks spinning wheels")
	_check(absf(car.wheel_radius - visual.get_node("Wheel_FL").position.y) < 0.01, model + " has the wrong wheel radius")
	var shape := car.hull.get_child(0) as CollisionShape3D
	_check(car.ar_label.position.y > shape.position.y + shape.shape.size.y / 2, model + " tag clips the roof")
	var body := visual.get_node("Body") as MeshInstance3D
	_check(absf(body.mesh.get_aabb().size.z - shape.shape.size.z) < 0.1, model + " hull misses the bumpers")
	car.lamps.set_state(true, true)
	_check(car.lamps._tail_glow.get_shader_parameter("energy") > 3, model + " brake lights stay dim")
	_check(body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, model + " lacks a shadow on the snow")
	_check(car.distant.size() == car.wheels.size(), model + " loses wheels at a distance")
	_check(body.visibility_range_end == car.body.get_node("Far/Body").visibility_range_begin, model + " disappears during the range change")
	_meshes(visual, 10000)
	_meshes(car.body.get_node("Far"), 2000)
	for i in body.mesh.get_surface_count():
		var title := body.mesh.surface_get_material(i).resource_name.get_slice(".", 0)
		if title == "glass":
			var glass := body.get_active_material(i) as StandardMaterial3D
			_check(glass != null and glass.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS and glass.clearcoat_enabled, model + " lost its tinted glazing")
		if title in ["headlight", "taillight"]:
			var spot := car.lamps.head if title == "headlight" else car.lamps.tail
			var bounds := AABB()
			for vertex: Vector3 in body.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if vertex.x > 0 and vertex.y > 0.47:
					bounds = bounds.expand(vertex) if bounds.size != Vector3.ZERO else AABB(vertex, Vector3.ONE * 0.001)
			_check(bounds.get_center().distance_to(spot) < 0.025, model + " lamp misses its lens")
			_check(body.get_active_material(i).next_pass != null, model + " lens stays dark")


func _meshes(visual: Node, budget: int) -> void:
	var count := 0
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			count += part.mesh.surface_get_array_index_len(i) / 3
			var material := part.get_surface_override_material(i)
			_check(material != null, str(part.name) + " has an unresolved surface")
			if material is StandardMaterial3D:
				_check(material.albedo_color != Color(0.5, 0.5, 0.5), str(part.name) + " uses the default grey")
	_check(count > 0 and count <= budget, "Mesh lies outside its triangle budget")


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)


func _yards(world: WorldBuilder, scenery: Scenery) -> void:
	var yard := scenery.get_node_or_null("Transport")
	_check(yard != null, "The yards lack transport")
	if not yard:
		return
	var sites := {}
	var occupied := Plot.new()
	var models := {}
	var gates := Plot.new()
	for house in world._houses:
		if house.archetype == "dacha_winter":
			var gate: Vector3 = Vector3(house.x, 0, house.z) + Basis(Vector3.UP, house.yaw).z * (house.d * 0.5 + 2.6)
			gates.take(gate.x, gate.z, 1.6)
	for gate: MeshInstance3D in scenery.get_node("Works").find_children("gatehouse_near_*", "MeshInstance3D", false, false):
		gates.take(gate.position.x, gate.position.z, 8.8)
	for body: StaticBody3D in yard.find_children("*", "StaticBody3D", false, false):
		var site: String = body.get_meta("site")
		var model: String = body.get_meta("model")
		sites[site] = sites.get(site, 0) + 1
		if not models.has(model):
			_meshes(body.get_node("Near"), 10000)
			_meshes(body.get_node("Far"), 2000)
		models[model] = true
		var shape := body.get_node("Box") as CollisionShape3D
		_check(shape.shape is BoxShape3D and not shape.disabled, model + " lacks a collider")
		var radius: float = body.get_meta("radius")
		_check(world.road_clearance_info(body.position.x, body.position.z).edge_dist > radius, model + " obstructs a road")
		if not model.begins_with("cargo_"):
			_check(occupied.vacant(body.position.x, body.position.z, radius), model + " overlaps another parked vehicle")
			occupied.take(body.position.x, body.position.z, radius)
		_check(gates.vacant(body.position.x, body.position.z, radius), model + " obstructs a gate")
		for part: MeshInstance3D in body.get_node("Near").find_children("*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count():
				if part.mesh.surface_get_material(i).resource_name in ["headlight", "taillight"]:
					_check(not part.get_active_material(i).emission_enabled and not part.get_active_material(i).next_pass, model + " is parked with lights on")
	print("Standing transport ", sites)
	_check(sites.get("dacha", 0) >= 12, "Dachas lack parking")
	_check(yard.get_child_count() < 300, "The parking budget is exceeded")
	for site in ["block", "dacha", "station", "motel", "scrap", "forest", "abandoned", "depot", "factory", "quay", "farm", "works", "island"]:
		_check(sites.has(site), "No vehicles at " + site)
	for model in ["vent_shaft", "tug", "locomotive", "mtz_82", "excavator", "forklift", "wreck_van", "wreck_hatch", "wreck_sedan",
			"trailer_reefer", "trailer_container", "trailer_logs", "trailer_flatbed", "trailer_tanker", "trailer_lowboy",
			"cargo_transformer", "cargo_servers", "cargo_datacentre", "cargo_generator", "cargo_candy_arches"]:
		_check(models.has(model), model + " is missing")


func _passage(landmarks: LandmarkBuilder) -> void:
	var tunnel := landmarks.get_node("TunnelS1") as Node3D
	_check(tunnel.has_node("Entrance/tunnel_portal/Near") and tunnel.has_node("Exit/tunnel_portal/Near"), "S-1 lacks a portal")
	for end in ["Entrance", "Exit"]:
		var gate := tunnel.get_node(end + "/tunnel_portal")
		_meshes(gate.get_node("Near"), 10000)
		_meshes(gate.get_node("Far"), 2000)
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 4.1, 14)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = WorldBuilder.WORLD_LAYER
	for side in [-1, 1]:
		for z in range(-65, 66, 5):
			query.transform = tunnel.global_transform * Transform3D(Basis(Vector3.UP, PI if side > 0 else 0), Vector3(2.4 * side, 2.3, z))
			_check(tunnel.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(), "A trailer cannot pass S-1 at " + str(z))
