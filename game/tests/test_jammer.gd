extends SceneTree
## Проверяет, что у глушилки Оборбот останавливается и отдаёт руль, а с фильтром Никиты едет дальше.

var failures := 0
var game: Node
var reasons: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	seed(61)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	game.career.owned_upgrades.append("autopilot")
	game.autopilot.released.connect(func(reason: String) -> void: reasons.append(reason))
	await _approach(0)
	_check(reasons.back() == "jammed" and game.truck.speed_kmh < 6.0, "Oborbot does not stop when the jammer blinds him")
	game._toggle_autopilot()
	_check(not game.autopilot.engaged and "глушилк" in game._autopilot_obstacle().to_lower(), "Blinded Oborbot takes the wheel again")
	await _approach(37, true)
	_check(game.autopilot.engaged and game.truck.speed_kmh > 10.0, "Filter from Nikita does not help Oborbot")
	print("Jammer failures %d, reasons %s" % [failures, reasons])
	quit(1 if failures else 0)


func _approach(reputation: int, filter: bool = false) -> void:
	game.autopilot.release()
	game.economy.tokens_pct = 93.0
	game.economy.fuel_pct = 93.0
	game.story.add_reputation("konkin", reputation - game.story.get_reputation("konkin"))
	if filter:
		game.career.owned_upgrades.append("gnss_filter")
	var goal: Vector3 = game.world.poi_position("bronka")
	var route: PackedVector2Array = game.autopilot._smooth(game.route_planner.compute_route(game.world.poi_position("kronstadt"), goal))
	var at := 0
	while route[at].distance_to(Vector2(goal.x, goal.z)) > 290.0:
		at += 1
	var way := route[at + 3] - route[at]
	game.relocate_truck(game.world.nearest_road_point(Vector3(route[at].x, 0.0, route[at].y)) + Vector3.UP * 0.6, game._yaw_toward(Vector3(way.x, 0.0, way.y)))
	await _wait(30)
	game.map_overlay.set_waypoint(goal)
	game._toggle_autopilot()
	await _wait(900)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
