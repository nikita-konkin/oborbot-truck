extends SceneTree
## Checks distant settlements and the loss of their glow in daylight and snow.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var towns = world.get_node_or_null("TownLights")
	if towns == null:
		printerr("The bay lacks settlement lights")
		quit(1)
		return
	var city: Vector3 = world.get_node("Megalopolis/CityGlow").material_override.get_shader_parameter("tint")
	for id: String in CareerManager.HUB_XZ:
		var profile: Vector3 = towns.SITES.get(id, Vector3.ZERO)
		var point := world.poi_position(id)
		_check(Vector2(point.x, point.z).distance_to(CareerManager.HUB_XZ[id]) < 0.1 and profile.x > 0.0 and profile.y > 0.0, "Missing glow at " + id)
		_check(profile.y * 3.0 < city.x, "Settlement competes with the city at " + id)
	_check(towns.multimesh.instance_count > towns.SITES.size(), "Settlements lack individual lamps")
	_check(towns.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Distant lights cast shadows")
	var material: ShaderMaterial = towns.material_override
	world.update_time_of_day(1.4)
	world.winter_fog(0.0)
	var night: float = material.get_shader_parameter("gain")
	world.update_time_of_day(12.0)
	_check(night > 0.9 and material.get_shader_parameter("gain") < night * 0.05, "Daylight fails to hide settlement lights")
	world.update_time_of_day(1.4)
	world.winter_fog(1.0)
	_check(material.get_shader_parameter("gain") < night * 0.05, "Snow fails to obscure settlement lights")
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
