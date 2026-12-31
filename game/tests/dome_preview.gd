extends SceneTree
## Fixed city bearing with four pitches, including the vertical ray.


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(1450, 15, 5560)
	camera.fov = 70
	camera.far = 16000
	var bearing := camera.position.direction_to(world.capital.position)
	var folder := OS.get_environment("ROVER_FRAMES") if OS.has_environment("ROVER_FRAMES") else OS.get_environment("TEMP")
	var args := OS.get_cmdline_user_args()
	var tag := "dome" if args.is_empty() else args[0]
	for hour in [12.0, 1.4]:
		world.update_time_of_day(hour)
		for pitch in [0, 30, 60, 90]:
			camera.rotation = Vector3(deg_to_rad(pitch), atan2(-bearing.x, -bearing.z), 0)
			for i in 12:
				await RenderingServer.frame_post_draw
			var file := "%s_%s_%02d.png" % [tag, "day" if hour == 12 else "night", pitch]
			root.get_texture().get_image().save_png(folder.path_join(file))
	quit()
