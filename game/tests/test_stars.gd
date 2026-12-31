extends SceneTree
## Checks the winter sky against the compass and the geometry of the Big Dipper.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var sky := world.get_node_or_null("Megalopolis/Stars") as MeshInstance3D
	if sky == null:
		printerr("The night sky lacks catalogued stars")
		quit(1)
		return
	world.update_time_of_day(1.4)
	var stars := _directions(sky)
	var polaris: Vector3 = sky.basis * stars[11767]
	_check(absf(rad_to_deg(asin(polaris.y)) - 60.0) < 0.8, "Polaris misses the latitude of the bay")
	_check(absf(rad_to_deg(atan2(polaris.x, -polaris.z))) < 1.5, "Polaris misses compass north")
	_check(stars.size() > 1000 and stars.size() < 1500, "Winter sky has the wrong number of stars")
	_dipper(stars)
	var belt: Vector3 = sky.basis * stars[26311]
	_check(belt.angle_to(Vector3(-0.279, 0.462, 0.842)) < deg_to_rad(0.5), "Orion misses the southern sky in late December")
	var start := sky.basis
	world.update_time_of_day(7.4)
	var turn := sky.basis * start.inverse()
	_check(absf(rad_to_deg(turn.get_rotation_quaternion().get_angle()) - 90.0) < 0.01, "The sky misses a quarter turn in six hours")
	_check((turn * Vector3(0, 0.8660254, -0.5)).is_equal_approx(Vector3(0, 0.8660254, -0.5)), "The sky rotates about the wrong pole")
	_check((sky.basis * stars[26311]).x < belt.x, "Orion fails to set in the west")
	var material := sky.material_override as ShaderMaterial
	world.update_time_of_day(12.0)
	_check(is_zero_approx(material.get_shader_parameter("gain")), "Stars shine by day")
	world.update_time_of_day(0.0)
	_check(material.get_shader_parameter("gain") > 0.95, "Stars stay dark at midnight")
	world.winter_fog(1.0)
	_check(is_zero_approx(material.get_shader_parameter("gain")), "Stars shine in a blizzard")
	quit(1 if failures else 0)


func _directions(sky: MeshInstance3D) -> Dictionary:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sky/hyg.json"))
	var vertices: PackedVector3Array = sky.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var stars := {}
	for i in catalog.stars.size():
		stars[int(catalog.stars[i][0])] = vertices[i * 4]
	return stars


func _dipper(stars: Dictionary) -> void:
	var ids := [54061, 53910, 58001, 59774, 62956, 65378, 67301]
	var distances := [
		[],
		[5.373],
		[10.436, 7.903],
		[10.229, 10.088, 4.531],
		[15.249, 15.512, 8.940, 5.429],
		[19.338, 19.870, 13.140, 9.783, 4.362],
		[25.709, 25.563, 18.095, 15.704, 10.460, 6.675],
	]
	for i in ids.size():
		for j in i:
			var angle := rad_to_deg(stars[ids[i]].angle_to(stars[ids[j]]))
			_check(absf(angle - distances[i][j]) < 0.02, "Wrong angle between HIP %d and HIP %d" % [ids[i], ids[j]])


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
