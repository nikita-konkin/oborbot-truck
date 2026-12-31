extends SceneTree
## Checks industrial silhouettes, reserved ground and driving clearance.

const MODELS := {
	"pipeline": ["rust", "steel", "warning"],
	"barbs": ["steel"],
	"lattice": ["steel", "warning"],
	"relay": ["steel", "warning"],
	"pylon": ["steel", "concrete"],
	"anchor": ["steel", "concrete"],
	"kiosk": ["paint", "lamp"],
	"kiosk_pair": ["paint", "lamp"],
	"workshop": ["brick", "lamp", "furnace"],
	"dispatch": ["brick", "furnace"],
	"gatehouse": ["steel", "furnace"],
	"weighbridge": ["steel", "furnace"],
	"sheet_warehouse": ["steel", "furnace"],
	"brick_warehouse": ["brick", "furnace"],
	"round_hangar": ["steel", "furnace"],
	"box_hangar": ["paint", "furnace"],
	"substation": ["steel", "concrete", "furnace"],
	"pump_station": ["brick", "steel", "furnace"],
}
const SMALL := ["kiosk", "kiosk_pair", "gatehouse", "weighbridge", "barbs"]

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
	_wires(scenery, world)
	var reserved := Plot.new()
	for house: Dictionary in world._houses:
		reserved.take(house.x, house.z, Vector2(house.w, house.d).length() * 0.5)
	for spot in world.tree_spots:
		reserved.take(spot.x, spot.z, 1)
	for i in world.snowdrift_centers.size():
		var drift := world.snowdrift_centers[i]
		reserved.take(drift.x, drift.z, world.snowdrift_radii[i])
	for model: String in MODELS:
		if model == "barbs":
			var panels := scenery.spots().filter(func(spot: Dictionary) -> bool: return spot.model == "fence_concrete")
			for level in ["near", "far"]:
				var total := 0
				for batch: MultiMeshInstance3D in scenery.find_children("barbs_" + level + "_*", "MultiMeshInstance3D", true, false):
					total += batch.multimesh.instance_count
				print("Fence panels ", total)
				_check(total > 0 and total == panels.size(), "Missing barbed wire")
			continue
		if model in Works.SHEDS:
			var count := 0
			for house in world._houses:
				if house.model != model:
					continue
				count += 1
				print(model, " ", Vector3(house.x, house.y, house.z))
				var radius := Vector2(house.w, house.d).length() / 2
				reserved.release(house.x, house.z, radius)
				_check(reserved.vacant(house.x, house.z, radius), "Occupied ground at %s" % Vector2(house.x, house.z))
				reserved.take(house.x, house.z, radius)
				_check(world.road_clearance_info(house.x, house.z).edge_dist > radius, "Road blocked by " + model)
				_check(not world._near_any_poi(house.x, house.z, radius + 25), "Mission blocked by " + model)
			var rendered := 0
			for batch: MultiMeshInstance3D in world.find_children(model + "_near_*", "MultiMeshInstance3D", true, false):
				var distant := batch.get_parent().get_node(batch.name.replace("_near_", "_far_")) as MultiMeshInstance3D
				_check(batch.visibility_range_end == distant.visibility_range_begin, "Discontinuous detail for " + model)
				_check(batch.multimesh.buffer == distant.multimesh.buffer, "Mismatched placement for " + model)
				rendered += batch.multimesh.instance_count
			_check(count > 0 and count == rendered, "Missing warehouse " + model)
			continue
		var copies := scenery.find_children(model + "_near_*", "MeshInstance3D", true, false)
		_check(not copies.is_empty(), "Incorrect placement for " + model)
		for copy: MeshInstance3D in copies:
			var far := copy.get_parent().get_node(copy.name.replace("_near_", "_far_")) as MeshInstance3D
			_check(copy.transform == far.transform and copy.visibility_range_end == far.visibility_range_begin, "Discontinuous detail for " + model)
			var at := copy.global_position
			print(model, " ", at)
			if model == "pipeline":
				_arch(copy, world, reserved)
				continue
			var radius := float(copy.get_meta("radius"))
			var point := Vector2(at.x, at.z)
			_check(reserved.vacant(at.x, at.z, radius), "Occupied ground at %s" % at)
			_check(world.road_clearance_info(at.x, at.z).edge_dist > radius, "Road blocked by " + model)
			_check(not world._near_any_poi(at.x, at.z, radius + 25), "Mission blocked by " + model)
			for i in range(0, links.size(), 2):
				_check(point.distance_to(Geometry2D.get_closest_point_to_segment(point, links[i], links[i + 1])) > radius + 4, "Route blocked by " + model)
	print("Works failures ", _failures)
	quit(1 if _failures else 0)


func _wires(scenery: Scenery, world: WorldBuilder) -> void:
	var span := scenery.get_node("Works/Conductors") as MeshInstance3D
	var wires: PackedVector3Array = span.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(wires.size() == 960, "Missing conductor segments")
	var clearance := INF
	var crossings := 0
	for point in wires:
		clearance = minf(clearance, point.y - world.sample_height(point.x, point.z))
		if world.road_clearance_info(point.x, point.z).edge_dist < 0:
			crossings += 1
	print("Wire clearance ", clearance, " over ", crossings, " road samples")
	_check(clearance > 6 and crossings > 0, "Power line misses or obstructs the road")


func _arch(copy: MeshInstance3D, world: WorldBuilder, reserved: Plot) -> void:
	var vertices := copy.mesh.get_faces()
	var gap := INF
	for i in range(0, vertices.size(), 3):
		var a := vertices[i]
		var b := vertices[i + 1]
		var c := vertices[i + 2]
		if minf(a.x, minf(b.x, c.x)) < 9 and maxf(a.x, maxf(b.x, c.x)) > -9:
			gap = minf(gap, minf(a.y, minf(b.y, c.y)))
	var lowest := INF
	for x in range(-30, 31):
		var sample := copy.transform * Vector3(x, 0, 0)
		_check(not world._near_any_poi(sample.x, sample.z, 26.5), "Pipeline crowds mission")
		if abs(x) > 9:
			_check(reserved.vacant(sample.x, sample.z, 1.5), "Occupied pipeline at %s" % sample)
			_check(world.road_clearance_info(sample.x, sample.z).edge_dist > 1.5, "Pipe support blocks road")
		else:
			lowest = minf(lowest, sample.y + gap - world.sample_height(sample.x, sample.z))
	_check(world.road_clearance_info(copy.position.x, copy.position.z).edge_dist < 0 and is_finite(gap), "Pipe arch misses road")
	_check(lowest >= 6, "Pipe arch lacks headroom")
	print("Pipe clearance ", lowest)


func _mesh(model: String, limit: int) -> void:
	var path := "res://assets/models/works/%s.glb" % model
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
