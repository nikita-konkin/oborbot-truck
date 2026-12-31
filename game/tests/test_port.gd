extends SceneTree
## Verifies both mesh budgets and the truck clearance around the harbour.

const MODELS := {
	"pier": ["concrete", "rubber", "ice"],
	"portal_crane": ["rust", "warning", "steel"],
	"container_crane": ["rust", "warning", "steel"],
	"container_40": ["paint", "steel"],
	"loading_ramp": ["concrete", "steel"],
	"lighthouse": ["furnace", "red"],
	"sea_fort": ["brick", "dark"],
	"naval_cathedral": ["lime", "steel"],
	"crossing": ["red", "glass", "warning"],
}

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for model: String in MODELS:
		_mesh(model, 3000 if model in ["pier", "container_40", "loading_ramp", "crossing"] else 25000)
		_mesh(model + "_far", 1000)
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	var links := planner.links()
	world.raise_banks(links)
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	var reserved := Plot.new()
	for house: Dictionary in world._houses:
		reserved.take(house.x, house.z, Vector2(house.w, house.d).length() * 0.5)
	for spot in world.tree_spots:
		reserved.take(spot.x, spot.z, 1)
	for i in world.snowdrift_centers.size():
		var drift := world.snowdrift_centers[i]
		reserved.take(drift.x, drift.z, world.snowdrift_radii[i])
	var solids := 0
	for body: StaticBody3D in scenery.get_node("Port").find_children("Solids_*", "StaticBody3D", false, false):
		solids += body.get_shape_owners().size()
	_check(solids == 87, "Unexpected number of port colliders %d" % solids)
	var banks := scenery.get_node("Port").find_children("Bank_*", "MeshInstance3D", false, false)
	_check(banks.size() == 2, "A quay lacks its snow bank")
	for bank: MeshInstance3D in banks:
		for vertex: Vector3 in bank.mesh.get_faces():
			if absf(vertex.x) < 4.0:
				_check(false, "Snow covers the loading ramp at %s" % bank.position)
				break
	for model: String in MODELS:
		var copies := scenery.find_children(model + "_near_*", "MeshInstance3D", true, false)
		_check(copies.is_empty() == (model == "crossing"), "Incorrect placement for " + model)
		for copy: MeshInstance3D in copies:
			var far := copy.get_parent().get_node(copy.name.replace("_near_", "_far_")) as MeshInstance3D
			_check(copy.transform == far.transform and copy.visibility_range_end == far.visibility_range_begin, "Discontinuous detail for " + model)
			var at := copy.global_position
			print(model, " ", at)
			var radius := float(copy.get_meta("radius"))
			var point := Vector2(at.x, at.z)
			_check(reserved.vacant(at.x, at.z, radius), "Occupied ground at %s" % at)
			_check(world.road_clearance_info(at.x, at.z).edge_dist > radius, "Road blocked by " + model)
			_check(not world._near_any_poi(at.x, at.z, radius + 25), "Mission blocked by " + model)
			for i in range(0, links.size(), 2):
				_check(point.distance_to(Geometry2D.get_closest_point_to_segment(point, links[i], links[i + 1])) > radius + 4, "Route blocked by " + model)
	print("Port failures ", _failures)
	quit(1 if _failures else 0)


func _mesh(model: String, limit: int) -> void:
	var path := "res://assets/models/port/%s.glb" % model
	if not ResourceLoader.exists(path):
		_check(false, "Missing " + path)
		return
	var scene: Node = load(path).instantiate()
	var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	var names := []
	for i in mesh.get_surface_count():
		names.append(mesh.surface_get_material(i).resource_name.get_slice(".", 0))
	for title in MODELS[model.trim_suffix("_far")] + ["snow"]:
		_check(title in names, "%s lacks %s" % [model, title])
	var triangles := mesh.get_faces().size() / 3
	print(model, " triangles ", triangles)
	_check(triangles > 0 and triangles <= limit, "%s exceeds budget or is empty" % model)
	scene.free()


func _check(good: bool, complaint: String) -> void:
	if not good:
		printerr(complaint)
		_failures += 1
