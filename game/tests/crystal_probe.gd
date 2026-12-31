extends SceneTree
## Проверяет, что снег вспыхивает только в направленном свете.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Для проверки искр нужен графический рендер")
		quit(1)
		return
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.06
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var camera := Camera3D.new()
	camera.environment = environment
	camera.position = Vector3(0, 3.2, 0)
	camera.rotation_degrees.x = -18
	root.add_child(camera)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38, -35, 0)
	moon.light_energy = 0.25
	root.add_child(moon)
	var field := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(150, 150)
	field.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/snow_cover.gdshader")
	field.material_override = mat
	root.add_child(field)
	var frames := {}
	for key in ["moon", "still", "shift", "diffuse"]:
		camera.position.x = 0.03 if key == "shift" else 0.0
		moon.visible = key != "diffuse"
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		frames[key] = root.get_texture().get_image()
	var lit := _count(frames.moon)
	var diffuse := _count(frames.diffuse)
	var stationary: bool = frames.moon.get_data() == frames.still.get_data()
	var moved: bool = frames.moon.get_data() != frames.shift.get_data()
	print("Glints ", lit, ", ambient ", diffuse, ", stable ", stationary, ", moved ", moved)
	quit(0 if stationary and moved and lit > 0 and lit < root.size.x / 3 and diffuse == 0 else 1)


func _count(frame: Image) -> int:
	var count := 0
	for y in range(frame.get_height() / 2, frame.get_height() - 3):
		for x in range(3, frame.get_width() - 3):
			var sides := frame.get_pixel(x - 3, y).g + frame.get_pixel(x + 3, y).g
			if frame.get_pixel(x, y).g > sides * 0.5 + 0.1:
				count += 1
	return count
