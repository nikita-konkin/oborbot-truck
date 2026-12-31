extends SceneTree
## Проверяет, что пост ДПС штрафует спящего Миху за рулём Оборбота, а Оборбот успевает его разбудить.

var failures := 0
var game: Node
var fines: Array[int] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	seed(53)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	game.career.owned_upgrades.append("autopilot")
	game.dps.sleeper_ticket.connect(func(_post: String, fine: int) -> void: fines.append(fine))
	await _pass(false)
	_check(fines.is_empty(), "Mikha is fined although he is not asleep")
	await _pass(true)
	_check("Нажмите Q" in game._interaction_hint(), "Nobody tells how to wake Mikha up before the post")
	var purse: float = game.economy.rubles
	await _wait(900)
	_check(fines.size() == 1 and game.economy.rubles == purse - fines[0], "Sleeping Mikha is not fined at the post")
	_check(not game.passenger.asleep(), "Mikha sleeps through the siren")
	print("DPS patrol failures %d, fines %s" % [failures, fines])
	quit(1 if failures else 0)


# Sets the truck on the dam before the post, where Oborbot can still warn Mikha.
func _pass(asleep: bool) -> void:
	game.autopilot.release()
	game.dps._cooldown = 0.0
	game.economy.tokens_pct = 93.0
	game.economy.fuel_pct = 93.0
	var post: Vector3 = game.world.poi_position("dam_dps_post")
	var goal: Vector3 = game.world.poi_position("gorskaya_dam_entry")
	var route: PackedVector2Array = game.autopilot._smooth(game.route_planner.compute_route(game.world.poi_position("kronstadt"), goal))
	var at := 0
	while route[at].distance_to(Vector2(post.x, post.z)) > 215.0:
		at += 1
	var way := route[at + 3] - route[at]
	game.relocate_truck(game.world.nearest_road_point(Vector3(route[at].x, 0.0, route[at].y)) + Vector3.UP * 0.6, game._yaw_toward(Vector3(way.x, 0.0, way.y)))
	await _wait(30)
	game.map_overlay.set_waypoint(goal)
	game._toggle_autopilot()
	if asleep:
		game.passenger.ride(99.0, 1.0, false)
	await _wait(20 if asleep else 900)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
