extends SceneTree
## Compares complete heats with a clean run in the same truck.

const Course := preload("res://scripts/race_course.gd")
const Heat := preload("res://scripts/race_heat.gd")
const Pace := preload("res://scripts/race_pace.gd")

var failures := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func _run() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	var truck := TruckController.new()
	root.add_child(truck)
	var town := Course.new(world, "town")
	var stock := truck.figures(false)
	truck.apply_tuning({"engine": 2, "brakes": 2, "gearbox": 2, "wheels": 1})
	var tuned := truck.figures(true)
	_check(Heat.new(town, tuned).paces[0].figures.x > Heat.new(town, stock).paces[0].figures.x, "Upgrades did not raise the field")
	_check(tuned.w > stock.w and tuned.z > stock.z and tuned.y > stock.y, "Studs, brakes or engine lost")
	truck.pull_modifier = 0.6
	_check(truck.figures(true).y < stock.y, "Wear ignored")
	truck.pull_modifier = 1.0
	_check(Pace.new(town, stock, 78).errors == Pace.new(town, stock, 78).errors, "Same heat changed mistakes")
	_check(Pace.new(town, stock, 78).errors != Pace.new(town, stock, 14).errors, "Different heats repeated mistakes")
	for axis in 4:
		var stronger := stock
		stronger[axis] *= 1.2
		_check(_time(town, stronger) < _time(town, stock), "Figure %d did not improve time" % axis)
	var wins := 0
	var heats := 0
	for model in [1, 15, 0, 6]:
		truck.setup_vehicle(model)
		if model == 6:
			truck.apply_tuning({"engine": 2, "gearbox": 2, "brakes": 2, "wheels": 1, "suspension": 2})
		for key in Course.TABLE:
			var course := Course.new(world, key)
			var won := _compare(course, truck.figures(course.spec.has("ice")), model)
			if course.spec.level == 1:
				heats += 1
				wins += int(won)
	print("Level 1 clean wins %d / %d" % [wins, heats])
	_check(absf(float(wins) / heats - 0.5) <= 0.15, "Middle level no longer competitive")
	truck.free()
	world.free()
	quit(int(failures > 0))

func _time(course: Course, figures: Vector4) -> float:
	var pace := Pace.new(course, figures)
	var speed := 0.0
	var at := 0.0
	for step in 30000:
		speed = pace.next(at, speed, 0.05)
		at += speed * 0.05
		if at >= course.length():
			return (step + 1) * 0.05
	return INF

func _compare(course: Course, figures: Vector4, model: int) -> bool:
	var heat := Heat.new(course, figures, 154)
	var clean := _time(course, figures)
	for tick in 15000:
		heat.elapsed += 0.1
		for index in heat.times.size():
			if heat.times[index] == 0:
				heat._drive(index, 0.1, Vector3(9000, 0, 9000))
		if heat.times.min() > 0:
			break
	for index in heat.times.size():
		var ratios: Vector4 = heat.paces[index].figures / figures
		var difference := (ratios - Vector4.ONE).abs()
		_check(difference[difference.max_axis_index()] <= 0.121, "Figure outside class")
		_check(is_equal_approx(ratios.dot(Vector4.ONE) / 4, 1.0 + 0.02 * (course.spec.level - 1)), "Unbalanced field")
		_check(absf(heat.times[index] / clean - 1.0) < 0.06, "%s model %d out of range %s vs %s" % [course.key, model, heat.times, clean])
		_check(model != 1 or heat.models[index] == 1, "Tricycle could win an expensive truck")
		_check(model != 15 or CareerManager.VEHICLE_PRICES[heat.models[index]] < 9000, "Slow heavy matched a luxury model")
	return clean < heat.times.min()
