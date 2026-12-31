extends SceneTree
## Проверяет, что подвеска поднимает и опускает кузов, а колёса стоят на земле.

const Parts := preload("res://scripts/parts.gd")
const Visuals := preload("res://scripts/tuning_visuals.gd")
const Stats := preload("res://scripts/vehicle_stats.gd")
const Trailer := preload("res://scripts/trailer_controller.gd")
const Workshop := preload("res://scripts/workshop.gd")
const SETTLE := 150

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_floor()
	await _freight_suspension_raises_the_body()
	await _sport_suspension_lowers_the_body()
	await _trike_is_raised_less()
	for index in [0, 1, 3, 21]:
		for variant in [1, 2]:
			await _wheels_stay_on_the_ground(index, variant)
	await _factory_suspension_returns_the_height()
	await _collision_shape_moves_with_the_body()
	await _trailer_wheels_stay_down_behind_a_raised_tractor()
	await _raised_truck_does_not_roll_over_in_a_slalom()
	_parked_wheels_stay_at_their_height()
	_clearance_on_the_board_follows_the_body()
	await _workshop_raises_the_body_over_the_wheels()
	print("Ride height failures ", failures)
	quit(1 if failures else 0)


func _floor() -> void:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	shape.position.y = -0.5
	floor.add_child(shape)
	root.add_child(floor)


func _truck(index: int, installed: Dictionary) -> TruckController:
	var truck := TruckController.new()
	root.add_child(truck)
	truck.setup_vehicle(index)
	truck.apply_tuning(installed)
	truck.surface = "HIGHWAY"
	truck.controls_enabled = false
	truck.teleport(Vector3(0, 0.05, 0), 0.0)
	await _settle(SETTLE)
	return truck


func _settle(frames: int) -> void:
	for i in frames:
		await physics_frame


func _height(index: int, installed: Dictionary) -> float:
	var truck: TruckController = await _truck(index, installed)
	var height := truck.global_position.y
	truck.free()
	return height


func _freight_suspension_raises_the_body() -> void:
	var rise: float = await _height(0, {"suspension": 1}) - await _height(0, {})
	_check(absf(rise - 0.07) < 0.015, "Freight suspension does not raise the truck by seven centimetres: %f" % rise)


func _sport_suspension_lowers_the_body() -> void:
	var drop: float = await _height(3, {}) - await _height(3, {"suspension": 2})
	_check(drop > 0.02 and drop < 0.06, "Sport suspension does not lower the truck: %f" % drop)


func _trike_is_raised_less() -> void:
	var rise: float = await _height(1, {"suspension": 1}) - await _height(1, {})
	_check(rise > 0.02 and rise < 0.05, "Trike is not raised in proportion to its size: %f" % rise)


func _wheels_stay_on_the_ground(index: int, variant: int) -> void:
	var truck: TruckController = await _truck(index, {"suspension": variant})
	var gap := truck.measure_wheel_ground_gap()
	truck.free()
	_check(gap >= 0.0 and gap < 0.03, "Wheels of vehicle %d leave the ground with suspension %d: %f" % [index, variant, gap])


func _factory_suspension_returns_the_height() -> void:
	var truck: TruckController = await _truck(0, {"suspension": 1})
	truck.apply_tuning({})
	await _settle(SETTLE)
	var height := truck.global_position.y
	truck.free()
	var stock := await _height(0, {})
	_check(absf(height - stock) < 0.01, "Removed suspension does not return the factory height")


func _collision_shape_moves_with_the_body() -> void:
	var truck: TruckController = await _truck(0, {})
	var before: float = truck.get_node("ChassisCollider").global_position.y
	truck.apply_tuning({"suspension": 1})
	await _settle(SETTLE)
	var rise: float = truck.get_node("ChassisCollider").global_position.y - before
	truck.free()
	_check(rise > 0.05, "Collision shape does not rise with the body")


func _trailer_wheels_stay_down_behind_a_raised_tractor() -> void:
	var truck: TruckController = await _truck(4, {"suspension": 1})
	var trailer := Trailer.new()
	root.add_child(trailer)
	trailer.couple_to(truck)
	await _settle(SETTLE)
	var gap := trailer.measure_wheel_ground_gap()
	trailer.uncouple()
	trailer.free()
	truck.free()
	_check(gap >= 0.0 and gap < 0.05, "Trailer wheels hang behind a raised tractor: %f" % gap)


func _raised_truck_does_not_roll_over_in_a_slalom() -> void:
	var truck: TruckController = await _truck(5, {"suspension": 1})
	truck.controls_enabled = true
	truck.linear_velocity = Vector3(0, 0, -18)
	var lean := 1.0
	for i in 240:
		truck.set_test_controls(0.6, 1.0 if i % 120 < 60 else -1.0)
		await physics_frame
		lean = minf(lean, truck.global_basis.y.y)
	truck.free()
	_check(lean > 0.95, "Raised truck leans dangerously in a slalom")


func _parked_wheels_stay_at_their_height() -> void:
	var model: Node3D = load(TruckController.VEHICLES[0].path).instantiate()
	var wheel: Node3D = model.get_node("Wheel_FL")
	var factory := wheel.position.y
	Visuals.stance(model, 0, {"suspension": 2})
	var body := Visuals.stance(model, 0, {"suspension": 1})
	var height := body + wheel.position.y
	model.free()
	_check(is_equal_approx(height, factory), "Parked wheels leave the ground")


func _clearance_on_the_board_follows_the_body() -> void:
	_check(is_equal_approx(Stats.new(0, {"suspension": 1}).value("clearance") - Stats.new(0, {}).value("clearance"), 7.0), "Board clearance does not follow the suspension")


func _workshop_raises_the_body_over_the_wheels() -> void:
	var career := CareerManager.new()
	var shop := Workshop.new(career, EconomyState.new())
	root.add_child(shop)
	await process_frame
	var before: float = shop._car.position.y
	shop._select("suspension")
	shop._preview(1)
	var rise: float = shop._car.position.y - before
	shop.close()
	await process_frame
	career.free()
	_check(is_equal_approx(rise, 0.07), "Workshop does not raise the body")


func _check(passed: bool, failure: String) -> void:
	if not passed:
		failures += 1
		push_error(failure)
