extends SceneTree
## Проверяет, что путь Оборбота не проскакивает поворот и не возвращается к нему, и что тесный угол в Зеленогорске он проходит без ударов.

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
	for trip: Array in [["zelenogorsk_azs", "zelenogorsk"], ["gorskaya_azs", "gorskaya_dam_entry"], ["gorskaya_dam_entry", "gsk_u_deda"]]:
		_check(_retraced(trip[0], trip[1]) < 4.0, "Oborbot runs past a turn and comes back on the way from %s" % trip[0])
	for trip: Array in [["bronka", "peterhof_azs"], ["zelenogorsk_azs", "gorskaya_azs"], ["zelenogorsk", "gorskaya_azs"]]:
		_check(_free(trip[0], trip[1]) > 2.5, "Snow bank lies on Oborbots way from %s" % trip[0])
	game.career.owned_upgrades.append("autopilot")
	game.economy.tokens_pct = 40.0
	game.economy.fuel_pct = 30.0
	game.economy.rubles = 3900.0
	game.relocate_truck(game.world.nearest_road_point(Vector3(-4096.0, 0.0, -3479.0)) + Vector3.UP * 0.6, 0.0)
	await _wait(30)
	game.map_overlay.set_waypoint(game.world.poi_position("zelenogorsk"))
	game._toggle_autopilot()
	for i in 120:
		if game.autopilot.engaged:
			await _wait(60)
	_check(not game.autopilot.engaged and game.autopilot.troubles == 0, "Oborbot hits the house on the corner in Zelenogorsk")
	print("Autopilot line failures %d" % failures)
	quit(1 if failures else 0)


# The longest stretch of the line that is driven only to come back to its start.
func _retraced(from: String, to: String) -> float:
	var line := _line(from, to)
	var longest := 0.0
	for i in line.size() - 2:
		for k in range(i + 2, mini(i + 10, line.size())):
			var away := 0.0
			for m in range(i, k):
				away = maxf(away, line[i].distance_to(line[m]))
			longest = maxf(longest, away - line[i].distance_to(line[k]))
	return longest


# The narrowest gap between the line and the snow banks.
func _free(from: String, to: String) -> float:
	var free := INF
	for spot in _line(from, to):
		for pose: Transform3D in game.world.banks._cells.get(Vector2i((spot / 20.0).floor()), []):
			var half := Vector2(pose.basis.z.x, pose.basis.z.z) * 4.5
			var middle := Vector2(pose.origin.x, pose.origin.z)
			free = minf(free, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, middle - half, middle + half)))
	return free


func _line(from: String, to: String) -> PackedVector2Array:
	return game.autopilot._smooth(game.route_planner.compute_route(game.world.poi_position(from), game.world.poi_position(to)))


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
