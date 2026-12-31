extends SceneTree
## Drives the race lifecycle in the built world and probes the truck clearance.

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
	await physics_frame
	await physics_frame
	game.story.mission_stage = "IDLE"
	game.cargo.clear_cargo(game.truck)
	game.truck.speed_kmh = 0
	_openings(game)
	_radio(game)
	for course in game.races.courses:
		if course.key == "zsd":
			game.landmarks.set_zsd_gates_open(true)
			await physics_frame
			_check(course.pose(2200).origin.y >= game.landmarks.get_zsd_viaduct_deck_y() - 0.1, "ZSD rivals drive under the bridge")
		_clear(game, course)
	for track in game.races.courses:
		game.relocate_truck(track.pose(0).origin + Vector3.UP * 0.4, track.pose(0).basis.get_euler().y)
		_check(game._interaction().get("kind") == "race", track.key + " cannot be reached from its map mark")
	var funds: float = game.economy.rubles
	var track = game.races.courses[0]
	game.relocate_truck(track.pose(0).origin + Vector3.UP * 0.4, track.pose(0).basis.get_euler().y)
	game._try_interact()
	var pull: float = game.truck.pull_modifier
	game.truck.pull_modifier *= 0.8
	game.races.start()
	_check(game.races.heat.player == game.truck.figures(false), "Heat reused the invitation after detuning")
	game.truck.pull_modifier = pull
	_check(game.economy.rubles == funds - track.fee, "Fee not taken")
	var courier: Node3D = game.world.couriers[0].get_parent()
	var home := courier.global_transform
	courier.global_position = game.truck.global_position
	await physics_frame
	_check(game.economy.rubles == funds - track.fee, "A courier fined the player on the closed course")
	_check(not courier.visible and not courier.can_process(), "Courier entered the closed course")
	courier.global_transform = home
	await physics_frame
	_check(not game.truck.controls_enabled and not game.dps.can_process(), "Countdown left controls or police active")
	game.races.heat.countdown = 0.01
	game.truck.set_test_controls(1, 0)
	for frame in 140:
		await physics_frame
	game.truck.clear_test_controls()
	_check(game.races.heat.progress > 3 and game.truck.speed_kmh > 5, "Start held the player after countdown")
	_check(game.races.grid.trucks[0].global_position.distance_to(track.pose(25).origin) > 2, "Rivals did not drive away")
	game.truck.request_reset()
	_check(game.races.heat.elapsed >= 8 and game.truck.global_position.distance_to(track.pose(0).origin) < 2, "Reset missed the gate or time penalty")
	game.truck.speed_kmh = 0
	_check(game.save_progress("user://race.json"), "Race save failed")
	_check(game.load_progress("user://race.json"), "Race load failed")
	_check(courier.visible and courier.can_process(), "Loading an interrupted race left deliveries paused")
	_check(game.races.phase == "" and game.economy.rubles == funds, "Race entry not refunded")
	_check(game.truck.global_position.distance_to(track.pose(0).origin) < 2, "Did not return to start")
	game.races.offer(track)
	game.races.start()
	game.races.heat.advance(3.0, track.pose(0).origin, Vector3.ZERO)
	for metre in range(0, ceili(track.length()) + 3, 3):
		var pose: Transform3D = track.pose(metre)
		game.races.heat.advance(0.1, pose.origin, -pose.basis.z * 30)
	game.races.finish()
	var sealed: Array = game.races.cases.contents.duplicate()
	_check(game.load_progress(), "Winning autosave missing")
	_check(game.races.phase == "cases" and game.races.cases.contents == sealed, "Pending cases changed on reload")
	game.races.pick(sealed.find("truck"))
	_check(game.load_progress() and game.races.phase == "", "Claim reopened after loading")
	_check(game.races.best.has(track.key), "Best time not saved")
	var car: Dictionary = game.career.vehicles["1"]
	_check(game._yard.parked.has("1"), "Prize not parked")
	game.relocate_truck(game.world.poi_position(car.depot), 0.0)
	game.truck.speed_kmh = 0
	game.dispatch_ui._drive("1")
	_check(game.truck.current_vehicle_index == car.model, "Prize could not be driven from depot")
	game.races.restore({})
	_check(game.races.best.is_empty() and game.races.cases.history.is_empty(), "Old save retained race history")
	game.queue_free()
	await process_frame
	quit(int(failures > 0))

