extends SceneTree
## Verifies both mesh budgets and the truck clearance under the city arch and scanners.

const MODELS := {
	"arch": ["concrete", "furnace"],
	"stele": ["concrete", "warning"],
	"intellect": ["steel", "furnace"],
	"agitation": ["red", "furnace"],
	"scanner": ["steel", "furnace"],
	"barrier": ["red", "steel"],
	"pass_check": ["paint", "glass"],
	"watchtower": ["steel", "glass"],
	"data_centre": ["paint", "steel"],
	"cooling": ["steel", "rust"],
	"orbita": ["paint", "steel"],
	"repeater": ["steel", "warning"],
	"server": ["steel", "dark"],
	"crt": ["paint", "glass"],
	"tokens": ["paint", "furnace"],
	"waybill": ["paint", "steel"],
	"hologram": ["steel", "phosphor"],
	"ratings": ["steel", "glass"],
}
const SMALL := ["barrier", "pass_check", "server", "crt", "tokens", "waybill", "hologram", "ratings"]

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for model: String in MODELS:
		_mesh(model, 3000 if model in SMALL else 20000)
		_mesh(model + "_far", 300 if model in SMALL else 1000)
	if _failures:
		quit(1)
		return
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
	var neo := scenery.get_node("Neo")
	var count := 0
	for model: String in MODELS:
		var copies := neo.find_children(model + "_near_*", "MeshInstance3D", false, false)
		var counts := {"pass_check": 2, "barrier": 2, "crt": 3, "waybill": 3, "tokens": 3, "ratings": 3, "hologram": 2}
		_check(copies.size() == counts.get(model, 1), "Incorrect placement count for " + model)
		for copy: MeshInstance3D in copies:
			var far := neo.get_node(copy.name.replace("_near_", "_far_")) as MeshInstance3D
			_check(copy.transform == far.transform and copy.visibility_range_end == far.visibility_range_begin, "Discontinuous detail for " + model)
			print(model, " ", copy.position)
			count += 1
			if model in ["arch", "scanner"]:
				count += 2
				_check(world.road_clearance_info(copy.position.x, copy.position.z).edge_dist < -4, "Span misses road")
				for visual in [copy, far]:
					for vertex: Vector3 in visual.mesh.get_faces():
						if absf(vertex.x) < 6.5:
							_check(vertex.y > 4.5, "Low span on " + model)
	var solids := 0
	for body: StaticBody3D in neo.find_children("*", "StaticBody3D", false, false):
		for owner in body.get_shape_owners():
			solids += 1
			var pose := body.shape_owner_get_transform(owner)
			var at := pose.origin
			var size: Vector3 = body.shape_owner_get_shape(owner, 0).size
			var radius := Vector2(size.x, size.z).length() * 0.5
			if size.x > 16:
				for x in range(-6, 7):
					var p := pose * Vector3(x, -size.y / 2, 0)
					_check(p.y - world.sample_height(p.x, p.z) > 4.7, "Low overhead collision")
				continue
			var point := Vector2(at.x, at.z)
			_check(reserved.vacant(at.x, at.z, radius), "Occupied ground at %s" % at)
			_check(world.road_clearance_info(at.x, at.z).edge_dist > radius, "Road blocked by " + str(at))
			_check(not world._near_any_poi(at.x, at.z, radius + 25), "Mission blocked by " + str(at))
			for i in range(0, links.size(), 2):
				_check(point.distance_to(Geometry2D.get_closest_point_to_segment(point, links[i], links[i + 1])) > radius + 4, "Route blocked by " + str(at))
	_check(solids == count, "Incorrect collision count")
	print("Neo failures ", _failures)
	quit(1 if _failures else 0)


func _mesh(model: String, limit: int) -> void:
	var path := "res://assets/models/neo/%s.glb" % model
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
