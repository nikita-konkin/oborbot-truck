extends SceneTree

const MAIN := preload("res://scenes/main.tscn")

var _failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	var game := MAIN.instantiate()
	root.add_child(game)
	await process_frame
	var gate: Vector3 = game.world.poi_position("kronstadt") + Vector3(-32.0, 0.0, -32.0)
	gate.y = game.world.sample_height(gate.x, gate.z) + 0.4
	game._route_to_depot("kronstadt")
	_check(game.map_overlay.has_waypoint and game.map_overlay.waypoint_pos.distance_to(gate) < 1.0, "Workshop route misses its service area")
	game.relocate_truck(gate, 0.0)
	game.truck.speed_kmh = 8.0
	_check(game._interaction().get("kind") == "stop", "Moving truck can enter the shop")
	game.truck.speed_kmh = 0.0
	_check(String(game._interaction_hint()).contains("Нажмите E"), "Service area has no interaction hint")
	_check(game.dispatch_ui.depot().is_empty(), "Service area grants fleet storage")
	game._try_interact()
	var workshop: Node = game.workshop
	_check(workshop != null, "E misses the Kronstadt workshop")
	if workshop != null:
		game.career.hull_health_pct = 63.0
		game.career.tire_health_pct = 79.0
		game.economy.rubles = 12345.0
		var cost: int = game.career.repair_cost()
		workshop._preview(0)
		workshop._repair_button.pressed.emit()
		_check(game.career.hull_health_pct == 100.0 and game.career.tire_health_pct == 100.0 and game.economy.rubles == 12345.0 - cost, "Repair lost its price or did not restore the truck")
		workshop._select("body")
		workshop._preview(1)
		workshop._order.pressed.emit()
		_check(game.career.fitted().get("body", 0) == 1, "Tuning purchase was not fitted")
		workshop.close()
	_check(game.world.road_clearance_info(gate.x, gate.z).edge_dist > 9.0, "The service area overlaps the road")
	_check(game.world.get_node_or_null("Hub_kronstadt/ServicePad") != null, "Workshop has no marked service area")
	game.queue_free()
	await process_frame
	print("Kronstadt workshop failures ", _failures)
	quit(1 if _failures else 0)


func _check(passed: bool, failure: String) -> void:
	if not passed:
		_failures += 1
		printerr(failure)
