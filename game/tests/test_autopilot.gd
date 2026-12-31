extends SceneTree
## Проверяет, что Оборбот водит только после покупки, тратит токены, отдаёт руль и на Q4 съезжает с дороги.

var failures := 0
var game: Node
var reasons: Array[String] = []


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
	game.autopilot.released.connect(func(reason: String) -> void: reasons.append(reason))
	game.map_overlay.set_waypoint(game.world.poi_position("gorskaya_azs"))
	game._debug_fleet_unlocked = false
	game._toggle_autopilot()
	_check(not game.autopilot.engaged, "Oborbot drives without the upgrade")
	game.career.owned_upgrades.append("autopilot")
	game.economy.tokens_pct = 80.0
	var from: Vector3 = game.truck.global_position
	game._toggle_autopilot()
	await _wait(1200)
	_check(from.distance_to(game.truck.global_position) > 100.0, "Oborbot does not follow the route")
	_check(game.economy.tokens_pct < 77.0, "Driving costs Oborbot no extra tokens")
	game.autopilot._idle = 100.0
	await _wait(100)
	_check(game.truck.is_reversing(), "Oborbot does not back out of trouble")
	await _wait(320)
	_check(not game.truck.is_reversing(), "Oborbot keeps rolling backwards after trouble")
	Input.action_press("steer_left")
	await _wait(3)
	Input.action_release("steer_left")
	_check(reasons == ["driver"] and not game.truck._test_override, "Driver cannot take the wheel back")
	game.economy.tokens_pct = 11.0
	game.boris.mood = 0.0
	game._toggle_autopilot()
	await _wait(1300)
	_check(reasons.back() == "ditch", "Oborbot drives straight on Q4")
	game.economy.tokens_pct = 60.0
	game.relocate_truck(game.world.nearest_road_point(game.truck.global_position) + Vector3.UP * 0.6, 0.0)
	await _wait(30)
	game.map_overlay.set_waypoint(game.world.nearest_road_point(game.truck.global_position + Vector3(0, 0, 60)))
	game._toggle_autopilot()
	for i in 60:
		if game.autopilot.engaged:
			await _wait(60)
	_check(reasons.back() == "arrived" and game.truck.speed_kmh < 5.0, "Oborbot does not stop at the goal")
	game.rivals.trigger_sos(0)
	_check(game.map_overlay.has_waypoint and game._route_goal() == game.map_overlay.waypoint_pos, "Call for help replaced the driver's waypoint")
	game.rivals.recover(game.rivals.stranded_id())
	game.map_overlay.set_target_route(true, game.world.poi_position("sestroretsk_garage"), PackedVector2Array())
	_check(not game._autopilot_obstacle().begins_with("Нет маршрута"), "Oborbot cannot find the garage")
	game.economy.tokens_pct = 100.0
	game.economy.fuel_pct = 100.0
	for id: String in ["peterhof", "zelenogorsk"]:
		game.relocate_truck(game.world.nearest_road_point(game.world.poi_position(id)) + Vector3.UP * 0.6, 0.0)
		await _wait(30)
		game.autopilot.troubles = 0
		game.map_overlay.set_waypoint(game.world.poi_position("sestroretsk_garage"))
		game._toggle_autopilot()
		await _wait(1500)
		_check(game.autopilot.engaged and game.autopilot.troubles == 0, "Oborbot runs into the bank on leaving %s by the road" % id)
		game.autopilot.release()
	print("Autopilot failures %d, reasons %s" % [failures, reasons])
	quit(1 if failures else 0)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)
