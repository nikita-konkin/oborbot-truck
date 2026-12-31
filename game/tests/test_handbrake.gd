extends SceneTree
## Checks that a tap of Space latches the handbrake and a held Space brakes only while held.

var _failures := 0
var _truck: TruckController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_truck = TruckController.new()
	_truck.freeze = true
	root.add_child(_truck)
	await _wait()
	await _tap()
	_check(_truck.is_handbraking, "The handbrake does not stay on after Space is let go")
	_truck.clear_inputs()
	await _wait()
	_check(_truck.is_handbraking, "Opening a menu does not keep the handbrake on")
	await _tap()
	_check(not _truck.is_handbraking, "The second Space does not release the handbrake")
	await _hold()
	_check(not _truck.is_handbraking, "A held Space does not release the handbrake when let go")
	Input.action_press("handbrake")
	await _wait()
	_check(_truck.is_handbraking, "Holding Space does not brake")
	Input.action_release("handbrake")
	await _wait()
	await _tap()
	await _hold()
	_check(not _truck.is_handbraking, "Holding Space does not take over a latched handbrake")
	await _tap()
	_truck.set_test_controls(0.0, 0.0)
	_truck.clear_test_controls()
	await _wait()
	_check(not _truck.is_handbraking, "The handbrake does not come off when the autopilot takes the wheel")
	print("Handbrake failures ", _failures)
	quit(1 if _failures else 0)


func _tap() -> void:
	Input.action_press("handbrake")
	await _wait()
	Input.action_release("handbrake")
	await _wait()


func _hold() -> void:
	Input.action_press("handbrake")
	for i in 40:
		await physics_frame
	Input.action_release("handbrake")
	await _wait()


func _wait() -> void:
	for i in 3:
		await physics_frame


func _check(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		printerr(message)
