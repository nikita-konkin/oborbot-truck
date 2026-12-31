extends SceneTree
## Headless DepotYard test. Run with:
##   godot --headless --path game --script res://tests/test_depot_yard.gd

const DepotYardScript := preload("res://scripts/depot_yard.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if ok:
		print("  ok: ", message)
	else:
		print("  FAIL: ", message)
		failures += 1


func _vehicle(model: int, depot: String, km: float = 0.0) -> Dictionary:
	return {"model": model, "depot": depot, "km": km, "fuel": -1.0, "hull": 100.0, "tires": 100.0}


func _run() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	world._build_buildings()
	get_root().add_child(world)

	var truck := TruckController.new()
	get_root().add_child(truck)
	truck.global_position = Vector3(0.0, world.sample_height(0.0, 14.0) + 0.3, 14.0)

	var career := CareerManager.new()
	get_root().add_child(career)
	career.vehicles = {
		"0": _vehicle(0, "sestroretsk_garage"),
		"1": _vehicle(1, "sestroretsk_garage"),
		"2": _vehicle(2, "sestroretsk_garage"),
		"3": _vehicle(3, "sestroretsk_garage"),
		"4": _vehicle(4, "sestroretsk_garage"),
		"5": _vehicle(5, "sestroretsk_garage"),
		"6": _vehicle(6, "sestroretsk_garage"),
		"7": _vehicle(7, "sestroretsk_garage"),
		"8": _vehicle(8, "gsk_u_deda"),
		"9": _vehicle(9, "gsk_u_deda"),
	}
	career.active_id = "0"

	var yard: Node3D = DepotYardScript.new()
	yard.name = "DepotYard"
	get_root().add_child(yard)
	yard.setup(world, truck, career)
	await process_frame

	_check(yard.get_node_or_null("Depot_sestroretsk_garage") != null, "garage lot is built")
	_check(yard.get_node_or_null("Depot_gsk_u_deda") != null, "GSK lot is built")

	_check(yard.parked.size() == 8, "eight inactive vehicles are parked (%d)" % yard.parked.size())
	_check(not yard.parked.has("0"), "active vehicle is never parked")
	_check(not yard.parked.has("7"), "overflow vehicle still recorded in parked")
	_check(int(yard.overflow.get("sestroretsk_garage", 0)) == 1, "garage overflow held in storage (%d)" % int(yard.overflow.get("sestroretsk_garage", 0)))
	_check(int(yard.overflow.get("gsk_u_deda", 0)) == 0, "GSK has no overflow")

	for id in ["1", "2", "3", "4", "5", "6"]:
		_check(yard.parked.has(id) and int(yard.parked[id].site) == 0, "garage vehicle %s parked at its home lot" % id)
	for id in ["8", "9"]:
		_check(yard.parked.has(id) and int(yard.parked[id].site) == 1, "GSK vehicle %s parked at its home lot" % id)

	# Every parked slot is clear of roads, buildings, trees and the spawn apron.
	for id in yard.parked:
		var pos: Vector3 = yard.parked[id].position
		_check(yard.parked[id].node.has_node("Body/Shape"), "%s blocks traffic" % id)
		var pad := yard.parked[id].node.get_node("../../Pad") as Node3D
		_check(absf(pad.to_local(pos).y - .04) < .005, "%s rests on the pad" % id)
		_check(world.sample_height(pos.x, pos.z) > 0.6, "%s parked on land" % id)
		_check(float(world.road_clearance_info(pos.x, pos.z).edge_dist) >= 6.0, "%s parked off the road" % id)
		var near_building := false
		for b: Vector4 in world.placed_building_centers:
			if Vector2(b.x - pos.x, b.z - pos.z).length() < b.w + 8.0:
				near_building = true
		_check(not near_building, "%s parked clear of buildings" % id)
		var near_tree := false
		for t in world._forest_trees:
			if Vector2(float(t[0]) - pos.x, float(t[2]) - pos.z).length() < 8.0:
				near_tree = true
		_check(not near_tree, "%s parked clear of trees" % id)
		_check(Vector2(pos.x - world.spawn_pos.x, pos.z - world.spawn_pos.z).length() > 20.0, "%s parked clear of the spawn apron" % id)

	# Correct orientation: every parked nose points along its lot's forward.
	for id in yard.parked:
		var node: Node3D = yard.parked[id].node
		var site: Dictionary = DepotYardScript.SITES[int(yard.parked[id].site)]
		var forward: Vector3 = (site.forward as Vector3).normalized()
		var nose: Vector3 = node.global_transform.basis * Vector3(0.0, 0.0, -1.0)
		_check(nose.dot(forward) > 0.95, "%s faces its lot forward direction" % id)

	# No two parked vehicles overlap.
	var positions: Array = []
	for id in yard.parked:
		positions.append(yard.parked[id].position)
	var min_gap := INF
	for i in positions.size():
		for j in range(i + 1, positions.size()):
			min_gap = minf(min_gap, positions[i].distance_to(positions[j]))
	_check(min_gap >= 3.5, "parked vehicles keep a slot-width separation (%.1f m)" % min_gap)

	# refresh() is idempotent: rebuild leaves exactly the same count.
	yard.refresh()
	await process_frame
	_check(yard.parked.size() == 8, "refresh is idempotent (%d parked)" % yard.parked.size())
	var slots_root: Node3D = yard.get_node("Depot_sestroretsk_garage/Slots")
	_check(slots_root.get_child_count() == 6, "garage slots hold exactly six vehicles (%d)" % slots_root.get_child_count())

	# Distance culling hides the distant lot.
	truck.global_position = Vector3(0.0, 17.0, 14.0)
	yard.update_culling()
	_check((yard.get_node("Depot_sestroretsk_garage") as Node3D).visible, "garage lot visible near the garage")
	_check(not (yard.get_node("Depot_gsk_u_deda") as Node3D).visible, "GSK lot culled while far away")
	truck.global_position = Vector3(-755.0, world.sample_height(-755.0, -1875.0) + 0.3, -1875.0)
	yard.update_culling()
	_check(not (yard.get_node("Depot_sestroretsk_garage") as Node3D).visible, "garage lot culled while far away")
	_check((yard.get_node("Depot_gsk_u_deda") as Node3D).visible, "GSK lot visible near GSK")

	# Invalid model records are skipped without error.
	career.vehicles["99"] = {"model": 999, "depot": "sestroretsk_garage", "km": 0.0}
	yard.refresh()
	_check(not yard.parked.has("99"), "invalid model record is skipped")

	yard.queue_free()
	world.queue_free()
	truck.queue_free()
	career.free()
	await process_frame
	if failures == 0:
		print("ALL DEPOT YARD TESTS PASSED")
		quit(0)
	else:
		print("DEPOT YARD TESTS FAILED: ", failures)
		quit(1)
