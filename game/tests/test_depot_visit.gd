extends SceneTree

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
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var ui = game.dispatch_ui
	var truck = game.truck
	var career = game.career
	game.economy.rubles = 90000
	ui.set_open(true)
	ui._select_tab(1)
	truck.global_position = Vector3(12345, 0, 12345)
	ui.depot_requested.emit("gsk_u_deda")
	_check(game.map_overlay.has_waypoint and game.map_overlay.waypoint_pos == game.world.poi_position("gsk_u_deda"), "Workshop route missing")
	ui.set_open(true)
	ui._select_vehicle(4)
	_check(truck.current_vehicle_index == 0 and game.economy.rubles == 90000, "Remote purchase accepted")
	truck.global_position = game.world.poi_position("sestroretsk_garage")
	game.economy.fuel_pct = 37
	ui._select_vehicle(4)
	_check(truck.has_fifth_wheel() and truck.trailer_coupled, "Tractor missing")
	var first: String = career.active_id
	game.economy.fuel_pct = 61
	ui._select_vehicle(4)
	var second: String = career.active_id
	_check(first != second and career.vehicles.size() == 3, "Duplicate lost")
	ui._drive(first)
	_check(game.economy.fuel_pct == 61, "Fuel not restored")
	_check(game.save_progress("user://depot.json"), "Save failed")
	ui._drive("0")
	_check(game.economy.fuel_pct == 37, "Starter lost fuel")
	_check(game.load_progress("user://depot.json") and career.active_id == first, "Active duplicate lost")
	truck.global_position = game.world.poi_position("gsk_u_deda")
	ui._drive(second)
	_check(career.active_id == first, "Remote pickup accepted")
	truck.global_position = game.world.poi_position("sestroretsk_garage")
	ui._drive("0")
	game.story.mission_stage = "IDLE"
	var job: Dictionary = career._generate_job("trailer")
	career.generated_contracts.assign([job])
	ui._accept(job.id)
	_check(career.active_contract.is_empty(), "Heavy freight accepted without tractor")
	ui._drive(first)
	ui._accept(job.id)
	_check(career.active_requires_trailer(), "Coupled tractor rejected")
	ui._drive("0")
	_check(career.active_id == first, "Trailer job lost its tractor")
	career.abandon_contract()
	ui._sell(second)
	_check(career.vehicles.has(second), "Sale lacked confirmation")
	ui._sell(second)
	_check(not career.vehicles.has(second), "Sale failed")
	var legacy := {"unlocked_vehicles": [0, 4], "hull_health_pct": 65.0, "tire_health_pct": 54.0, "part_stock": {"4": {"paint": [2]}}, "equipment": {"4": {"paint": 2}}}
	game.save_manager.save_game({"career": legacy, "vehicle_index": 4}, "user://legacy.json")
	_check(game.load_progress("user://legacy.json") and truck.current_vehicle_index == 4 and career.fitted().get("paint", {}).get("cab", {}).get("color") == "097a78", "Legacy tractor lost parts")
	_check(career.hull_health_pct == 65 and career.vehicles["0"].hull == 100, "Legacy wear duplicated")
	game.queue_free()
	await process_frame
	print("Depot failures ", failures)
	quit(1 if failures else 0)
