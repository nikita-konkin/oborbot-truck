extends SceneTree

func _init() -> void:
	var failures := []
	for case in [
		[65.0, 65.0, 500, 0],
		[65.1, 65.0, 500, 250],
		[200, 65, 500, 250],
		[70, 65, 100, 100],
		[70, 65, 0, 0],
		[80, 80, 500, 0],
		[85, 80, 500, 250],
	]:
		var dps := DpsPatrol.new()
		dps.economy = EconomyState.new()
		dps.economy.rubles = case[2]
		dps.speed_limit_kmh = case[1]
		var paid := dps.camera_fine(case[0])
		if [paid, dps.economy.rubles, dps.ticket_count] != [case[3], float(case[2] - case[3]), 0]:
			failures.append(case)
		dps.free()
	print("Camera fine failures ", failures)
	quit(0 if failures.is_empty() else 1)
