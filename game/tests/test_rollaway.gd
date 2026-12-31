extends SceneTree

func _init() -> void:
	var alarm := preload("res://scripts/rollaway.gd").new()
	var events := []
	for second in 31:
		if alarm.step(1.0, Vector3.UP * second, 0.0, false):
			events.append(second)
	for metre in 6:
		if alarm.step(0.5, Vector3.RIGHT * metre, 2.0, false):
			events.append(31 + metre)
	alarm.step(31.0, Vector3.ZERO, 0.0, false)
	alarm.step(0.5, Vector3.RIGHT, 1.0, true)
	if alarm.step(0.5, Vector3.RIGHT * 2.0, 2.0, false):
		events.append("driver")
	alarm.step(0.1, Vector3.ZERO, 0.0, false)
	alarm.step(0.1, Vector3.ZERO, 0.0, false)
	if alarm.step(0.5, Vector3.LEFT * 0.59, 4.2, false):
		events.append("early")
	if alarm.step(0.02, Vector3.LEFT * 0.61, 4.0, false):
		events.append("slope")
	for i in 100:
		if alarm.step(0.5, Vector3.LEFT * (0.62 + i * 0.01), 0.072, false):
			events.append("duplicate")
	alarm.step(31.0, Vector3.ZERO, 0.0, false)
	if alarm.step(0.5, Vector3.RIGHT * 100.0, 0.0, false):
		events.append("teleport")
	alarm.step(31.0, Vector3.RIGHT * 100.0, 0.0, false)
	if alarm.step(0.5, Vector3.RIGHT * 99.0, 0.5, false):
		events.append("again")
	print("Rollaway ", events)
	quit(0 if events == [32, "slope", "again"] else 1)
