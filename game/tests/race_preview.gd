extends SceneTree
## Captures the actual night race panels and starting areas in an isolated profile.

var game: Node
var camera := Camera3D.new()

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.set_physics_process(false)
	game.story.mission_stage = "IDLE"
	game.cargo.clear_cargo(game.truck)
	game.truck.freeze = true
	game.truck.set_physics_process(false)
	game.hud.hide()
	root.add_child(camera)
	camera.far = 11000
	camera.fov = 54
	camera.make_current()
	game.world.update_time_of_day(1.4)
	var races = game.races
	for progress in [0, 3, 10]:
		game.story.current_mission_idx = progress
		races.restore({})
		game.map_overlay.set_open(true)
		await _frame("map_%d" % progress)
		game.map_overlay.set_open(false)
	for track in races.courses:
		if track.key in ["loop", "trail", "east", "pines", "shift", "north"]:
			var pose: Transform3D = track.pose(0)
			var approach: Transform3D = game.world.road_transform(pose.origin + pose.basis.z * 16, -pose.basis.z)
			game.relocate_truck(approach.origin + Vector3.UP * 0.08, approach.basis.get_euler().y)
			_view(pose, Vector3(-5, 4.7, 28), Vector3(1, 2.8, 0))
			await _frame("start_" + track.key)
	for track in races.courses:
		if track.key in ["town", "north", "ice"]:
			game.truck.freeze = true
			game.truck.speed_kmh = 0
			races.offer(track)
			if track.key != "ice":
				await _frame("offer_" + track.key)
			races.start()
			_drive(track, {"town": 426, "north": 2850, "ice": 3465}[track.key])
			await _frame("race_" + track.key)
			races.close()
	var ice = races.courses[4]
	game.truck.freeze = true
	game.truck.speed_kmh = 0
	races.offer(ice)
	races.start()
	races.heat.advance(3, ice.pose(0).origin, Vector3.ZERO)
	for metre in range(0, ceili(ice.length()) + 3, 3):
		var spot: Transform3D = ice.pose(metre)
		races.heat.advance(0.1, spot.origin, -spot.basis.z * 30)
	races.finish()
	races.panel.queue_redraw()
	await _frame("results")
	races.phase = "cases"
	races.panel.queue_redraw()
	await _frame("sealed")
	races.pick(races.cases.contents.find("truck"))
	await _frame("opened")
	game.queue_free()
	await process_frame
	quit()

func _drive(course: RefCounted, distance: int) -> void:
	var races = game.races
	var heat = races.heat
	heat.advance(3.0, course.pose(0).origin, Vector3.ZERO)
	for metre in range(0, distance + 1, 3):
		var spot: Transform3D = course.pose(metre)
		heat.advance(0.16, spot.origin, -spot.basis.z * 19)
	var pose: Transform3D = course.pose(distance)
	heat.distances[0] = distance + 25
	heat.distances[1] = distance + 10
	races.grid.update(heat)
	game.relocate_truck(pose.origin + Vector3.UP * 0.1, pose.basis.get_euler().y)
	game.truck.speed_kmh = 69
	_view(pose, Vector3(3.2, 5.4, 11), Vector3(0, 2.35, -16))
	races.panel.queue_redraw()

func _view(pose: Transform3D, eye: Vector3, target: Vector3) -> void:
	camera.position = pose * eye
	camera.look_at(pose * target)

func _frame(title: String) -> void:
	for frame in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("RACE_FRAMES").path_join(title + ".png")
	print("Night frame ", path, " ", root.get_texture().get_image().save_png(path))