func _openings(game: Node) -> void:
	var races = game.races
	game.story.current_mission_idx = 0
	races.restore({})
	_check(game.map_overlay.starts.keys() == [races.courses[1].spec.title], "Town is not the only initial mark")
	_check(races.grid.arches.size() == 1 and races.nearby(races.courses[0].pose(0).origin).is_empty(), "Locked course offered a start")
	races.restore({"races": {"cases": {"history": {"reef": ["part"]}, "pending": "port", "contents": ["money", "truck", "part"]}}})
	_check(races.starts.size() == 3 and races.phase == "cases", "Won or pending course lost before its mission")
	game.story.current_mission_idx = 3
	races.restore({})
	_check(races.openings == ["summary"], "Legacy save stacked the announcements")
	var count: int = races.starts.size()
	_check(count == 5, "Three deliveries did not open five starts")
	game.story.current_mission_idx = 0
	races.restore({})
	var schedule := [["loop"], ["wall", "trail"], ["dam"], ["park", "east"], ["ice"], ["forest", "pines"], ["port"], ["shift"], ["reef"], ["zsd", "north"]]
	for progress in range(1, 11):
		races.openings.clear()
		game.story.current_mission_idx = progress
		races.refresh()
		_check(races.openings == schedule[progress - 1], "Wrong opening order after %d" % progress)
		count = races.starts.size()
	_check(count == races.courses.size() and game.map_overlay.starts.size() == count, "Finale left a course closed")
	var frames := {}
	for arch in races.grid.arches:
		var frame := arch.get_node_or_null("Gantry") as MeshInstance3D
		if frame != null:
			frames[frame.mesh] = true
	_check(frames.size() == 3, "Missing a starting gantry style")
	_check(races.grid.fires.size() == count * 2, "Starting barrels disappeared or duplicated on load")
	var track = races.courses[0]
	races.nearby(track.pose(0).origin)
	_check(not game.map_overlay.fresh.has(track.spec.title), "Visited start kept pulsing")
	var payload := {}
	races.snapshot(payload)
	races.restore(payload)
	_check(not game.map_overlay.fresh.has(track.spec.title), "Visited flag came back on load")

func _radio(game: Node) -> void:
	var races = game.races
	races.restore({})
	game.audio._voice_queue.clear()
	game.audio._voice_gap_ttl = 0
	game.hud._notice_ttl = 0
	game.hud._quote_ttl = 0
	game.hud.journal.clear()
	game.map_overlay.set_open(true)
	races.broadcast(15)
	_check(game.hud.journal.entries.is_empty(), "Map did not hold the summary")
	game.map_overlay.set_open(false)
	game.audio._voice_gap_ttl = 1
	races.broadcast(15)
	_check(game.hud.journal.entries.is_empty(), "Delivery talk was interrupted")
	game.audio._voice_gap_ttl = 0
	races.phase = "drive"
	races.broadcast(15)
	_check(game.hud.journal.entries.is_empty(), "Radio interrupted a race")
	races.phase = ""
	game.rivals.trigger_sos(1)
	game.hud._notice_ttl = 0
	game.audio._voice_queue.clear()
	races.broadcast(15)
	_check(races.openings == ["summary"], "SOS did not hold the summary")
	game.rivals.recover(game.rivals.stranded_id())
	game.hud.journal.clear()
	races.broadcast(15)
	races.broadcast(15)
	_check(game.hud.journal.entries.size() == 1 and races.openings.is_empty(), "Legacy summary missing or duplicated")
	game.hud._notice_ttl = 0
	races.openings.append("park")
	races.broadcast(15)
	var line: String = game.hud.journal.entries[-1].text
	_check("Петергоф" in line and "300" in line and "2600" in line and "сам" in line, "Organiser omitted his entry or terms")
	game.hud._notice_ttl = 0
	races.broadcast(15)
	_check(game.hud.journal.entries[-1].who == "Лида", "Crew did not respond")
	game.story.stream_mode = true
	game.story.add_reputation("karpyza", -30)
	races.openings.append("ice")
	races.broadcast(15)
	_check("Условия для всех одни" in game.hud.journal.entries[-1].text, "Bad reputation had no effect in stream mode")
	game.hud._notice_ttl = 0
	races.results.append(["town", 2])
	races.broadcast(15)
	_check("2" in game.hud.journal.entries[-1].text, "Lost heat went unreported")
	game.story.add_reputation("karpyza", 30)
	game.story.stream_mode = false

func _clear(game: Node, course: RefCounted) -> void:
	var space := root.world_3d.direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.4, 4)
	query.shape = box
	var blocked := 0
	for metre in range(0, ceili(course.length()), 4):
		var pose: Transform3D = course.pose(metre)
		query.transform = pose.translated(Vector3.UP * 1.85)
		var hits := space.intersect_shape(query, 1)
		for side in [-1.5, 1.5]:
			var rival: Transform3D = course.pose(metre, side)
			query.transform = rival.translated(Vector3.UP * 1.85)
			if not space.intersect_shape(query, 1).is_empty() or game.world.banks.heap(rival.origin).y > 0.1:
				if blocked < 10:
					printerr("%s blocked rival %d %s" % [course.key, metre, rival.origin])
				blocked += 1
		if course.key == "zsd":
			var ray := PhysicsRayQueryParameters3D.create(pose.origin + Vector3.UP * 0.6, pose.origin + Vector3.DOWN * 0.6, 1)
			if space.intersect_ray(ray).is_empty():
				if blocked < 10:
					printerr("No deck at ", metre, pose.origin)
				blocked += 1
		if not hits.is_empty() or game.world.banks.heap(pose.origin).y > 0.1:
			if blocked < 10:
				printerr("%s blocked %d %s %s" % [course.key, metre, pose.origin, hits[0].collider.get_path() if not hits.is_empty() else "bank"])
			blocked += 1
	_check(blocked == 0, "%s has %d blocked sections" % [course.key, blocked])
