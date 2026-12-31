extends SceneTree
## Verifies service models, lots and clearance from the driving surface.

const EXTERIOR := ["motel", "parts_shop", "kiosk", "price_stele", "fuel_tank", "pump_soviet", "pump_modern",
	"charger_truck", "air_post", "payment_terminal", "vending", "toilet", "canopy"]
const INTERIOR := ["beam_crane", "workbench_a", "workbench_b", "tool_cabinet_a", "tool_cabinet_b",
	"shelving_a", "shelving_b", "welder", "jack", "tyre_machine"]

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for model: String in EXTERIOR + INTERIOR:
		_materials(model, "station" if model in EXTERIOR else "workshop")
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	var posts := world.pois.values().filter(func(poi: Dictionary): return poi.has("fuel") and poi.id != "sestroretsk_azs").size()
	var counts := {"motel": 3, "parts_shop": 4, "beam_crane": 2, "canopy": posts, "toilet": posts + 4, "kiosk": posts, "price_stele": posts + 1}
	for model: String in EXTERIOR + INTERIOR:
		var copies := root.find_children(model + "_detail", "MeshInstance3D", true, false)
		_check(not copies.is_empty() and copies.size() == counts.get(model, copies.size()), "Wrong count of " + model)
		for copy: MeshInstance3D in copies:
			if "--positions" in OS.get_cmdline_user_args():
				print("Fixture ", model, " ", copy.global_position)
			var far := copy.get_parent().get_node(model + "_distant") as MeshInstance3D
			_check(copy.global_transform == far.global_transform and copy.visibility_range_end == far.visibility_range_begin, "Discontinuous detail for " + model)
			if model in EXTERIOR:
				_outside(world, copy, model)
			if model == "canopy":
				_lane(world, copy)
	for shop: MeshInstance3D in scenery.find_children("workshop_near_*", "MeshInstance3D", true, false):
		_bay(shop.mesh)
	var garage := world.get_node("SestroretskGarage") as Node3D
	_clear(garage, AABB(Vector3(-3.3, 0.39, -1.5), Vector3(4.4, 4, 20)))
	var azs := world.get_node("AZS14") as Node3D
	_clear(azs, AABB(Vector3(-0.75, 0.28, -4.5), Vector3(3.4, 4.5, 15)))
	var gap := INF
	for part: MeshInstance3D in azs.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		var bounds := part.transform * part.get_aabb()
		if bounds.position.y > 4 and absf(bounds.get_center().z) < 5 and absf(bounds.get_center().x) < 8:
			gap = minf(gap, bounds.position.y - 0.2)
	print("No. 14 clearance ", gap)
	_check(is_finite(gap) and gap > 4.5, "Low or missing roof at No. 14")
	print("Station failures ", failures)
	quit(1 if failures else 0)


func _materials(model: String, folder: String) -> void:
	var path := "res://assets/models/%s/%s.glb" % [folder, model]
	var scene: Node = load(path).instantiate()
	var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	var names := []
	for i in mesh.get_surface_count():
		names.append(mesh.surface_get_material(i).resource_name.get_slice(".", 0))
	var swapped := PropBatch.shape(folder, model)
	for i in names.size():
		_check(swapped.surface_get_material(i) == Surfaces.named(names[i]), "Unmapped finish on " + model)
	_check(("snow" in names) == (folder == "station"), "Wrong snow cover on " + model)
	if model in ["motel", "parts_shop", "price_stele"]:
		_check("neon" in names and "banner" in names, "Missing lettering on " + model)
	scene.free()


func _outside(world: WorldBuilder, copy: MeshInstance3D, model: String) -> void:
	var at := copy.global_position
	var road := world.road_clearance_info(at.x, at.z)
	var bounds := copy.get_aabb()
	var across := copy.global_basis.x
	var front := copy.global_basis.z
	var normal := Vector2(at.x, at.z).direction_to(road.nearest)
	var extent := absf(normal.dot(Vector2(across.x, across.z))) * bounds.size.x / 2 + absf(normal.dot(Vector2(front.x, front.z))) * bounds.size.z / 2
	_check(road.edge_dist > extent, "Road blocked by %s at %s" % [model, at])
	_check(absf(at.y - world.sample_height(at.x, at.z)) < 0.25, "Ungrounded %s at %s" % [model, at])
	if model in ["motel", "parts_shop"]:
		print(model, " ", at)
		_check(not world._near_any_poi(at.x, at.z, 36), "Mission blocked by " + model)
		_check(world.banks.trodden(road.nearest.x, road.nearest.y), "Missing entrance for " + model)


func _bay(mesh: Mesh) -> void:
	var vertices := mesh.get_faces()
	for i in range(0, vertices.size(), 3):
		var face := AABB(vertices[i], Vector3.ZERO).expand(vertices[i + 1]).expand(vertices[i + 2])
		if face.position.z > 5.5 and face.end.z < 6.5 and face.position.x < 2 and face.end.x > -2:
			_check(face.position.y > 5 or face.end.y < 0.4, "Closed depot shutter")


func _lane(world: WorldBuilder, canopy: MeshInstance3D) -> void:
	var post := canopy.get_parent_node_3d().get_parent_node_3d()
	var id := world.fuel_station_near(post.position)
	_check(not id.is_empty() and world.above_ground(world.poi_position(id), 0).is_equal_approx(post.position), "Refuelling point moved")
	_clear(post, AABB(Vector3(-12, 0.1, 3.2), Vector3(24, 4.5, 6)))
	_clear(post, AABB(Vector3(-2, 0, -5), Vector3(4, 4.5, 18)))
	var lowest := INF
	var vertices := canopy.mesh.get_faces()
	for i in range(0, vertices.size(), 3):
		var face := AABB(vertices[i], Vector3.ZERO).expand(vertices[i + 1]).expand(vertices[i + 2])
		if face.position.x < 2 and face.end.x > -2:
			lowest = minf(lowest, face.position.y)
	print(id, " clearance ", lowest)
	_check(is_finite(lowest) and lowest > 4.5, "Truck clips canopy at " + id)


func _clear(site: Node3D, lane: AABB) -> void:
	for shape: CollisionShape3D in site.find_children("*", "CollisionShape3D", true, false):
		var box := shape.shape as BoxShape3D
		var pose := site.global_transform.affine_inverse() * shape.global_transform
		_check(not lane.intersects(pose * AABB(-box.size / 2, box.size)), "Blocked approach at %s by %s" % [site.name, shape.get_path()])


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1
