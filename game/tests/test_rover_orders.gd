extends SceneTree
## Exercises the actual residential rounds without advancing the game clock.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var book := EconomyState.new()
	book.from_save_dict({"rubles": 3257})
	_check(book.rubles == 3257, "Old balance changed without courier state")
	var fleet := world.get_rover_agents().filter(func(agent: RoverAgent) -> bool: return agent.rover_kind == "ryzhik")
	_check(fleet.size() >= 9, "Missing residential routes")
	_check(fleet.any(func(agent: RoverAgent) -> bool:
		return agent.get_parent().position.distance_to(world.spawn_pos) < 40.0), "No courier in sight on the first street")
	var snapshot := world.courier_positions()
	var first: Node3D = fleet[0].get_parent()
	var original := first.global_position
	first.global_position += Vector3.RIGHT * 41
	_check(snapshot[0] == original and world.courier_positions()[0] == first.global_position, "Courier positions leaked between ticks")
	first.global_position = original
	var drivers := world.get_rover_agents()
	drivers.clear()
	_check(world.get_rover_agents().size() == fleet.size() + 2, "Caller cleared the rover registry")
	var trees := Plot.new()
	for tree in world.tree_spots:
		trees.take(tree.x, tree.z, 1)
	var car := Node3D.new()
	root.add_child(car)
	car.rotation.y = PI / 2.0
	var obstacles := PackedVector3Array([Vector3(-19,0,0), Vector3(-7,4,0), Vector3(-12,0,0), Vector3(-6,0,3)])
	_check(is_equal_approx(world.rover_room(car, obstacles), 4.0), "Rotated truck ignored the nearest courier in its lane")
	car.rotation.y = 0.0
	for agent in fleet:
		var body: Node3D = agent.get_parent()
		car.position = body.position + Vector3.BACK * 7
		_check(world.rover_room(car) == 0, "Driver failed to stop for a courier")
		_check(not agent.can_interact(body.position), "Moving courier offers a reward")
		var order: String = agent.order()
		var parcel: Mesh = agent._parcel.mesh
		_check(parcel.get_aabb().size.x * agent._parcel.scale.x <= 0.61, "Cargo overhangs the rover")
		var start := body.position
		agent._snow_timer = 0
		for i in 500:
			agent._process(0.1)
			if agent.is_stuck:
				break
		_check(agent.is_stuck, "Courier missed the drift")
		var drift := body.position
		_check(not agent.try_interact(drift, book).is_empty(), "Help was refused")
		agent._process(0.4)
		_check(body.position != drift and agent.order() == order, "Help lost the parcel or failed to restart")
		var arrived := false
		for i in 1100:
			agent._process(0.1)
			if agent.handing():
				arrived = true
			if agent.order() != order:
				break
		_check(arrived and agent.order() != order and body.position.distance_to(start) < 1, "Order failed to turn over at the post")
		_check(agent._parcel.visible and agent._parcel.mesh != parcel, "Next consignment kept the previous cargo")
		agent.is_stuck = true
		agent._snow_timer = 120
		agent._process(121)
		_check(not agent.is_stuck, "Snow immobilized courier indefinitely")
		book.rubles = 2450
		var balance := book.rubles
		car.position = body.position
		agent.hit(car, 3.2, book)
		agent.hit(car, 3.2, book)
		_check(balance - book.rubles == 500, "Repeated contact charged an incorrect fine")
		car.position += Vector3.RIGHT * 10
		agent.hit(car, 3.2, book)
		car.position = body.position
		_check(agent.hit(car, 3.2, book), "Second collision was ignored")
		for path in agent.rounds:
			for i in range(1, path.size()):
				for j in 40:
					var point: Vector3 = path[i - 1].lerp(path[i], j / 39.0)
					_check(trees.vacant(point.x, point.z, 0.6), "Route clips a tree")
					_check(point.distance_to(start) < 100 and world.road_clearance_info(point.x, point.z).edge_dist > 0.6, "Courier left its local verge")
					for house in world._houses:
						if absf(point.x - house.x) > 40 or absf(point.z - house.z) > 40:
							continue
						var local := Basis(Vector3.UP, -house.yaw) * (point - Vector3(house.x, house.y, house.z))
						_check(absf(local.x) > house.w / 2 + 0.5 or absf(local.z) > house.d / 2 + 0.5, "Route crosses a house")
	print("Courier failures ", failures)
	quit(int(failures > 0))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(message)
