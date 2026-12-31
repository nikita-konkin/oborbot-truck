extends SceneTree
## Проверяет, что Оборбот сам заезжает на заправку, платит и возвращается к маршруту, а без нужды и без денег не сворачивает.

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	seed(41)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	game.career.owned_upgrades.append("autopilot")
	_budget()
	await _departure()
	await _trip(90.0, 95.0, 3170.0, 5)
	_check(game.fuel_stop.station.is_empty(), "Oborbot turns off the route with a full tank")
	await _trip(17.0, 95.0, 40.0, 5)
	_check(game.fuel_stop.station.is_empty(), "Oborbot heads for a station without money")
	await _trip(90.0, 31.0, 3170.0, 5)
	_check(not game.fuel_stop.station.is_empty(), "Oborbot does not think of his own tokens")
	await _trip(17.0, 95.0, 3170.0, 5)
	_check(not game.fuel_stop.station.is_empty(), "Oborbot does not look for a station on a low tank")
	var purse := 0.0
	for i in 120:
		if game.economy.fuel_pct < 80.0 and game.autopilot.engaged:
			purse = game.economy.rubles
			await _wait(60)
	_check(game.economy.fuel_pct > 80.0 and game.economy.rubles < purse, "Oborbot does not fill the tank at the station")
	await _wait(600)
	_check(game.autopilot.engaged and game.fuel_stop.station.is_empty() and game.world.fuel_station_near(game.truck.global_position).is_empty(), "Oborbot does not return to the route after the station")
	game.economy.fuel_pct = 40.0
	await _wait(5)
	var stop: String = game.fuel_stop.station
	var goal: Vector3 = game.map_overlay.waypoint_pos
	var left := RoutePlanner.route_length_m(game.route_planner.compute_route(game.truck.global_position, goal, false))
	_check(stop.is_empty() or RoutePlanner.route_length_m(game.route_planner.compute_route(game.world.poi_position(stop), goal, false)) < left, "Oborbot turns back to a station farther from the goal")
	game.economy.fuel_pct = 17.0
	game._toggle_autopilot()
	_check(game.fuel_stop.station.is_empty(), "Oborbot keeps the station in mind after giving the wheel back")
	print("Fuel stop failures %d" % failures)
	quit(1 if failures else 0)


func _budget() -> void:
	game.economy.hour = 12.0
	game.economy.fuel_pct = 40.0
	game.economy.tokens_pct = 30.0
	game.economy.rubles = 83.0 * game.economy.get_tariff_rate()
	game.economy.refuel_and_recharge(false, 1.0, game.fuel_stop.allocation.bind(false))
	_check(game.economy.tokens_pct >= 85.0 and game.economy.fuel_pct >= 64.0 and is_equal_approx(game.economy.fuel_pct + game.economy.tokens_pct, 153.0), "A partial stop did not buy enough tokens to return from the cape within budget")


func _departure() -> void:
	var pump: Vector3 = game.world.poi_position("sestroretsk_azs")
	game.relocate_truck(game.world.nearest_road_point(pump) + Vector3.UP * 0.6, 0.0)
	await _wait(30)
	game.economy.fuel_pct = 17.0
	game.economy.tokens_pct = 63.0
	game.economy.rubles = 4200.0
	game.map_overlay.set_waypoint(game.world.poi_position("kpp_lakhta"))
	game._toggle_autopilot()
	await _wait(5)
	_check(game.autopilot.engaged and game.economy.fuel_pct > 90.0, "Oborbot ended the trip at the starting pump")


func _trip(fuel: float, tokens: float, rubles: float, frames: int) -> void:
	game.autopilot.release()
	game.economy.fuel_pct = fuel
	game.economy.tokens_pct = tokens
	game.economy.rubles = rubles
	game.relocate_truck(game.world.nearest_road_point(game.world.poi_position("sestroretsk_garage")) + Vector3.UP * 0.6, 0.0)
	await _wait(30)
	game.map_overlay.set_waypoint(game.world.poi_position("zelenogorsk"))
	game._toggle_autopilot()
	await _wait(frames)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
