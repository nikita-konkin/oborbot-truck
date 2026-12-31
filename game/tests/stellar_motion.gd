extends SceneTree
## Measures the brightness of Polaris during a slow pan.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	world.update_time_of_day(1.4)
	var camera := Camera3D.new()
	camera.fov = 65.0
	camera.far = 16000
	root.add_child(camera)
	camera.position = Vector3(-1780, 3, 3240)
	camera.make_current()
	var sky := world.capital.stars
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sky/hyg.json"))
	var vertices: PackedVector3Array = sky.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var index: int = catalog.stars.find_custom(func(row: Array) -> bool: return row[0] == 11767)
	var direction: Vector3 = sky.basis * vertices[index * 4]
	camera.look_at(camera.position + direction * 500.0)
	var base := camera.basis
	for i in 12:
		await RenderingServer.frame_post_draw
	var focal := root.size.y * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	for i in 33:
		camera.basis = base * Basis(Vector3.UP, i * 0.125 / focal)
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var center := Vector2i(camera.unproject_position(camera.position + direction * 500.0))
		var core := 0.0
		var background := 0.0
		var top := 0.0
		for x in range(-10, 11):
			for y in range(-10, 11):
				var value := frame.get_pixel(center.x + x, center.y + y).srgb_to_linear().get_luminance()
				if maxi(absi(x), absi(y)) <= 6:
					core += value
					top = maxf(top, value)
				else:
					background += value
		print("Polaris %d %.5f %.5f" % [i, core - background * 169.0 / 272.0, top])
	quit()
