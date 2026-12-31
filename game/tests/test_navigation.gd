extends SceneTree
## Проверяет клавиши карты и поездки после последней разгрузки.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var map: MapOverlay = game.map_overlay
	_check(MapOverlay.TOWNS.get("Арфа") == "arfa" and MapOverlay.TOWNS.get("Чёрная Речка") == "chernaya_rechka", "Northern settlements are missing from fast travel")
	game.story.from_save_dict({"campaign_version": 2, "current_mission_idx": 12, "mission_stage": "TO_LAKHTA"})
	game.cargo.clear_cargo(game.truck)
	game.career.owned_upgrades.append("autopilot")
	game._refresh_routes(true)
	await _press(KEY_TAB)
	var panel := map._view._legend_rect(map._view._map_rect())
	_click(map, map.layers.buttons(panel).all.get_center(), false)
	_check(not map.has_waypoint and not map.layers.enabled("races") and map.has_target, "Layer switch replaced a route")
	game.save_progress()
	map.layers.toggle("all")
	game.load_progress()
	_check(not map.layers.enabled("hazards") and not map.layers.enabled("places"), "Hidden map layers did not survive load")
	await _press(KEY_F)
	_check(map.travelling, "The mayor's invitation blocks travel without an order")
	map.travel_requested.emit("Песочный")
	_check(not map.is_open() and game.story.active_target_poi() == "kpp_lakhta" and not game.story.choice_due(), "Travel skipped the gate or failed to close the map")
	map.set_open(true)
	map.set_waypoint(game.world.poi_position("gorskaya_azs"))
	await _press(KEY_0)
	_check(game.autopilot.engaged and not map.is_open(), "The map swallowed the autopilot key")
	game.autopilot.release()
	map.set_open(false)
	await _press(KEY_KP_0)
	_check(game.autopilot.engaged, "Numpad zero ignored the route")
	game.autopilot.release()
	map.clear_waypoint()
	var reef: Vector3 = game.world.poi_position("crystal_island")
	game.relocate_truck(game.world.above_ground(reef, 0.4), -PI / 2)
	await _press(KEY_0)
	for frame in 240:
		await physics_frame
	_check(game.autopilot.engaged and game.truck.global_position.x > reef.x + 10, "The pilot cannot leave the last unloading point")
	game.autopilot.release()
	game.career.owned_upgrades.clear()
	map.set_open(true)
	await _press(KEY_T)
	_check(not map.test_teleport_mode, "Teleport available before entering the code")
	map.test_teleport_mode = false
	game._toggle_service()
	await _press(KEY_T)
	var origin: Vector3 = game.truck.global_position
	map.teleport_requested.emit(Vector3(game.world.interior.end.x + 1, 0, 0))
	_check(map.is_open() and origin == game.truck.global_position, "Test teleport crossed the map boundary")
	map.teleport_requested.emit(Vector3(2821.0, 0.0, 3452.0))
	_check(map.is_open() and origin == game.truck.global_position, "Test teleport entered the closed city")
	var goal: Vector3 = game.world.poi_position("bronka")
	var point := map._view._world_to_screen(goal.x, goal.z, map._view._map_rect())
	_click(map, point, true)
	_check(map.has_waypoint and map.is_open(), "Shift-click did not keep the waypoint")
	_click(map, point, false)
	_check(not map.is_open() and game.truck.global_position.distance_to(goal) < 80, "Test teleport failed without the upgrade")
	map.set_open(true)
	await _press(KEY_F)
	_check(not map.travelling, "Test teleport unlocked paid travel")
	map.set_open(false)
	game._sync_modal_state()
	game.story.from_save_dict({"campaign_version": 2, "current_mission_idx": 10, "mission_stage": "IDLE"})
	game.truck.setup_vehicle(1)
	var workshop: Vector3 = game.world.nearest_road_point(game.world.poi_position("pesochny"))
	game.relocate_truck(workshop + Vector3.UP * 0.6, 0)
	game.story.start_next_mission(game.truck.global_position, game.world)
	game.truck.set_test_controls(1, 0)
	for frame in 180:
		await physics_frame
	_check(game.cargo.is_loaded() and game.truck.global_position.distance_to(workshop) > 5, "The loaded Reys-E cannot leave the Pesochny workshop")
	await _check_cab_navigation(game.truck, game.hud, map)
	print("Navigation failures ", failures)
	quit(int(failures > 0))


func _check_cab_navigation(truck: TruckController, hud: HudController, map: MapOverlay) -> void:
	for model in [6, 16, 19]:
		truck.setup_vehicle(model)
		var display := truck._instruments.navigation_display
		_check(display != null and display.material_override is StandardMaterial3D, truck.vehicle_name + " missing navigation")
		if display == null or display.material_override == null:
			continue
		var surface := display.get_node("Navigation") as SubViewport
		var glass := display.mesh as QuadMesh
		_check(absf(surface.size.aspect() - glass.size.aspect()) < 0.01, truck.vehicle_name + " stretched map")
		_check(display.material_override.albedo_texture == surface.get_texture(), "Tablet is disconnected from its viewport")
		_check_signal(truck, hud, map, surface.get_child(0))
		truck.setup_vehicle(11)
		await process_frame
		_check(not is_instance_valid(surface) and truck._instruments.navigation_display == null, "Map leaked into the StreetScooter")


func _check_signal(truck: TruckController, hud: HudController, map: MapOverlay, nav: HudController.CabNavigation) -> void:
	truck.camera_mode = 1
	hud.vr_visor_enabled = false
	_check(nav.hud.map_overlay == map and nav._status().is_empty(), "Visor disabled the dashboard map")
	hud.gnss_outage = true
	_check(not nav._status().is_empty(), "Dashboard bypassed the GNSS outage")
	hud.gnss_outage = false
	hud.rf_jammed = true
	_check(not nav._status().is_empty(), "Dashboard bypassed RF jamming")
	hud.rf_jammed = false
	truck.oborbot.is_powered = false
	_check(not nav._status().is_empty(), "Dashboard tracked position without power")
	truck.oborbot.is_powered = true
	_check(nav._status().is_empty(), "Dashboard did not regain signal")


func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.keycode = code
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await process_frame
		await physics_frame
		await physics_frame


func _click(map: MapOverlay, point: Vector2, shift: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.shift_pressed = shift
	click.position = point
	map._view._gui_input(click)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
