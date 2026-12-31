extends SceneTree
## Verifies the marked routes, race clock and independent fleet drivers.

const Course := preload("res://scripts/race_course.gd")
const Heat := preload("res://scripts/race_heat.gd")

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
	_check(Course.TABLE.size() == 15, "Race table incomplete")
	for key in Course.TABLE:
		var course := Course.new(world, key)
		if course.spec.laps > 1:
			_check(course.length() >= 3000 and course.length() <= 7000, key + " outside circuit length")
			_check(course.pose(0).origin.distance_to(course.pose(course.length()).origin) < 0.1, key + " circuit left open")
		else:
			_check(course.length() >= (3000 if key == "trail" else 4000) and course.length() <= 9000, key + " outside sprint length")
		if key in ["loop", "trail", "east", "pines", "shift", "north"]:
			_junctions(world, course)
		_check(course.outline[0] == course.lane.point(0) and course.outline[-1].distance_to(course.lane.point(course.lane.length())) < 0.1, key + " lost a map endpoint")
		_check(course.turns.size() > 0 and course.turns.size() <= 4, key + " lacks a readable selection of bends")
		_clear(world, course)
		_drive(course)
		_progress(course)
		_refusals(course)
	_obstruction(Course.new(world, "dam"))
	world.free()
	quit(int(failures > 0))

func _junctions(world: WorldBuilder, course: Course) -> void:
	var start := course.pose(0).origin
	_check(Rect2(500, -3700, 3850, 5200).has_point(Vector2(start.x, start.z)), course.key + " start outside north-east")
	var previous := []
	for section: Array in course.spec.roads:
		var line: Array = world.get_map_roads()[section[0]].pts
		_check(previous.is_empty() or previous == line[section[1]], course.key + " has a broken junction at " + str(section))
		previous = line[section[2]]
	for spot in course.outline:
		if not world.interior.has_point(spot):
			_check(false, course.key + " crosses the perimeter at " + str(spot))
			break

func _clear(world: WorldBuilder, course: Course) -> void:
	for metre in range(0, ceili(course.length()), 3):
		var spot := course.pose(metre).origin
		var surface := world.sample_surface(spot.x, spot.z)
		var clear := surface == "OPEN_ICE" if course.spec.has("ice") else surface in ["HIGHWAY", "FOREST_TRAIL"]
		if world.is_city(spot) or not (clear or course.spec.has("bridge") and metre >= course.deck[0].x):
			_check(false, "%s leaves the road at %d %s %s" % [course.key, metre, spot, world.sample_surface(spot.x, spot.z)])
			return

func _obstruction(course: Course) -> void:
	var heat := Heat.new(course)
	var truck := course.pose(86).origin
	for tick in 280:
		heat.advance(0.1, truck, Vector3.ZERO)
	_check(heat.distances[1] > 105, "Stopped truck stranded the field")

func _drive(course: Course) -> void:
	var heat := Heat.new(course)
	for tick in 9600:
		heat.advance(0.1, Vector3(9000, 0, 9000), Vector3.ZERO)
		if heat.times.min() > 0:
			break
	print(course.key, " ", roundi(course.length()), " m ", heat.times)
	_check(heat.times.min() > 0 and heat.times.max() < course.length() / 7.0, course.key + " rivals did not finish in time")

func _progress(course: Course) -> void:
	var heat := Heat.new(course)
	heat.advance(1.0, course.pose(0).origin, Vector3.ZERO)
	_check(heat.elapsed == 0.0, "Countdown counted as driving")
	heat.advance(2.1, course.pose(0).origin, course.pose(0).basis.z * 15)
	_check(heat.wrong, "Reverse driving went unmarked")
	heat.advance(0.1, course.pose(course.length()).origin, Vector3.ZERO)
	_check(not heat.finished(), "Skipped checkpoints counted")
	for metre in range(0, ceili(course.length()) + 3, 3):
		if course.spec.laps > 1 and metre > course.lane.length() + 8 and metre < course.lane.length() + 11:
			_check(heat.lap() == 2 and not heat.finished(), "Crossing the line did not start lap two")
		var pose := course.pose(metre)
		heat.advance(0.1, pose.origin, -pose.basis.z * 30)
	_check(heat.finished() and heat.place() == 1, course.key + " did not count the finish")
	_check(heat.reward() == course.prize and heat.reward() == 0, "Paid twice or missed the prize")

func _refusals(course: Course) -> void:
	_check("груз" in course.refusal(true, false, false, 5000), "Cargo refusal missing")
	_check("прицеп" in course.refusal(false, true, false, 5000), "Trailer refusal missing")
	_check("заказ" in course.refusal(false, false, true, 5000), "Order refusal missing")
