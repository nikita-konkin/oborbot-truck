extends SceneTree
## Capture a parked driver's view of each playable cab in the game world.
## Run with a visible renderer, --resolution 1440x810 --fixed-fps 60.
## Add -- --electric for a two-column sheet of the electric fleet.

const OUT := "res://../build/screenshots/cab/fleet"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var directory := ProjectSettings.globalize_path(OUT).simplify_path()
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(directory) != OK:
		quit(1)
		return
	var world := WorldBuilder.new()
	root.add_child(world)
	world.update_time_of_day(1.4)
	var truck := TruckController.new()
	truck.world = world
	truck.economy = EconomyState.new()
	root.add_child(truck)
	truck.camera_mode = 1
	var road := world.nearest_road_point(Vector3(0, 0, 14))
	var info := world.road_clearance_info(road.x, road.z)
	var yaw := atan2(info.tangent.x, info.tangent.y)
	var overlay := MapOverlay.new()
	overlay.world = world
	overlay.truck = truck
	root.add_child(overlay)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	var goal := world.poi_position("gorskaya_azs")
	overlay.set_target_route(true, goal, planner.compute_route(road, goal), "АЗС")
	var hud := HudController.new()
	hud.world = world
	hud.truck = truck
	hud.economy = truck.economy
	hud.map_overlay = overlay
	hud.hide()
	root.add_child(hud)
	var models := TruckController.VEHICLES
	var electric := "--electric" in OS.get_cmdline_user_args()
	var indices := range(models.size())
	if electric:
		indices = indices.filter(func(i: int) -> bool: return models[i].electric)
	var tile := Vector2i(800, 450) if electric else Vector2i(480, 270)
	var columns := 2 if electric else 4
	var cell := tile + Vector2i(6, 44)
	var sheet := Image.create_empty(cell.x*columns + 6, cell.y*ceili(float(indices.size())/columns) + 6, false, Image.FORMAT_RGB8)
	sheet.fill(Color("101b23"))
	var captions := SubViewport.new()
	captions.size = sheet.get_size()
	captions.disable_3d = true
	captions.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(captions)
	var background := TextureRect.new()
	captions.add_child(background)
	for slot in indices.size():
		var i: int = indices[slot]
		truck.setup_vehicle(i)
		truck.teleport(road + Vector3.UP * 0.3, yaw)
		truck.set_test_controls(0, 0, true)
		truck._view.look(Vector2(20, 89))
		truck._view.snap()
		for frame in 32:
			await physics_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		var filename := "%02d_%s.png" % [i+1, String(models[i].path).get_file().get_basename()]
		if shot.save_png(directory.path_join(filename)) != OK:
			quit(1)
			return
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(tile.x, tile.y, Image.INTERPOLATE_LANCZOS)
		var pos := Vector2i(6, 6) + cell * Vector2i(slot%columns, floori(float(slot)/columns))
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, tile), pos)
		_caption(captions, pos + Vector2i(10, tile.y+7), "%02d" % (i+1), 17, Color("f4b664"))
		_caption(captions, pos + Vector2i(52, tile.y+6), models[i].name, 18, Color("e9edf1"))
		print(filename)
	if not electric:
		var footer := Vector2i(2*cell.x+66, 5*cell.y+85)
		_caption(captions, footer, "ОБОРОБОТ    /    СЕСТРОРЕЦК    •    2033", 19, Color("f4b664"))
		_caption(captions, footer + Vector2i(0, 36), "Кабины автопарка", 46, Color("e9edf1"))
		_caption(captions, footer + Vector2i(0, 110), "22 машины   /   Вид с места водителя", 22, Color("99bbcc"))
	background.texture = ImageTexture.create_from_image(sheet)
	captions.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	quit(captions.get_texture().get_image().save_png(directory.path_join("electric.png" if electric else "interiors.png")))


func _caption(parent: Node, at: Vector2i, title: String, points: int, tint: Color) -> void:
	var label := Label.new()
	label.text = title
	label.position = at
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
