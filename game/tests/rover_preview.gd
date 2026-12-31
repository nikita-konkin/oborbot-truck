extends SceneTree
## Photographs one complete delivery and draws all the local rounds to scale.

var folder := OS.get_environment("ROVER_FRAMES") if OS.has_environment("ROVER_FRAMES") else OS.get_environment("TEMP")
var world := WorldBuilder.new()
var camera := Camera3D.new()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	root.add_child(camera)
	camera.far = 16000
	camera.fov = 49
	world.update_time_of_day(1.4)
	for agent in world.couriers:
		agent.set_process(false)
		print(agent.order(), agent.rounds)
	var rover := world.couriers[0]
	var body: Node3D = rover.get_parent()
	rover._snow_timer = 0
	camera.position = body.position
	for step in 50:
		rover._process(0.1)
	await _capture("street", body, Vector3(2.4, 1.4, -3.4))
	for step in 200:
		if rover.is_stuck:
			break
		rover._process(0.1)
	await _capture("drift", body, Vector3(-2.2, 1.6, -3.4))
	rover.try_interact(body.position, EconomyState.new())
	for step in 800:
		if rover.handing():
			break
		rover._process(0.1)
	await _capture("door", body, Vector3(2.4, 1.8, 4.1))
	var map := Control.new()
	root.add_child(map)
	map.draw.connect(_routes.bind(map))
	map.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("routes.png"))
	quit()


func _capture(key: String, body: Node3D, offset: Vector3) -> void:
	camera.position = body.to_global(offset)
	camera.look_at(body.position + Vector3.UP * 1.08)
	for i in 12:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(key + ".png"))


func _routes(map: Control) -> void:
	var size := root.get_visible_rect().size
	map.draw_rect(Rect2(Vector2.ZERO, size), Color("102032"))
	var cell := size / 3
	var scale := minf(cell.x, cell.y) / 102
	for i in world.couriers.size():
		var agent := world.couriers[i]
		var corner := Vector2(i % 3, floori(i / 3.0)) * cell
		map.draw_rect(Rect2(corner, cell).grow(-4), Color("1a3045"))
		map.draw_string(ThemeDB.fallback_font, corner + Vector2(18, 30), "%d    %s" % [i + 1, agent._zone], HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
		var bounds := AABB(agent.rounds[0][0], Vector3.ZERO)
		for path in agent.rounds:
			for at in path:
				bounds = bounds.expand(at)
		var middle := corner + cell * 0.5 + Vector2(0, 3)
		var center := Vector2(bounds.get_center().x, bounds.get_center().z)
		for house in world._houses:
			var spot := Vector2(house.x, house.z)
			if spot.distance_to(center) > 43:
				continue
			var outline := PackedVector2Array()
			for sign in [Vector2(-1, -1), Vector2(1, -1), Vector2.ONE, Vector2(-1, 1)]:
				outline.append(middle + (spot - center + (sign * Vector2(house.w, house.d) * 0.5).rotated(-house.yaw)) * scale)
			if Array(outline).all(func(point: Vector2) -> bool: return Rect2(corner, cell).grow(-10).has_point(point)):
				map.draw_colored_polygon(outline, Color("344c60"))
		for path in agent.rounds:
			var line := PackedVector2Array()
			for at in path:
				var relative := at - bounds.get_center()
				line.append(middle + Vector2(relative.x, relative.z) * scale)
			map.draw_line(line[0], line[1], Color("51657b"), scale * 3)
			map.draw_polyline(line, Color("f5b963"), 3, true)
			map.draw_circle(line[0], 6, Color("f5b963"))
			map.draw_circle(line[-1], 5, Color("79e5cb"))
		var caption := corner + Vector2(21, cell.y - 20)
		map.draw_string(ThemeDB.fallback_font, caption, "●  Почта", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f5b963"))
		map.draw_string(ThemeDB.fallback_font, caption + Vector2(100, 0), "●  Подъезды", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("79e5cb"))
		map.draw_string(ThemeDB.fallback_font, caption + Vector2(cell.x - 100, 0), "10 м", HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		map.draw_line(caption + Vector2(cell.x - 100, 5), caption + Vector2(cell.x - 100 + 10 * scale, 5), Color.WHITE, 2)
