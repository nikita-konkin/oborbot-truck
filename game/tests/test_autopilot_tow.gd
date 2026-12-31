extends SceneTree
## Проверяет, что за полуприцеп Оборбот берётся только со стажем, стаж переживает сохранение, а фура в его руках не складывается.

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	seed(37)
	_learns_once()
	_keeps_the_mileage_in_a_save()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	game.career.owned_upgrades.append("autopilot")
	game.economy.tokens_pct = 95.0
	game.economy.fuel_pct = 95.0
	game.relocate_truck(game.world.nearest_road_point(game.world.poi_position("gorskaya_azs")) + Vector3.UP * 0.6, 0.0)
	game.map_overlay.set_waypoint(game.world.poi_position("sestroretsk_garage"))
	await _wait(60)
	game._toggle_autopilot()
	await _wait(600)
	_check(game.career.oborbot_km > 0.03, "Oborbot gains no mileage at the wheel")
	game.autopilot.release()
	game.truck.setup_vehicle(4)
	await _wait(30)
	game.relocate_truck(game.truck.global_position, game.truck.rotation.y)
	await _wait(60)
	game._toggle_autopilot()
	_check(game.truck.trailer_coupled and not game.autopilot.engaged, "Novice Oborbot does not refuse a semi-trailer")
	game.career.oborbot_km = 21.0
	var from: Vector3 = game.truck.global_position
	game._toggle_autopilot()
	var worst := 0.0
	for i in 2400:
		await physics_frame
		worst = maxf(worst, absf(game.autopilot._fold()))
	_check(game.autopilot.engaged and from.distance_to(game.truck.global_position) > 150.0, "Skilled Oborbot does not pull a semi-trailer")
	_check(worst < 0.9, "Semi-trailer folds up behind Oborbot, %.2f" % worst)
	game.autopilot._idle = 100.0
	await _wait(200)
	_check(absf(game.autopilot._fold()) < 0.9, "Semi-trailer folds up when Oborbot backs out")
	print("Autopilot tow failures %d, fold %.2f, went %.0f m" % [failures, worst, from.distance_to(game.truck.global_position)])
	quit(1 if failures else 0)


func _learns_once() -> void:
	var career := CareerManager.new()
	var news := [0]
	career.oborbot_learned.connect(func() -> void: news[0] += 1)
	for i in 30:
		career.log_oborbot_km(1.3)
	_check(news[0] == 1 and career.can_oborbot_tow(), "Oborbot does not learn to tow exactly once")
	career.free()


func _keeps_the_mileage_in_a_save() -> void:
	var career := CareerManager.new()
	career.log_oborbot_km(7.25)
	var restored := CareerManager.new()
	restored.from_save_dict(career.to_save_dict())
	_check(is_equal_approx(restored.oborbot_km, 7.25), "Mileage of Oborbot is lost in a save")
	career.free()
	restored.free()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
