extends SceneTree
## Checks the occupied land and both visible copies of each village house.

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var plot := Plot.new()
	var counts := {}
	var sizes := {}
	var corner := {}
	for house: Dictionary in world._houses:
		var radius := Vector2(house.w, house.d).length() * 0.5
		_check(plot.vacant(house.x, house.z, radius), "Buildings overlap at %s" % house)
		if house.model == "stalinka_corner":
			corner = house
			continue
		if not corner.is_empty():
			var gap := Basis(Vector3.UP, -corner.yaw) * Vector3(house.x - corner.x, 0, house.z - corner.z)
			_check(house.model == "stalinka_row" and house.yaw == corner.yaw and absf(gap.x - (house.w + corner.w) / 2) < 0.001, "Party walls do not meet")
			plot.take(corner.x, corner.z, Vector2(corner.w, corner.d).length() * 0.5)
			corner = {}
		plot.take(house.x, house.z, radius)
		if house.archetype != "dacha_winter":
			continue
		var road := world.road_clearance_info(house.x, house.z)
		var front := Basis(Vector3.UP, house.yaw).z
		var way: Vector2 = road.nearest - Vector2(house.x, house.z)
		if is_inf(road.edge_dist):
			var nearest := world.nearest_road_point(Vector3(house.x, 0, house.z))
			way = Vector2(nearest.x - house.x, nearest.z - house.z)
		_check(way.normalized().dot(Vector2(front.x, front.z)) > 0.999, "A gable does not face its road")
		_check(road.edge_dist > radius, "A house stands on a road")
		var model: String = house.get("model", "")
		counts[model] = counts.get(model, 0) + 1
		sizes[model] = Vector3(house.w, house.h, house.d)
	_check(corner.is_empty(), "A corner lacks a row house")
	print("Houses ", counts)
	var low := world.get_node("Buildings/BuildingsLow")
	for model in ["dream_brick", "dream_plank", "izba"]:
		var total := 0
		for near: MultiMeshInstance3D in low.find_children(model + "_near_*", "MultiMeshInstance3D", false, false):
			var far := low.get_node(near.name.replace("_near_", "_far_")) as MultiMeshInstance3D
			_check(near.visibility_range_end == 130.0 and far.visibility_range_begin == near.visibility_range_end, "House ranges dont meet")
			_check(near.custom_aabb == far.custom_aabb and near.multimesh.buffer == far.multimesh.buffer, "House copies dont coincide")
			var gap: Vector3 = sizes[model] - near.multimesh.mesh.get_aabb().size
			_check(gap.length() < 0.03, "House bounds dont match the model")
			total += near.multimesh.instance_count
			for i in near.multimesh.instance_count:
				_check(near.multimesh.get_instance_transform(i).basis.get_scale().is_equal_approx(Vector3.ONE), "A house is stretched")
		_check(total > 0 and total == counts.get(model, 0), "%s is missing from the world" % model)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	for spot: Dictionary in scenery.spots():
		_check(plot.vacant(spot.at.x, spot.at.z, 0.0), "A prop crowds a building at %s" % spot)
	print("House failures ", _failures)
	quit(1 if _failures else 0)


func _check(good: bool, complaint: String) -> void:
	if not good:
		printerr(complaint)
		_failures += 1
