extends SceneTree
## Checks roadside mesh contracts and the space occupied by their supports.

const MODELS := {
	"cafe": ["brick", "snow", "amber", "neon"],
	"tyres": ["brick", "snow", "lamp", "rubber", "neon"],
	"signal": ["steel", "snow", "stop", "wait", "go"],
	"mast": ["steel", "snow", "stop", "wait", "go"],
	"camera": ["steel", "snow", "glass"],
}

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for model: String in MODELS:
		_mesh(model, 15000 if model in ["cafe", "tyres"] else 2000)
		_mesh(model + "_far", 800)
	if _failures:
		quit(1)
		return
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	var reserved := Plot.new()
	for house: Dictionary in world._houses:
		reserved.take(house.x, house.z, Vector2(house.w, house.d).length() * 0.5)
	for spot in world.tree_spots:
		reserved.take(spot.x, spot.z, 1.0)
	for place: Dictionary in world.pois.values():
		reserved.take(place.x, place.z, Scenery.POI_CLEAR_M)
	for i in world.snowdrift_centers.size():
		var drift := world.snowdrift_centers[i]
		reserved.take(drift.x, drift.z, world.snowdrift_radii[i])
	var counts := {}
	var cycles := {}
	for model: String in MODELS:
		var copies := scenery.find_children(model + "_near_*", "MeshInstance3D", true, false)
		counts[model] = copies.size()
		_check(not copies.is_empty(), "%s was not placed" % model)
		for copy: MeshInstance3D in copies:
			var at := copy.global_position
			if "--positions" in OS.get_cmdline_user_args():
				print(model, " ", at)
			var far := copy.get_parent().get_node(copy.name.replace("_near_", "_far_")) as MeshInstance3D
			_check(copy.transform == far.transform and copy.visibility_range_end == far.visibility_range_begin, "Copies dont meet at %s" % at)
			var building := model in ["cafe", "tyres"]
			var radius := 8.0 if building else 0.6
			_check(reserved.vacant(at.x, at.z, radius), "Occupied ground at %s" % at)
			_check(world.road_clearance_info(at.x, at.z).edge_dist > radius, "Road occupied at %s" % at)
			if building:
				var yard := at + copy.basis.z * 9.0
				_check(world.banks.trodden(yard.x, yard.z), "Yard was not ploughed at %s" % at)
				_check(reserved.vacant(yard.x, yard.z, 7.0), "Pull-in blocked at %s" % at)
			elif model != "camera":
				var phase = copy.get_instance_shader_parameter("offset")
				_check(phase != null and phase == far.get_instance_shader_parameter("offset"), "Missing or inconsistent phase at %s" % at)
				if phase != null:
					var junction := copy.transform * Vector3(-8.6 if model == "mast" else -7.6, 0, -15.0)
					var group: Array = cycles.get_or_add(Vector2i(roundi(junction.x), roundi(junction.z)), [])
					for other: Array in group:
						var gap := absf(wrapf(phase - other[1], -9.0, 9.0))
						var angle := absf(copy.basis.z.dot(other[0]))
						if angle < 0.5 or angle > 0.87:
							_check(is_equal_approx(gap, 9.0 if angle < 0.5 else 0.0), "Wrong crossing phase at %s" % at)
					group.append([copy.basis.z, phase])
				_check(world._junctions.any(func(joint: Dictionary) -> bool:
					return Vector2(joint.x - at.x, joint.z - at.z).length() < 19.0), "Signal lacks a junction at %s" % at)
	var offsets := {}
	for group: Array in cycles.values():
		offsets[fposmod(group[0][1], 9.0)] = true
	_check(offsets.size() > 1, "Junctions lack independent offsets")
	_check(counts.cafe == Roadside.LOTS.size(), "Some planned pull-ins are missing")
	_check(counts.cafe == counts.tyres, "Service pairs dont match")
	print("Roadside ", counts, " failures ", _failures)
	quit(1 if _failures else 0)


func _mesh(model: String, limit: int) -> void:
	var path := "res://assets/models/roadside/%s.glb" % model
	if not ResourceLoader.exists(path):
		_check(false, "%s cannot load" % path)
		return
	var scene := (load(path) as PackedScene).instantiate()
	var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	var names := []
	for index in mesh.get_surface_count():
		names.append(mesh.surface_get_material(index).resource_name.get_slice(".", 0))
	for title: String in MODELS[model.trim_suffix("_far")]:
		_check(title in names, "%s lacks %s" % [model, title])
	var triangles := mesh.get_faces().size() / 3
	print(model, " triangles ", triangles)
	_check(triangles > 0 and triangles <= limit, "%s exceeds the mesh budget" % model)
	scene.free()


func _check(good: bool, complaint: String) -> void:
	if not good:
		printerr(complaint)
		_failures += 1
