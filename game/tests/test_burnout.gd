extends SceneTree
## Проверяет, что газ и тормоз вместе жгут резину на месте.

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
	await _wait(120)
	var start: Vector3 = game.truck.global_position
	var spin: float = _rear().spin
	var marks: int = game.wheel_effects.stamped_track_count()
	Input.action_press("throttle")
	Input.action_press("brake_reverse")
	await _wait(90)
	_check(game.truck.is_burning_out, "Both pedals did not start a burnout")
	_check(game.truck.global_position.distance_to(start) < 0.5, "Truck did not stay in place during the burnout")
	_check(absf(_rear().spin - spin) > 10.0, "Rear wheels did not spin during the burnout")
	_check(game.truck.throttle_load > 0.9, "Engine did not work hard during the burnout")
	_check(game.find_children("TyreSmoke*", "GPUParticles3D", true, false).any(func(smoke: GPUParticles3D) -> bool: return smoke.emitting), "Tyres did not smoke during the burnout")
	_check(game.wheel_effects.stamped_track_count() > marks, "Burnout did not leave marks")
	Input.action_release("brake_reverse")
	await _wait(150)
	_check(not game.truck.is_burning_out and game.truck.global_position.distance_to(start) > 1.0, "Letting the brake go did not launch the truck")
	game.truck.global_position = start + Vector3.UP * 6.0
	game.truck.linear_velocity = -game.truck.global_basis.z * 15.0
	Input.action_press("brake_reverse")
	await _wait(3)
	_check(not game.truck.is_burning_out, "Both pedals did not spare the tyres of a moving truck")
	Input.action_release("brake_reverse")
	Input.action_release("throttle")
	print("Burnout failures ", failures)
	quit(1 if failures else 0)


func _rear() -> Object:
	for wheel in game.truck._wheels:
		if wheel.driven and not wheel.front:
			return wheel
	return null


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
