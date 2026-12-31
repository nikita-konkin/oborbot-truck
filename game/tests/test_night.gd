extends SceneTree
## Проверяет свет на снегу, смену сумерек и дальность света на дороге.

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var noon := _light(world, 12.0)
	var night := _light(world, 1.4)
	_check(noon.x >= 1.079 and noon.y >= 0.949, "Полдень стал темнее")
	_check(night.x > 0 and night.x * 4 < noon.x, "Луна не даёт глубокой ночи")
	_check(night.y > 0 and night.y * 4 < noon.y, "Рассеянный свет не даёт глубокой ночи")
	_check(night.z * 2 < noon.z, "Ночью горизонт остался дневным")
	_check(_transition(world, night), "Утро и вечер меняют свет рывками или в обратную сторону")
	world.winter_fog(1.0)
	_check(_light(world, 3.0).z * 2 < _light(world, 12.0).z, "Метель ночью светится как днём")
	var truck := TruckController.new()
	truck.world = world
	root.add_child(truck)
	truck.set_roof_lightbar(true)
	_check(truck._headlights[0].spot_range >= 80, "Спад света фар скрывает дорогу на шестидесятом метре")
	_check(truck._lightbar_spot.spot_range >= 135, "Люстра не добивает до 135 метров")
	print("Night failures ", _failures)
	quit(1 if _failures else 0)


func _light(world: WorldBuilder, hour: float) -> Vector3:
	world.update_time_of_day(hour)
	return Vector3(world._moon.light_energy, world._env.ambient_light_energy, world._env.fog_light_color.get_luminance())


func _transition(world: WorldBuilder, night: Vector3) -> bool:
	var previous := night
	var fill := _fill(world)
	for minute in range(0, 1441, 5):
		var value := _light(world, minute / 60.0)
		if (minute <= 360 or minute >= 1260) and not value.is_equal_approx(night):
			return false
		var change := (value - previous) * (1 if minute <= 720 else -1)
		if change[change.min_axis_index()] < -0.00001 or change[change.max_axis_index()] > 0.04:
			return false
		var ambient := _fill(world)
		if (ambient - fill) * (1 if minute <= 720 else -1) < -0.00001:
			return false
		fill = ambient
		previous = value
	return true


func _fill(world: WorldBuilder) -> float:
	return world._env.ambient_light_color.srgb_to_linear().get_luminance() * world._env.ambient_light_energy


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr(message)
