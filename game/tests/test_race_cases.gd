extends SceneTree
## Verifies the sealed draw, one rematch and a separately owned fleet copy.

const Cases := preload("res://scripts/race_cases.gd")
const Course := preload("res://scripts/race_course.gd")

var failures := 0

func _init() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	var course := Course.new(world, "dam")
	_distribution(course)
	_reload(course)
	_prize(course)
	_rematch(course)
	_fleet(course)
	_parts(course)
	world.free()
	quit(int(failures > 0))

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)

func _distribution(course: Course) -> void:
	var count := [0, 0, 0]
	for trial in 3000:
		var cases := Cases.new()
		cases.seal(course, false)
		count[cases.contents.find("truck")] += 1
	_check(count.min() > 840 and count.max() < 1160, "Papers favour a case " + str(count))

func _reload(course: Course) -> void:
	var first := Cases.new()
	first.seal(course, false)
	var restored := Cases.new()
	restored.restore(JSON.parse_string(JSON.stringify(first.snapshot())))
	restored.seal(course, false)
	_check(restored.contents == first.contents and restored.pending == course.key, "A loaded prize changed")

func _prize(course: Course) -> void:
	var cases := Cases.new()
	cases.seal(course, false, 1)
	var data: Dictionary = JSON.parse_string(JSON.stringify(cases.snapshot()))
	cases.restore(data)
	_check(cases.model == 1, "Matched truck did not survive reload")
	data.erase("model")
	cases.restore(data)
	_check(cases.model == 4, "Old papers lost their original truck")

func _rematch(course: Course) -> void:
	var career := CareerManager.new()
	var money := EconomyState.new()
	var cases := Cases.new()
	cases.seal(course, false)
	var pick := cases.contents.find("money")
	cases.claim(pick, course, career, money)
	var funds := money.rubles
	cases.claim(pick, course, career, money)
	cases.seal(course, false)
	_check(cases.pending.is_empty() and funds == money.rubles, "A free repeat paid a second time")
	cases.seal(course, true)
	_check(not cases.pending.is_empty(), "A higher stake did not unlock a rematch")
	cases.claim(cases.contents.find("money"), course, career, money)
	cases.seal(course, true)
	_check(cases.pending.is_empty(), "A third draw was allowed")
	career.free()

func _fleet(course: Course) -> void:
	var career := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = career.vehicle_price(4)
	career.acquire(4, "gsk_u_deda", money)
	var cases := Cases.new()
	cases.seal(course, false)
	cases.claim(cases.contents.find("truck"), course, career, money)
	career.from_save_dict(JSON.parse_string(JSON.stringify(career.to_save_dict())))
	career.activate("2")
	_check(career.active_id == "2" and career.tuning_vehicle == 4 and money.rubles == 0, "Prize could not be driven independently")
	_check(career.vehicles["2"].nickname == "Шарынин" and career.fitted() == course.kit(), "Livery disappeared")
	_check(not cases.rematch(course), "Truck was offered twice")
	_check(career.acquire(CareerManager.AD_MODEL, "gsk_u_deda", money, "Тест").is_empty(), "Story truck awarded")
	career.free()

func _parts(course: Course) -> void:
	var career := CareerManager.new()
	var cases := Cases.new()
	cases.seal(course, false)
	cases.claim(cases.contents.find("part"), course, career, EconomyState.new())
	_check(career.part_cost("brakes", 1) == 0, "Brake kit missing from stock")
	career.free()
