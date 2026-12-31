extends SceneTree
## Exercises loaded semi-trailers on level ground and through the dispatch desk.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor.add_child(shape)
	root.add_child(floor)
	Engine.time_scale = 8
	Engine.physics_ticks_per_second *= 8
	for model in ["trailer_curtain"] + Transport.TRAILERS:
		await _tow(model.trim_prefix("trailer_"))
	Engine.physics_ticks_per_second /= 8
	Engine.time_scale = 1
	floor.free()
	await _orders()
	print("Trailer failures ", failures)
	quit(1 if failures else 0)


func _tow(kind: String) -> void:
	var truck := TruckController.new()
	root.add_child(truck)
	truck.setup_vehicle(4)
	truck.teleport(Vector3(0, 0.12, 0), 0.0)
	truck.set_test_controls(0, 0, true)
	var trailer := TrailerController.new()
	root.add_child(trailer)
	trailer.fit(kind)
	_check(trailer._visual.scene_file_path.ends_with("trailer_%s.glb" % kind), kind + " loaded the wrong model")
	_check(trailer.has_kingpin() and trailer.wheel_count() == 6, kind + " lacks running gear")
	if "trailer_" + kind in Transport.LOADS:
		var cargo: Array = Transport.LOADS["trailer_" + kind]
		_check(trailer._visual.get_children().any(func(node): return node.scene_file_path.ends_with(cargo[0] + ".glb") and node.position == cargo[1]), kind + " lacks its load")
	_check(trailer.couple_to(truck), kind + " cannot couple")
	for i in 150:
		await physics_frame
	_check(trailer.get_kingpin_global_position().distance_to(truck.get_fifth_wheel_global_position()) < 0.05, kind + " missed fifth wheel")
	_check(trailer._wheels.all(func(w): return w.ray.is_colliding()) and trailer.measure_wheel_ground_gap() < 0.03, kind + " missed ground")
	var start := trailer.position
	truck.set_test_controls(1, 0, false)
	var aligned := true
	for i in 2400:
		await physics_frame
		aligned = aligned and trailer.basis.y.y > 0.95 and trailer.basis.z.dot(truck.basis.z) > 0.95
		if start.z - trailer.position.z >= 60:
			break
	_check(aligned and trailer.has_active_joint() and start.z - trailer.position.z >= 60, kind + " failed straight tow at " + str(trailer.position))
	trailer.uncouple()
	trailer.free()
	truck.free()


func _orders() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.economy.rubles = 90000
	game.truck.global_position = game.world.poi_position("sestroretsk_garage")
	game.dispatch_ui._select_vehicle(4)
	game.story.mission_stage = "IDLE"
	var career: CareerManager = game.career
	var offers := {}
	for i in 180:
		var job := career._generate_job("trailer")
		_check("trailer_" + job.get("trailer_kind", "") in Transport.TRAILERS, "Order lacks a known trailer")
		_check("?" not in job.title and job.title == CareerManager.FREIGHT[job.trailer_kind], "Cargo title is unreadable or mismatched")
		_check(job.trailer_kind != "container" or job.from_poi == "bronka", "Container did not start at port")
		offers[job.get("trailer_kind", "")] = job
	_check(offers.size() == 6, "Some trailers have no orders")
	for kind in offers:
		career.generated_contracts.assign([offers[kind]])
		_check(career.accept_contract(offers[kind].id), "Order refused")
		_check(game.trailer.kind == kind and game.trailer.is_coupled, "Order failed to equip " + kind)
		game._toggle_trailer()
		_check(game.save_progress("user://haul.json"), "Save failed")
		career.abandon_contract()
		_check(game.trailer.kind == "curtain", "Curtain did not return")
		_check(game.load_progress("user://haul.json") and game.trailer.kind == kind and not game.trailer.is_coupled, "Standing trailer lost")
		game._toggle_trailer()
		_check(game.trailer.kind == kind and game.trailer.is_coupled, "Hitch lost " + kind)
		career.abandon_contract()
	game.save_manager.save_game({"career": {"unlocked_vehicles": [0, 4]}, "vehicle_index": 4}, "user://legacy.json")
	game.trailer.fit("logs")
	_check(game.load_progress("user://legacy.json") and game.trailer.kind == "curtain", "Legacy save lost curtain")
	game.queue_free()
	await process_frame
