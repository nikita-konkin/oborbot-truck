extends SceneTree
## Создаёт лист автопарка из штатного цеха с работающими фарами.

const Workshop := preload("res://scripts/workshop.gd")
const WIDTH := 600
const HEIGHT := 350
const COLUMNS := 3


func _init() -> void:
	call_deferred("_run")


func _draw() -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	var directory := OS.get_environment("TEMP").path_join("oborbot-fleet-proof")
	DirAccess.make_dir_recursive_absolute(directory)
	var career := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 80000
	var count := TruckController.VEHICLES.size()
	var sheet := Image.create_empty(WIDTH * COLUMNS, HEIGHT * ceili(float(count) / COLUMNS), false, Image.FORMAT_RGBA8)
	for index in count:
		var spec: Dictionary = TruckController.VEHICLES[index]
		career.tuning_vehicle = index
		var shop := Workshop.new(career, money)
		root.add_child(shop)
		await _draw()
		if index >= 7:
			root.get_texture().get_image().save_png(directory.path_join("shop%d.png" % index))
		shop._angle = -0.75
		shop._pitch = 0.152
		shop._view.size = Vector2i(WIDTH, HEIGHT)
		shop._zoom = 1.13 if index in [4, 9, 10, 16, 18, 19] else 1.075
		shop._point()
		shop._camera.v_offset = .135
		var bar := ColorRect.new()
		bar.size = Vector2(WIDTH, 39)
		bar.color = Color("102529")
		shop._view.add_child(bar)
		var number := ColorRect.new()
		number.size = Vector2(56, 39)
		number.color = Color("b93120")
		bar.add_child(number)
		_caption(bar, 16, "%02d" % (index + 1), Color("fff0d6"))
		_caption(bar, 72, spec.name, Color("fff0d6"))
		_caption(bar, 535, spec.drive, Color("f0bc65"))
		await _draw()
		var tile := shop._view.get_texture().get_image()
		tile.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(tile, Rect2i(0, 0, WIDTH, HEIGHT), Vector2i(index % COLUMNS * WIDTH, floori(float(index) / COLUMNS) * HEIGHT))
		if index >= 7:
			shop._camera.v_offset = .0
			bar.hide()
			shop._angle = -0.15
			shop._pitch = 0.002
			shop._zoom = .83
			shop._point()
			await _draw()
			shop._view.get_texture().get_image().save_png(directory.path_join("front%d.png" % index))
			var event := InputEventAction.new()
			event.action = "toggle_headlights"
			event.pressed = true
			shop._input(event)
			await _draw()
			assert(not shop._beams[0].visible and shop._lamps._head_glow.get_shader_parameter("energy") == 0.0)
			shop._view.get_texture().get_image().save_png(directory.path_join("off%d.png" % index))
			shop._input(event)
			assert(shop._beams[1].visible and shop._lamps._head_glow.get_shader_parameter("energy") > 0)
		shop.close()
		await process_frame
		print("Workshop ", index, " ", spec.name)
	career.free()
	var result := sheet.save_png(directory.path_join("fleet.png"))
	print("Sheet result ", result)
	quit(result)


func _caption(bar: Control, x: int, caption: String, tint: Color) -> void:
	var label := Label.new()
	label.position = Vector2(x, 6)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", tint)
	label.text = caption
	bar.add_child(label)
