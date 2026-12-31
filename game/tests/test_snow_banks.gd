extends SceneTree
## Проверяет на ходу, что снежный вал — сугроб, а не стена: тяжёлая машина переваливает
## через него и теряет ход, лёгкая на малом ходу вязнет и выезжает назад.

const ZIL := 0
const UAZ := 5
const TRACTOR := 4

var failures := 0
var game: Node
var bank: Transform3D
var out: Vector3
var along: Vector3


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	bank = _bank()
	out = bank.basis.x.normalized()
	along = bank.basis.z.normalized()
	var heavy := await _cross(ZIL, 15.0)
	_check(heavy.reach > 4.0, "Heavy truck did not get over a snow bank")
	var fast := await _cross(ZIL, 40.0)
	_check(fast.slowest < 36.0, "Snow bank did not slow a heavy truck")
	var hull: float = game.career.hull_health_pct
	var rush := await _cross(ZIL, 60.0)
	_check(rush.jolt < TruckController.CRASH_JOLT and game.career.hull_health_pct == hull, "Snow bank damaged the hull at speed")
	_check(rush.pitch > 3.0, "Truck did not heave over a snow bank")
	var crawl := await _cross(UAZ, 0.0)
	_check(crawl.reach < 2.0 and crawl.speed < 2.0, "Light truck did not stick in a snow bank at a crawl")
	game.truck.set_test_controls(-1.0, 0.0)
	for i in 120:
		await physics_frame
	_check((game.truck.global_position - bank.origin).dot(out) < -6.0, "Stuck light truck could not back out of a snow bank")
	var run := await _cross(UAZ, 30.0)
	_check(run.reach > 4.0, "Light truck did not get over a snow bank at speed")
	var slide := await _ride(ZIL, bank.origin - out * 2.2, (along + out * 0.12).normalized(), 40.0, 90)
	_check((game.truck.global_position - bank.origin).dot(along) > 12.0 and slide.slowest > 25.0, "Snow bank caught a truck that only brushed it")
	var rig := await _cross(TRACTOR, 15.0, true)
	_check((game.trailer.global_position - bank.origin).dot(out) > 3.0 and rig.fold < 25.0, "Tractor did not take its semi-trailer straight over a snow bank")
	game.trailer.set_active(false)
	game.truck.setup_vehicle(ZIL)
	game.relocate_truck(bank.origin, game._yaw_toward(out))
	var berth: Transform3D = game.truck.global_transform
	_check(absf((berth.origin - bank.origin).dot(out)) > 3.0, "Truck was set down inside a snow bank")
	_check(absf(berth.basis.z.dot(out)) < 0.3, "Truck was set down across the road between the banks")
	var shut := _shut()
	_check(shut.is_empty(), "Snow bank lies across a way off the road at %s" % [shut])
	print("Snow bank failures %d" % failures)
	quit(1 if failures else 0)


func _bank() -> Transform3D:
	for poses: Array in game.world.get_node("SnowBanks")._found:
		if poses.size() > 40 and not game.world._near_any_poi(poses[20].origin.x, poses[20].origin.z, 200.0):
			return poses[20]
	return Transform3D.IDENTITY


func _shut() -> Array:
	var spots := []
	var cells: Dictionary = game.world.banks._cells
	var ways: PackedVector2Array = game.route_planner.links()
	for i in range(0, ways.size(), 2):
		for k in ceili(ways[i].distance_to(ways[i + 1]) / 2.0):
			var spot := ways[i].move_toward(ways[i + 1], k * 2.0)
			for pose: Transform3D in cells.get(Vector2i((spot / 20.0).floor()), []):
				if Vector2(pose.origin.x, pose.origin.z).distance_to(spot) < 5.0:
					spots.append(spot.round())
	return spots


func _cross(vehicle: int, kmh: float, towing: bool = false) -> Dictionary:
	game.truck.setup_vehicle(vehicle)
	var nose: float = game.truck._wheels.map(func(wheel) -> float: return wheel.rest_pos.z).min()
	var back := 1.25 - nose if kmh == 0.0 else maxf(9.0, kmh / 6.0)
	return await _ride(vehicle, bank.origin - out * back, out, kmh, 900 if towing else 300, towing)


func _ride(vehicle: int, from: Vector3, way: Vector3, kmh: float, frames: int, towing: bool = false) -> Dictionary:
	var truck: TruckController = game.truck
	if game.trailer != null:
		game.trailer.set_active(false)
	truck.setup_vehicle(vehicle)
	truck.teleport(Vector3(from.x, game.world.sample_height(from.x, from.z) + 0.3, from.z), game._yaw_toward(way))
	truck.set_test_controls(0.0, 0.0)
	if towing:
		game._ensure_trailer()
		game.trailer.couple_to(truck)
	for i in 30:
		await physics_frame
	truck.linear_velocity = way * kmh / 3.6
	if towing:
		game.trailer.linear_velocity = truck.linear_velocity
	var seen := {"slowest": kmh, "jolt": 0.0, "pitch": 0.0, "fold": 0.0}
	var rest: float = truck.body_pitch_deg
	for i in frames:
		truck.set_test_controls(1.0 if truck.speed_kmh < maxf(kmh, 5.0) or kmh == 0.0 else 0.0, 0.0)
		await physics_frame
		seen.slowest = minf(seen.slowest, truck.speed_kmh) if i > 0 else seen.slowest
		seen.jolt = maxf(seen.jolt, truck.last_jolt)
		seen.pitch = maxf(seen.pitch, absf(truck.body_pitch_deg - rest))
		if towing:
			seen.fold = maxf(seen.fold, rad_to_deg(truck.global_basis.z.angle_to(game.trailer.global_basis.z)))
		var last: Node3D = game.trailer if towing else truck
		if (last.global_position - bank.origin).dot(out) > 4.5:
			break
	seen.reach = (truck.global_position - bank.origin).dot(out)
	seen.speed = truck.speed_kmh
	return seen


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)
