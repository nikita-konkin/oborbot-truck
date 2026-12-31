extends SceneTree
## Verifies the budgets and actual placement of street and yard details.

const MODELS := [
	"festive_tree", "garland", "icicles", "hydrant", "manhole", "grille", "gas_pipe", "flagpole",
	"cartons", "jerrycan", "battery", "lumber", "ladder", "shovel", "billboard", "freight_banner",
	"cone", "water_barrier", "delineator", "bent_rail", "park_lamp", "twin_lamp",
]
var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	var solids := 0
	var expected := 0
	for body: StaticBody3D in scenery.get_node("StreetDetails").find_children("Solids_*", "StaticBody3D", false, false):
		solids += body.get_shape_owners().size()
	for model: String in MODELS + ["linden", "rowan", "oak", "birch_a"]:
		var tree := model in ["linden", "rowan", "oak", "birch_a"]
		var heights := {}
		var folder := "nature" if tree else "small"
		var count := 0
		for batch: MultiMeshInstance3D in scenery.find_children(model + "_near_*", "MultiMeshInstance3D", true, false):
			count += batch.multimesh.instance_count
			_check(batch.visibility_range_end == 80, "Details remain beyond 80 m for " + model)
			if tree or model in StreetDetails.DISTANT:
				var far := batch.get_node_or_null("../" + batch.name.replace("_near_", "_far_")) as MultiMeshInstance3D
				_check(far != null and far.visibility_range_begin == batch.visibility_range_end and far.multimesh.buffer == batch.multimesh.buffer, "Broken distance transition for " + model)
				if tree:
					_check(far != null and far.multimesh.mesh is QuadMesh, "A distant crown lacks a billboard")
			for i in batch.multimesh.instance_count:
				var at := batch.global_transform * batch.multimesh.get_instance_transform(i).origin
				if model in ["water_barrier", "delineator", "cone", "manhole"]:
					_check(world.banks.heap(at).y < 0.05, "Snow buries %s at %s" % [model, at])
				_check(world._road_kind_at(at.x, at.z, 0.3).is_empty() and not world._near_any_poi(at.x, at.z, 16), "Unsafe placement of %s at %s" % [model, at])
		if model in ["freight_banner", "billboard"]:
			expected += count * 2
		elif tree or model in ["festive_tree", "flagpole", "hydrant", "park_lamp", "twin_lamp", "lumber", "bent_rail"]:
			expected += count
		_check(count > 0, "Missing placements for " + model)
		if tree:
			for cell: Array in scenery.get_node("StreetDetails")._groups.get(model, {}).values():
				for pose: Transform3D in cell:
					heights[roundi(pose.basis.y.length() * 100)] = true
			_check(heights.size() > 5, "Cloned tree heights for " + model)
		for suffix in ["", "_far"]:
			if not ResourceLoader.exists("res://assets/models/%s/%s%s.glb" % [folder, model, suffix]):
				_check(suffix != "" and model not in StreetDetails.DISTANT, "Missing mesh for " + model)
				continue
			var mesh := PropBatch.shape(folder, model + suffix)
			var triangles := mesh.get_faces().size() / 3
			print(model, suffix, " triangles ", triangles, " copies ", count)
			_check(triangles > 0 and triangles <= ((300 if tree or model == "festive_tree" else 200) if suffix else (9000 if tree or model == "festive_tree" else 1500)), "Wrong triangle budget for " + model)
	_check(solids == expected, "Solid and passable props have the wrong number of colliders")
	print("Small failures ", failures)
	quit(1 if failures else 0)


func _check(good: bool, message: String) -> void:
	if not good:
		printerr(message)
		failures += 1
