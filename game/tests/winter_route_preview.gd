extends SceneTree
## Сравнимые ракурсы первого маршрута без интерфейса.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.fov = 55
	camera.far = 8000
	root.add_child(camera)
	camera.make_current()
	var folder := OS.get_environment("TEMP").path_join("winter-route")
	DirAccess.make_dir_recursive_absolute(folder)
	for view in [
		["garage", Vector3(10, 3, 19), Vector3(0, 2, 0)],
		["azs", Vector3(98, 3, 154), Vector3(83, 2, 134)],
		["road", Vector3(123, 2.8, 141), Vector3(83, 2, 146)],
	]:
		var eye: Vector3 = view[1]
		var target: Vector3 = view[2]
		eye.y += world.sample_height(eye.x, eye.z)
		target.y += world.sample_height(target.x, target.z)
		camera.position = eye
		camera.look_at(target)
		for hour in [1.4, 12.0]:
			world.update_time_of_day(hour)
			for i in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			var dest := folder.path_join("%s_%02d.png" % [view[0], int(hour)])
			if root.get_texture().get_image().save_png(dest) != OK:
				quit(1)
				return
	print("Route captured")
	quit()
