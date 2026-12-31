extends SceneTree
## Checks that the scenery fills the map without standing on roads, in yards'
## entrances or inside houses.

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(PropBatch.shape("nature", "pine_a").surface_get_material(1) == PropBatch.shape("nature", "pine_a").surface_get_material(1), "A model lost its needles when it was asked for twice")
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var before := world.tree_spots.size()
	var scenery := Scenery.new()
	root.add_child(scenery)
	var started := Time.get_ticks_msec()
	scenery.build(world)
	print("Scenery took %d ms, placed %d" % [Time.get_ticks_msec() - started, scenery.spots().size()])
	var found := {}
	for spot: Dictionary in scenery.spots():
		found[spot.model] = int(found.get(spot.model, 0)) + 1
	print(found)
	var counters := int(found.get("bread_kiosk", 0)) + int(found.get("post_kiosk", 0)) + int(found.get("rover_dock", 0))
	_check(counters == world.couriers.size(), "A courier has no pickup counter")
	for model: String in PropBatch.MODELS:
		_check(found.has(model), "Model %s never appears in the world" % model)
	_check(world.tree_spots.size() > before * 3, "Forest did not get denser, %d trees" % world.tree_spots.size())
	_check(_none(scenery, func(spot: Dictionary) -> bool: return not world._road_kind_at(spot.at.x, spot.at.z, 0.3).is_empty()), "Something stands on a road")
	_check(_none(scenery, func(spot: Dictionary) -> bool: return spot.model != "heat_pipe" and world.banks.trodden(spot.at.x, spot.at.z)), "Something blocks the way to a yard")
	_check(_none(scenery, func(spot: Dictionary) -> bool: return world._near_any_poi(spot.at.x, spot.at.z, 16.0)), "Something crowds a point of interest")
	_check(_none(scenery, func(spot: Dictionary) -> bool: return absf(world.sample_height(spot.at.x, spot.at.z) - spot.at.y) > 0.6), "Something floats or is buried")
	_check(scenery.find_children("*", "MultiMeshInstance3D", true, false).all(func(node: MultiMeshInstance3D) -> bool: return node.visibility_range_end > 0.0), "A batch is drawn at any distance")
	_check(scenery.find_children("Solids_*", "StaticBody3D", true, false).size() > 20, "Scenery is not solid")
	var drifts := world.snowdrift_centers.size()
	_check(_none(scenery, func(spot: Dictionary) -> bool: return PropBatch.MODELS[spot.model][2] and range(drifts).any(func(i: int) -> bool: return Vector2(spot.at.x, spot.at.z).distance_to(Vector2(world.snowdrift_centers[i].x, world.snowdrift_centers[i].z)) < world.snowdrift_radii[i])), "A deep drift hides something solid")
	var cones := scenery.find_children("*", "SpotLight3D", true, false)
	var heads: Array[Vector3] = scenery.get_node("Lanterns").heads
	_check(heads.size() > 60, "Forest roads have only %d lamps" % heads.size())
	_check(cones.size() < 40, "The renderer has to sort %d lamps" % cones.size())
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var monument := scenery.find_child("intellect_near_*", true, false) as MeshInstance3D
	camera.position = monument.transform * Vector3(0, 3, 10)
	await create_timer(0.5).timeout
	_check(cones.any(func(cone: SpotLight3D) -> bool:
		return cone.visible and cone.global_position.distance_to(monument.position) < 8 and -cone.basis.z.y > 0.4), "The monument lacks a pooled uplight")
	for head: Vector3 in [heads[7], heads[-3]]:
		camera.position = head + Vector3(9.0, -5.0, 4.0)
		await create_timer(0.5).timeout
		_check(cones.any(func(cone: SpotLight3D) -> bool: return cone.visible and cone.global_position.distance_to(head) < 0.1), "The nearest lamp is dark")
	var cottage: Dictionary = world._houses.filter(func(house: Dictionary) -> bool: return house.model == "izba")[0]
	var sill := Vector3(cottage.x, cottage.y, cottage.z) + Basis(Vector3.UP, cottage.yaw) * Vector3(-0.8, 2.19, 7.1)
	camera.position = sill + Vector3.UP
	await create_timer(0.5).timeout
	_check(cones.any(func(cone: SpotLight3D) -> bool:
		return cone.visible and cone.global_position.distance_to(sill) < 0.3 and not cone.shadow_enabled), "У окна избы нет света на снегу")
	camera.queue_free()
	_check(cones.all(func(cone: SpotLight3D) -> bool: return cone.distance_fade_enabled), "A lamp is lit at any distance")
	world.queue_free()
	scenery.queue_free()
	await process_frame
	print("Scenery failures ", _failures)
	quit(1 if _failures else 0)


func _none(scenery: Scenery, wrong: Callable) -> bool:
	var bad := scenery.spots().filter(wrong)
	if not bad.is_empty():
		printerr("%d wrong spots, the first is %s" % [bad.size(), bad[0]])
	return bad.is_empty()


func _check(good: bool, complaint: String) -> void:
	if not good:
		printerr(complaint)
		_failures += 1
