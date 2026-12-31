extends SceneTree
## Проверяет, что на Q4 Боря иногда увозит Миху в другое место с поводом, не тратит ни токенов, ни топлива и уходит, когда Оборбот приходит в себя.

var failures := 0
var game: Node
var reasons: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	seed(29)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	game.boris.mood = 1.0
	var from: Vector3 = game.world.poi_position("sestroretsk_azs")
	var trip: Vector3 = game.world.poi_position("gsk_u_deda")
	_check(range(40).all(func(_i: int) -> bool: return game.boris.place(from, trip, 91.0) != "gsk_u_deda"), "Borya takes Mikha to the place he was going to anyway")
	_check(game.boris.place(from, game.world.poi_position("bronka"), 9.0).is_empty(), "Borya leaves for another place with an empty tank")
	_check(not game.boris.place(from, game.world.poi_position("bronka"), 24.0).is_empty(), "Borya does not trust a quarter of a tank")
	_check(game.boris.PLACES.all(func(id: String) -> bool: return not String(OborbotController.QUOTES.get(game.boris.excuse(id), {}).get("authentic", "")).is_empty()), "Borya has no excuse for one of his places")
	game.career.owned_upgrades.append("autopilot")
	game.autopilot.released.connect(func(reason: String) -> void: reasons.append(reason))
	await _trip()
	_check(game.autopilot.detour == game.world.poi_position("kronstadt"), "Borya does not turn off the route on Q4")
	game.economy.tokens_pct = 83.0
	await _wait(5)
	_check(game.autopilot.engaged and game.autopilot.detour == Vector3.INF, "Borya stays at the wheel after a refill")
	await _trip()
	game._set_quiet(true)
	var tokens: float = game.economy.tokens_pct
	var fuel: float = game.economy.fuel_pct
	for i in 120:
		if game.autopilot.engaged:
			await _wait(60)
	_check(tokens - game.economy.tokens_pct < 0.2, "Borya spends the tokens of Oborbot")
	_check(fuel - game.economy.fuel_pct < 4.0, "Borya burns the fuel of Mikha")
	_check(reasons.back() == "elsewhere" and game.world.is_yard(game.truck.global_position), "Borya does not bring Mikha to the wrong place")
	print("Borya failures %d, reasons %s" % [failures, reasons])
	quit(1 if failures else 0)


# Starts near Kronstadt with fuel only for the shortest detour.
func _trip() -> void:
	var line: PackedVector2Array = game.autopilot._smooth(game.route_planner.compute_route(game.world.poi_position("kronstadt"), game.world.poi_position("gorskaya_dam_entry")))
	game.autopilot.release()
	game.economy.tokens_pct = 11.0
	game.economy.fuel_pct = 14.9
	game.relocate_truck(game.world.nearest_road_point(Vector3(line[100].x, 0.0, line[100].y)) + Vector3.UP * 0.6, 0.0)
	await _wait(30)
	game.map_overlay.set_waypoint(game.world.poi_position("gorskaya_dam_entry"))
	game._toggle_autopilot()
	game.autopilot.lapse_in = 0.1
	await _wait(12)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
