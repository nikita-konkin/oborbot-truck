extends SceneTree
## Проверяет в основной сцене, что мир твёрдый, а удары наносят урон.

const SPEED := 22.0

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _house_stops_the_truck()
	await _tree_stops_the_truck()
	await _rival_stops_the_truck()
	await _traffic_stops_the_truck()
	await _crash_damages_hull_and_cargo()
	await _braking_leaves_hull_intact()
	await _rival_waits_behind_the_truck()
	_teleport_avoids_houses()
	game.queue_free()
	await process_frame
	print("Collision failures ", failures)
	quit(1 if failures else 0)


func _house_stops_the_truck() -> void:
	var house: Vector4 = _open_house()
	_check(await _advance(Vector3(house.x, 0, house.z), house.w + 9.0) < house.w + 9.0, "Truck drove through a house")


func _tree_stops_the_truck() -> void:
	for tree: Vector3 in game.world.tree_spots:
		var start := tree + Vector3.RIGHT * 11.0
		start.y = game.world.sample_height(start.x, start.z) + 0.35
		var pose := Transform3D(Basis(Vector3.UP, PI / 2), start)
		if game.world.banks.berth(start, PI / 2).is_equal_approx(pose) and absf(start.y - tree.y) < 1.0:
			_check(await _advance(tree, 11.0) < 11.0, "Truck drove through a tree")
			return
	_check(false, "No tree had a clear approach")


func _rival_stops_the_truck() -> void:
	var unit = game.rivals._units[2]
	unit.is_sos = true
	var before: int = game.story.get_reputation("konkin")
	var travel := await _advance(unit.body.global_position, 14.0, unit.body.global_basis.x)
	_check(travel < 14.0, "Truck drove through a rival")
	_check(game.story.get_reputation("konkin") < before, "Rammed rival did not take offence")
	unit.is_sos = false


func _traffic_stops_the_truck() -> void:
	var car = game.traffic._vehicles[3]
	car.cruise = 0.0
	car.speed = 0.0
	_check(await _advance(car.body.global_position, 14.0, car.body.global_basis.x) < 14.0, "Truck drove through traffic")


func _crash_damages_hull_and_cargo() -> void:
	game.career.hull_health_pct = 100.0
	game.career.generated_contracts.assign([game.career._generate_job("normal")])
	game.career.accept_contract(game.career.generated_contracts[0].id)
	game.career.contract_stage = "DELIVERY"
	var house: Vector4 = _open_house()
	await _advance(Vector3(house.x, 0, house.z), house.w + 9.0)
	print("Hull after crash %.1f, cargo %.1f" % [game.career.hull_health_pct, game.career.cargo_integrity])
	_check(game.career.hull_health_pct < 85.0 and game.career.cargo_integrity < 85.0, "Crash left hull or cargo intact")
	game.career.abandon_contract()


func _braking_leaves_hull_intact() -> void:
	game.career.hull_health_pct = 100.0
	game.relocate_truck(game.world.spawn_pos, 0.0)
	await physics_frame
	game.truck.linear_velocity = Vector3(0, 0, -SPEED)
	game.truck.set_test_controls(-1.0, 0.0)
	for i in 60:
		await physics_frame
	game.truck.clear_test_controls()
	_check(game.career.hull_health_pct == 100.0, "Ordinary braking damaged the hull")


func _rival_waits_behind_the_truck() -> void:
	var unit = game.rivals._units[1]
	var spot: Vector2 = unit.trip.point(unit.distance + 26.0)
	var way: Vector2 = unit.trip.heading(unit.distance + 26.0)
	var ahead := Vector3(spot.x, game.world.sample_height(spot.x, spot.y) + 0.4, spot.y)
	game.relocate_truck(ahead, atan2(-way.x, -way.y))
	for i in 240:
		await physics_frame
	_check(game.truck.global_position.distance_to(ahead) < 2.0, "Rival pushed a parked truck away")


func _teleport_avoids_houses() -> void:
	var house: Vector4 = _open_house()
	_check(not game.world.is_built(game.world.free_spot(Vector3(house.x, 0, house.z))), "Teleport can leave the truck inside a house")


func _open_house() -> Vector4:
	for house: Vector4 in game.world.placed_building_centers:
		var clear := true
		for step in range(0, 40, 4):
			var x: float = house.x + house.w + step
			clear = clear and absf(game.world.sample_height(x, house.z) - house.y) < 1.2 and not game.world.is_built(Vector3(x + 4.0, 0, house.z))
		if clear:
			return house
	return Vector4.ZERO


func _advance(target: Vector3, gap: float, side := Vector3.RIGHT) -> float:
	side = Vector3(side.x, 0, side.z).normalized()
	var start := target + side * gap
	start.y = game.world.sample_height(start.x, start.z) + 0.35
	game.relocate_truck(start, atan2(side.x, side.z))
	await physics_frame
	game.truck.linear_velocity = -side * SPEED
	for i in 75:
		await physics_frame
	var gone: Vector3 = start - game.truck.global_position
	return gone.dot(side)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
