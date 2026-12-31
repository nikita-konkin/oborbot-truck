extends SceneTree
## Проверяет в основной сцене, что разбитый корпус снижает тягу машины.

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	_half_broken_hull_keeps_full_pull()
	_deeper_damage_costs_more_pull()
	_destroyed_hull_still_moves_the_truck()
	await _wreck_gathers_speed_slower()
	await _repair_returns_the_pull()
	game.queue_free()
	await process_frame
	print("Hull pull failures ", failures)
	quit(1 if failures else 0)


func _half_broken_hull_keeps_full_pull() -> void:
	_check(_pull(50.0) == 1.0, "Hull at half health already lost pull")


func _deeper_damage_costs_more_pull() -> void:
	_check(_pull(13.0) < _pull(37.0), "Deeper hull damage did not cost more pull")


func _destroyed_hull_still_moves_the_truck() -> void:
	_check(_pull(0.0) >= 0.5, "Destroyed hull leaves the truck unable to reach a workshop")


func _wreck_gathers_speed_slower() -> void:
	var healthy := await _speed_after_start(100.0)
	var wrecked := await _speed_after_start(7.0)
	print("Speed after start: healthy %.1f, wrecked %.1f km/h" % [healthy, wrecked])
	_check(wrecked < healthy * 0.9 and wrecked > 3.0, "Wrecked truck did not gather speed slower")


func _repair_returns_the_pull() -> void:
	game.career.hull_health_pct = 11.0
	await physics_frame
	game.career.hull_health_pct = 100.0
	await physics_frame
	await physics_frame
	_check(game.truck.pull_modifier == 1.0, "Repair did not return the pull")


func _pull(hull: float) -> float:
	var career := CareerManager.new()
	career.hull_health_pct = hull
	var pull: float = career.hull_pull()
	career.free()
	return pull


func _speed_after_start(hull: float) -> float:
	game.career.hull_health_pct = hull
	game.relocate_truck(game.world.spawn_pos, 0.0)
	for i in 30:
		await physics_frame
	game.truck.set_test_controls(1.0, 0.0)
	for i in 120:
		await physics_frame
	game.truck.clear_test_controls()
	return game.truck.speed_kmh


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
