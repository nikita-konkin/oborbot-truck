extends SceneTree
## Проверяет подсказки в основной сцене с изолированными сохранениями.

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
	if not game.has_method("_interaction"):
		printerr("Missing contextual interaction")
		quit(1)
		return
	var truck = game.truck
	truck.freeze = true
	_braking(game)
	for site in ["sestroretsk_garage", "gsk_u_deda"]:
		truck.global_position = game.world.poi_position(site)
		truck.speed_kmh = 10
		_check(game._interaction().hint.contains("Остановитесь"), "No arrival cue")
		truck.speed_kmh = 0
		_check(game._interaction().hint.contains("Нажмите E"), "No workshop prompt")
	var station: Vector3 = game.world.poi_position("sestroretsk_azs")
	truck.global_position = station + Vector3.UP * game.world.sample_height(station.x, station.z)
	_check(game._interaction().hint.contains("заправить"), "Fuel prompt missing")
	truck.setup_vehicle(6)
	_check(game._interaction().hint.contains("зарядить"), "Charging prompt missing")
	game.economy.fuel_pct = 40
	game._try_interact()
	_check(game.economy.fuel_pct > 40, "Station action failed")
	truck.global_position = station + Vector3(21, 0, 0)
	_check(game._interaction().is_empty(), "Station prompt persisted outside range")
	for rover in game.world.get_rover_agents():
		if rover.rover_kind == "ryzhik":
			rover.is_stuck = true
		truck.global_position = rover.get_parent().global_position
		_check(game._interaction().get("rover") == rover, "Wrong rover target at %s, got %s" % [truck.global_position, game._interaction()])
		game._try_interact()
		_check(game._interaction().get("rover") != rover, "Rover cooldown ignored")
	game.rivals.trigger_sos(0)
	truck.global_position = game.rivals._active_sos.body.global_position
	_check(game._interaction().get("kind") == "sos", "SOS prompt missing")
	game._try_interact()
	_check(game._interaction().get("kind") != "sos", "Completed SOS still visible")
	truck.global_position = station + Vector3(0, 16, 30)
	truck.speed_kmh = 35
	_check(game._interaction_hint().contains("разгрузки"), "Automatic delivery cue missing")
	truck.global_position = Vector3(300, 15, 250)
	truck.setup_vehicle(4)
	game.trailer.uncouple()
	truck.speed_kmh = 0
	_check(game._interaction_hint().contains("Нажмите T"), "Trailer prompt missing")
	truck.speed_kmh = 15
	_check(game._interaction_hint().contains("12 км/ч"), "Trailer speed cue missing")
	game.dispatch_ui.set_open(true)
	_check(game._interaction_hint().is_empty(), "Prompt behind menu")
	game.dispatch_ui.set_open(false)
	_sos_stays_small_and_quiet(game)
	game.queue_free()
	await process_frame
	print("Interaction failures ", failures)
	quit(1 if failures else 0)


func _braking(game: Node) -> void:
	var rover: Node3D = game.world.couriers[0].get_parent()
	var start := rover.transform
	var car: TrafficManager.Vehicle = game.traffic.fleet()[0]
	rover.global_position = car.body.to_global(Vector3.FORWARD * 7)
	car.speed = 1.0
	for i in 3:
		game.traffic._physics_process(0.1)
	_check(car.speed == 0.0, "Traffic drove through the courier")
	var colleague: RivalEvents.RivalUnit = game.rivals.fleet()[0]
	rover.global_position = colleague.body.to_global(Vector3.FORWARD * 7)
	colleague.speed = 1.0
	game.rivals.step(0.1, false)
	_check(colleague.speed == 0.0, "Colleague drove through the courier")
	var goal: Vector3 = game.world.poi_position("gorskaya_azs")
	game.autopilot.engage(goal, false)
	rover.global_position = game.truck.to_global(Vector3.FORWARD * 7)
	game.truck.speed_kmh = 16
	game.autopilot.step(0.1, goal, false, false, false)
	_check(game.truck._input_throttle < 0, "Autopilot failed to brake for the courier")
	game.autopilot.release()
	rover.transform = start


func _sos_stays_small_and_quiet(game: Node) -> void:
	game.map_overlay.clear_waypoint()
	game.rivals.recover(game.rivals.stranded_id())
	var rubles: float = game.economy.rubles
	var tokens: float = game.economy.tokens_pct
	var repeated: Array[String] = []
	game.rivals.sos_announced.connect(func(id: String, _driver: String, _company: String, _pos: Vector3, _prompt: String) -> void: repeated.append(id))
	if game.audio != null:
		game.audio._voice_cooldowns.clear()
	game.rivals.trigger_sos(0)
	var line: Dictionary = game.hud._chat_messages.back() if not game.hud._chat_messages.is_empty() else {}
	game.rivals.trigger_sos(0)
	_check(not game.map_overlay.has_waypoint and game._waypoint_source == "none", "SOS put a waypoint on the map")
	_check(game.hud._notice_ttl <= 4.0 and not line.is_empty() and float(line.ttl) <= 4.0 and game.hud._notice_title.begins_with("SOS") and repeated == ["sharynin"], "SOS announcement repeats or lasts longer than four seconds")
	_check(game.rivals._units[0].ar_label.visibility_range_end <= 120.0, "SOS label reaches farther than 120 m")
	var view := HudController.HudView.new()
	view.hud = game.hud
	root.add_child(view)
	view.size = Vector2(1920, 1080)
	var alphas := [view.sos_world_alpha(401.0), view.sos_world_alpha(400.0), view.sos_world_alpha(30.0), view.sos_world_alpha(60.0), view.sos_world_alpha(0.0)]
	_check(alphas[0] == 0.0 and alphas[1] > 0.0 and alphas[2] > 0.0 and alphas[2] < alphas[3] and alphas[4] == 0.0, "SOS world marker does not hide past 400 m or fade inside 60 m")
	var pos: Vector3 = game.rivals.get_active_sos_info().pos
	game.truck.global_position = pos + Vector3(1000.0, 0.0, 0.0)
	var lines: Array[Dictionary] = view.telemetry_lines()
	var sos_lines := lines.filter(func(item: Dictionary) -> bool: return "SOS" in String(item.txt))
	_check(sos_lines.size() == 1 and not game.rivals.get_active_sos_info().is_empty(), "Far SOS lost its telemetry line or map marker")
	game.rivals._sos_elapsed = RivalEvents.SOS_LIFETIME_S + 1.0
	game.rivals.step(0.1, true)
	_check(game.rivals.stranded_id() == "" and game.hud._notice_title == "SOS СНЯТ" and is_equal_approx(game.economy.rubles, rubles) and is_equal_approx(game.economy.tokens_pct, tokens), "Expired SOS was not recovered without a penalty")
	_check(game._free_for_sos(), "SOS blocked while the driver is free")
	game._set_quiet(true)
	var quiet_block: bool = not game._free_for_sos()
	game._set_quiet(false)
	game.scam.ring()
	var scam_block: bool = not game._free_for_sos()
	game.scam.cancel()
	game.dispatch_ui.set_open(true)
	var menu_block: bool = not game._free_for_sos()
	game.dispatch_ui.set_open(false)
	var capture: bool = game._capture_mode
	game._capture_mode = true
	var photo_block: bool = not game._free_for_sos()
	game._capture_mode = capture
	_check(quiet_block and scam_block and menu_block and photo_block, "SOS is not deferred for quiet, scam, menu or photo mode")
	view.free()
