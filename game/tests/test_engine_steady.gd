extends SceneTree
## Checks that an engine at a constant speed neither loops audibly nor freezes on one note.

const SHORTEST_S := 11.0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var problems := PackedStringArray()
	var audio := AudioController.new()
	root.add_child(audio)
	for index in TruckController.VEHICLES.size():
		for layer in ["idle", "low", "mid", "high"]:
			var length := audio.get_vehicle_stream(index, layer).get_length()
			if length < SHORTEST_S:
				problems.append("Engine loop %s of vehicle %d is not long enough, only %.1f s" % [layer, index, length])
	for electric in [false, true]:
		var low := Vector2.INF
		var high := -Vector2.INF
		var jump := 0.0
		var previous := audio.compute_engine_sway(0.0, electric)
		for frame in 60 * 40:
			var sway := audio.compute_engine_sway(frame / 60.0, electric)
			low = low.min(sway)
			high = high.max(sway)
			jump = maxf(jump, absf(sway.x - previous.x))
			previous = sway
		var span := high.x - low.x
		if span < (0.004 if electric else 0.012) or span > 0.06:
			problems.append("Engine note does not sway naturally at a constant speed, span %.4f" % span)
		if jump > 0.002:
			problems.append("Engine note does not sway smoothly, jump %.4f" % jump)
	audio.free()
	for problem in problems:
		push_error(problem)
	quit(0 if problems.is_empty() else 1)
