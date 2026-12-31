extends RefCounted
## The start clock, ordered gates and race standings in metres along the road.

const Course := preload("res://scripts/race_course.gd")

const Pace := preload("res://scripts/race_pace.gd")
const DRIVERS := {
	"Шарынин": [7, 4, Vector4(3, 1, 2, -6), "На прямой не догонишь"],
	"Галина": [5, 6, Vector4(-2, -3, 7, -2), "Тормозит у самой черты"],
	"Карпыза": [10, 2, Vector4(-1, 7, -3, -3), "Со старта уходит первым"],
	"Конкин": [8, 18, Vector4(-2, -2, -2, 6), "В повороте не сбрасывает"],
	"Федя": [7, 2, Vector4(1, -4, 5, -2), "Бережёт мотор, колодки нет"],
	"Лида": [20, 6, Vector4(-1, 4, -6, 3), "Любит тесные дворы"],
	"Стас": [8, 4, Vector4(2, 2, -5, 1), "Поздно вспоминает про тормоз"],
	"Соня": [5, 6, Vector4(-2, -4, 2, 4), "На льду как дома"],
	"Стёпа": [7, 18, Vector4(1, -4, -2, 5), "Знает каждую колею"]
}

var player: Vector4
var models: Array[int] = []
var paces: Array[Pace] = []
var course: Course
var countdown := 3.0
var elapsed := 0.0
var progress := 0.0
var gate := 1
var wrong := false
var paid := false
var distances := PackedFloat32Array()
var speeds := PackedFloat32Array()
var times: Array[float] = []
var sides := PackedFloat32Array()

func _init(track: Course, stats := Vector4(25, 5.2, 12.5, 1), variation := randi()) -> void:
	course = track
	player = stats
	for index in course.spec.crew.size():
		var driver: Array = DRIVERS[course.spec.crew[index][0]]
		models.append(_model(driver))
		var bias: Vector4 = Vector4.ONE * (1.0 + 0.02 * (course.spec.level - 1))
		paces.append(Pace.new(course, stats * (bias + driver[2] * 0.01), variation + index))
		distances.append(25.0 - 13.0 * index)
		speeds.append(0.0)
		times.append(0.0)
		sides.append(-1.6 if index == 0 else 1.6)

func _model(driver: Array) -> int:
	var best := INF
	var choice := 1
	for id: int in [1, driver[0], driver[1]]:
		var spec: Dictionary = TruckController.VEHICLES[id]
		var pull := 5.8 if spec.electric else (4.6 if spec.mass >= 6400.0 else 5.2)
		var gap := absf(spec.max_kmh - player.x * 3.6) + 3 * absf(pull - player.y)
		if gap < best:
			best = gap
			choice = id
	return choice

func finished() -> bool:
	return gate == course.gates.size()

func lap() -> int:
	return mini(course.spec.laps, 1 + floori((gate - 1) * float(course.spec.laps) / (course.gates.size() - 1)))

func place() -> int:
	var rank := 1
	for distance in distances:
		if distance > progress or distance >= course.length():
			rank += 1
	return rank

func reward() -> int:
	if not finished() or paid:
		return 0
	paid = true
	return roundi(course.prize * [1.0, 0.58, 0.25][place() - 1])

func reset() -> Transform3D:
	progress = course.gates[gate - 1]
	for tick in 60:
		elapsed += 0.1
		for index in distances.size():
			if times[index] == 0:
				_drive(index, 0.1, Vector3(9000, 0, 9000))
	wrong = false
	return course.pose(progress)

func advance(delta: float, position: Vector3, velocity: Vector3) -> void:
	if finished():
		return
	if countdown > 0.0:
		countdown -= delta
		if countdown > 0.0:
			return
		delta = -countdown
		countdown = 0.0
	elapsed += delta
	for index in distances.size():
		if times[index] == 0:
			_drive(index, delta, position)
	var next := course.pose(course.gates[gate])
	var local := next.affine_inverse() * position
	if velocity.dot(next.basis.z) <= 0.0 and absf(local.x) <= 7 and absf(local.y) < 5 and local.z <= 0.05 and local.z >= -5:
		gate += 1
		progress = course.gates[gate - 1]
		if finished():
			return
	var here := Vector2(position.x, position.z)
	var gap := INF
	var start := course.gates[gate - 1]
	for metre in range(int(start), ceili(course.gates[gate]) + 1, 3):
		var away := here.distance_squared_to(course.lane.point(course.distance(metre)))
		if away < gap:
			gap = away
			progress = maxf(start, metre)
	wrong = Vector2(velocity.x, velocity.z).dot(course.lane.heading(course.distance(progress))) < -2.0

func _drive(index: int, delta: float, position: Vector3) -> void:
	var pace := paces[index]
	var at := distances[index]
	var speed := INF
	var pose := course.pose(at)
	var offset := pose.affine_inverse() * position
	var side := (-1.5 if index == 0 else 1.5) + pace.wide(at)
	var room := INF
	if offset.z < 8 and offset.z > -45 and absf(offset.x) < 6:
		side = -3.25 if offset.x >= 0 else 3.25
		if offset.z < 0 and absf(offset.x - sides[index]) < 3.0:
			room = maxf(0, -offset.z - 9.0)
			speed = minf(speed, sqrt(2 * pace.figures.z * room))
	for other in distances.size():
		if distances[other] > at and times[other] == 0:
			room = minf(room, maxf(0, distances[other] - at - 10.0))
			speed = minf(speed, sqrt(speeds[other] ** 2 + 2 * pace.figures.z * room))
	sides[index] = move_toward(sides[index], side, delta * 2.0)
	speeds[index] = pace.next(at, speeds[index], delta, speed)
	distances[index] = minf(course.length(), at + minf(room, speeds[index] * delta))
	if distances[index] >= course.length():
		times[index] = elapsed
