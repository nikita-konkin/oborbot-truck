extends SceneTree
## Exercises map travel with real orders and the player's purchased equipment.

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
	game.story.mission_stage = "IDLE"
	game.story.active_mission = {}
	game.cargo.clear_cargo(game.truck)
	var origin: Vector3 = game.truck.global_position
	var map: MapOverlay = game.map_overlay
	map.set_open(true)
	game._sync_modal_state()
	game._debug_fleet_unlocked = true
	map.toggle_travel()
	map.travel_requested.emit("Зеленогорск")
	_check(not map.travelling and origin == game.truck.global_position, "Travel worked without the autopilot")
	game._debug_fleet_unlocked = false
	game.economy.rubles = 30000
	_check(game.career.buy_upgrade("autopilot", game.economy), "Autopilot purchase failed")
	var saved: Dictionary = game.career.to_save_dict()
	game.career.owned_upgrades.clear()
	game.career.from_save_dict(saved)
	map.toggle_travel()
	_check(map.travelling, "Saving the purchased autopilot did not preserve travel")
	_check(game.career.accept_contract("c_zelenogorsk"), "Test pickup could not be accepted")
	map.travel_requested.emit("Петергоф")
	_check(origin == game.truck.global_position, "Travel skipped an accepted pickup")
	game.career.contract_stage = "DELIVERY"
	map.travel_requested.emit("Петергоф")
	_check(origin == game.truck.global_position, "Travel skipped delivery")
	game.career.abandon_contract()
	for stage in ["TO_PICKUP", "LOADED", "SIGNAL"]:
		game.story.mission_stage = stage
		map.set_open(true)
		map.toggle_travel()
		_check(not map.travelling, "Travel skipped a story order at " + stage)
	game.story.mission_stage = "IDLE"
	game.races.phase = "drive"
	map.toggle_travel()
	_check(not map.travelling, "Travel interrupted a race")
	game.races.phase = ""
	game.cargo.set_cargo("boxes", 450.0, game.truck)
	map.toggle_travel()
	_check(not map.travelling, "Travel moved loaded cargo")
	game.cargo.clear_cargo(game.truck)
	map.toggle_travel()
	_check(map.travelling, "Travel stayed locked after unloading")
	for destination in ["ice_ramp_sestroretsk", "АЗС №14", "ГСК «У Деда»", "КПП Лахта", "Мыс Риф", "Мегалополис"]:
		map.travel_requested.emit(destination)
		_check(origin == game.truck.global_position, "Travel accepted " + destination)
	_check(MapOverlay.TOWNS.size() == 9, "Settlement list is incomplete")
	for town: String in MapOverlay.TOWNS:
		map.set_open(true)
		game._sync_modal_state()
		map.toggle_travel()
		map.travel_requested.emit(town)
		var spot: Vector3 = game.truck.global_position
		var hub: Vector3 = game.world.poi_position(MapOverlay.TOWNS[town])
		_check(spot.distance_to(game.world.above_ground(hub, 0.4)) < 40 and not map.is_open(), "Travel missed " + town)
		_check(game.world.road_clearance_info(spot.x, spot.z).edge_dist < 0 and not game.world.is_city(spot), "Unsafe landing in " + town)
		_check(not map.travelling and game.truck.controls_enabled, "Map stayed in travel mode")
	map.set_open(true)
	_check(not map.travelling, "Reopening the map retained travel mode")
	game.queue_free()
	await process_frame
	quit(int(failures > 0))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
