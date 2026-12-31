extends RefCounted
## Braking envelope along the course, including bends past the lap line.

const Course := preload("res://scripts/race_course.gd")
const STEP := 4.0

var figures: Vector4
var limits := PackedFloat32Array()
var errors := PackedFloat32Array()

func _init(course: Course, stats: Vector4, variation := 0) -> void:
	figures = stats
	var dice := RandomNumberGenerator.new()
	dice.seed = variation
	var count := ceili(course.length() / STEP)
	limits.resize(count + 1)
	limits[count] = stats.x
	var last := count
	for index in range(count - 1, -1, -1):
		var at := index * STEP
		var turn := course.lane.heading(course.distance(maxf(0, at - 5))).angle_to(course.lane.heading(course.distance(at + 5)))
		var spot := course.lane.point(course.distance(at))
		var grip := 9.2
		if course.spec.has("ice"):
			grip = 4.2
		elif course.world.sample_surface(spot.x, spot.y) == "FOREST_TRAIL":
			grip = 6.6
		var corner := sqrt(0.62 * grip * stats.w * 10 / maxf(absf(turn), 0.001))
		if variation != 0 and absf(turn) > 0.06 and last - index > 35 and dice.randf() < 0.16:
			last = index
			errors.append(at * signf(turn))
			corner *= dice.randf_range(0.78, 0.92)
		limits[index] = minf(stats.x, minf(corner, sqrt(limits[index + 1] ** 2 + 2.0 * stats.z * STEP)))

func wide(at: float) -> float:
	for bend in errors:
		if absf(absf(bend) - at) < 14:
			return -signf(bend) * 0.45 * (1.0 - absf(absf(bend) - at) / 14)
	return 0.0

func next(at: float, speed: float, delta: float, ceiling := INF) -> float:
	var index := mini(floori(at / STEP), limits.size() - 2)
	var limit := minf(ceiling, lerpf(limits[index], limits[index + 1], at / STEP - index))
	var gear := 0
	while gear < 4 and speed >= figures.x * TruckController.GEAR_FRACTIONS[gear]:
		gear += 1
	var pull: float = figures.y * TruckController.GEAR_TORQUE[gear]
	return move_toward(speed, limit, delta * (pull if limit > speed else figures.z))
