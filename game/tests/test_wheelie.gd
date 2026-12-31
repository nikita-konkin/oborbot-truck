extends SceneTree
## Проверяет, что старт с форсажем приподнимает нос и не мешает ехать.

const LAUNCH := 90
const SETTLED := 180

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1600, 1, 1600)
	shape.shape = box
	shape.position.y = -0.5
	floor.add_child(shape)
	root.add_child(floor)
	var dry: Dictionary = await _launch(0, true)
	_check(dry.front > 0.12, "Nose does not rise on a turbo launch: %f" % dry.front)
	_check(dry.rear < 0.03, "Rear wheels leave the ground on a turbo launch: %f" % dry.rear)
	_check(dry.level < 0.03, "Nose does not come back level: %f" % dry.level)
	_check(dry.jolt < TruckController.CRASH_JOLT, "Turbo launch jolts the hull: %f" % dry.jolt)
	var plain: Dictionary = await _launch(0, false)
	_check(plain.front < 0.04, "Nose rises without turbo: %f" % plain.front)
	var ice: Dictionary = await _launch(0, true, "OPEN_ICE")
	_check(ice.front < dry.front * 0.4, "Ice does not spoil the launch: %f" % ice.front)
	var loaded: Dictionary = await _launch(0, true, "HIGHWAY", 6000.0)
	_check(loaded.front < dry.front * 0.7, "Cargo does not hold the nose down: %f" % loaded.front)
	var towing: Dictionary = await _launch(4, true, "HIGHWAY", 0.0, true)
	_check(towing.front < dry.front * 0.5, "Trailer does not hold the nose down: %f" % towing.front)
	var trike: Dictionary = await _launch(1, true)
	_check(trike.front > 0.0 and trike.front < 0.07, "Trike rears up too much: %f" % trike.front)
	var rolling: Dictionary = await _launch(0, true, "HIGHWAY", 0.0, false, 12.0)
	_check(rolling.front < 0.04, "Nose rises when turbo starts at speed: %f" % rolling.front)
	_check(absf(await _turned()) > 0.1, "Steering is lost during the launch")
	print("Wheelie failures ", failures)
	quit(1 if failures else 0)


func _truck(index: int, surface: String) -> TruckController:
	var truck := TruckController.new()
	root.add_child(truck)
	truck.setup_vehicle(index)
	truck.surface = surface
	truck.has_dflash_turbo = true
	truck.teleport(Vector3(0, 0.05, 0), 0.0)
	truck.set_test_controls(0.0, 0.0)
	for i in SETTLED:
		await physics_frame
	return truck


func _heights(truck: TruckController) -> Vector2:
	var front := -INF
	var rear := -INF
	for wheel in truck._wheels:
		var height: float = wheel.node.global_position.y - wheel.radius
		if wheel.front:
			front = maxf(front, height)
		else:
			rear = maxf(rear, height)
	return Vector2(front, rear)


func _launch(index: int, turbo: bool, surface := "HIGHWAY", cargo := 0.0, towing := false, speed := 0.0) -> Dictionary:
	var truck: TruckController = await _truck(index, surface)
	truck.set_cargo_load_kg(cargo)
	truck.trailer_coupled = towing
	truck.linear_velocity = Vector3(0, 0, -speed)
	for i in 30:
		await physics_frame
	var start := _heights(truck)
	var front := 0.0
	var rear := 0.0
	var jolt := 0.0
	if turbo:
		Input.action_press("turbo_boost")
	truck.set_test_controls(1.0, 0.0)
	for i in LAUNCH:
		await physics_frame
		var now := _heights(truck) - start
		front = maxf(front, now.x)
		rear = maxf(rear, now.y)
		jolt = maxf(jolt, truck.last_jolt)
	var level := absf((_heights(truck) - start).x)
	Input.action_release("turbo_boost")
	truck.free()
	return {"front": front, "rear": rear, "jolt": jolt, "level": level}


func _turned() -> float:
	var truck: TruckController = await _truck(0, "HIGHWAY")
	var heading := truck.global_rotation.y
	Input.action_press("turbo_boost")
	truck.set_test_controls(1.0, 1.0)
	for i in LAUNCH:
		await physics_frame
	var turn := angle_difference(heading, truck.global_rotation.y)
	Input.action_release("turbo_boost")
	truck.free()
	return turn


func _check(passed: bool, failure: String) -> void:
	if not passed:
		failures += 1
		push_error(failure)
