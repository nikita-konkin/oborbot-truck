extends SceneTree
## Проверяет на ходу, что глубокий снег заметно тормозит, но не запирает машину навсегда.

const FRAMES := 720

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
	for i in 5:
		await physics_frame
	var deep := await _drive(1.0, false)
	var low := await _drive(1.0, true)
	var shallow := await _drive(0.3, false)
	print("Metres in %d frames: deep %.1f, low gear %.1f, shallow %.1f" % [FRAMES, deep, low, shallow])
	_check(deep > 6.0, "Truck cannot leave a deep drift")
	_check(low > deep, "Low gear does not help in a deep drift")
	_check(shallow > deep * 1.3, "Deep snow is no slower than shallow snow")
	print("Drift escape failures ", failures)
	quit(1 if failures else 0)


func _drive(depth: float, low: bool) -> float:
	var world: WorldBuilder = game.world
	var spot := Vector3.ZERO
	for i in world.snowdrift_centers.size():
		var c := world.snowdrift_centers[i]
		if world.sample_height(c.x, c.z) > 0.6:
			spot = c
			world.snowdrift_radii[i] = 60.0
			world.snowdrift_depths[i] = depth
			break
	game.relocate_truck(Vector3(spot.x, world.sample_height(spot.x, spot.z) + 0.5, spot.z), 0.0)
	game.truck.low_gear = low
	for i in 60:
		await physics_frame
	var from: Vector3 = game.truck.global_position
	Input.action_press("throttle")
	for i in FRAMES:
		await physics_frame
	Input.action_release("throttle")
	return from.distance_to(game.truck.global_position)


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)
