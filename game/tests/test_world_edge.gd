extends SceneTree
## Drives the truck past the map edge and checks the once-only medal,
## the exact Russian return hint, and that H brings it back to a road.

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	var world: WorldBuilder = game.world
	var truck: TruckController = game.truck
	_check(not game.achievements.is_unlocked("world_edge"), "Map-edge medal unlocks before reaching the edge")
	_check(not truck.has_fallen_off_map(), "Truck reports fallen off the map at spawn")
	await _not_on_ice_nor_tunnel(world, truck)
	await _off_map_unlocks_medal_and_waits(world, truck)
	await _h_returns_safely(world, truck)
	game.queue_free()
	await process_frame
	print("World edge failures ", failures)
	quit(1 if failures else 0)


func _not_on_ice_nor_tunnel(world: WorldBuilder, truck: TruckController) -> void:
	truck.teleport(Vector3(-4622.95, -8.5, 4285.57), 0.0)
	await physics_frame
	_check(not truck.has_fallen_off_map(), "Truck reports fallen off the map inside the tunnel")
	truck.teleport(Vector3(2050.0, 0.4, 5600.0), 0.0)
	await physics_frame
	_check(not truck.has_fallen_off_map(), "Truck reports fallen off the map on open ice")
	truck.teleport(world.spawn_pos, 0.0)
	await physics_frame
	_check(not truck.has_fallen_off_map(), "Truck reports fallen off the map on the spawn road")


func _off_map_unlocks_medal_and_waits(world: WorldBuilder, truck: TruckController) -> void:
	truck.teleport(Vector3(world.interior.position.x + 1.0, -9.0, -3295.0), 0.0)
	await physics_frame
	await physics_frame
	_check(truck.has_fallen_off_map(), "Truck beyond the edge did not register as fallen off the map")
	_check(game.achievements.is_unlocked("world_edge"), "Falling off the map edge did not unlock the medal")
	_check(game._off_map, "Off-map state was not armed")
	_check(game.hud.interaction_hint == "Нажмите H, чтобы венуться", "Off-map hint does not show the exact return text")


func _h_returns_safely(world: WorldBuilder, truck: TruckController) -> void:
	_check(truck.freeze, "The truck continues to fall while waiting for H")
	Input.action_press("tow_rescue")
	await physics_frame
	await physics_frame
	Input.action_release("tow_rescue")
	await physics_frame
	var here: Vector3 = truck.global_position
	_check(not truck.freeze and game.hud.interaction_hint.is_empty(), "Return left the truck frozen or the hint visible")
	_check(not game._off_map, "H did not clear the off-map state")
	_check(not truck.has_fallen_off_map(), "Truck still reports fallen off the map after H")
	_check(world.interior.has_point(Vector2(here.x, here.z)), "H did not return the truck inside the map")
	_check(world.distance_to_nearest_road(here) < 2.0, "H did not return the truck to a road")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
