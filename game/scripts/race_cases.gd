extends RefCounted
## Stores the sealed permutation and the claim history for each course.

const Course := preload("res://scripts/race_course.gd")
const Parts := preload("res://scripts/parts.gd")
const CASH := 900

var model := -1
var pending := ""
var history := {}
var contents: Array = []
var chosen := -1
var receipt := ""

func rematch(course: Course) -> bool:
	var wins: Array = history.get(course.key, [])
	return wins.size() == 1 and wins[0] != "truck"

func seal(course: Course, raised: bool, vehicle := -1) -> void:
	if not pending.is_empty():
		return
	if raised and not rematch(course) or not raised and history.has(course.key):
		return
	pending = course.key
	model = vehicle if vehicle > 0 else course.spec.crew[0][1]
	chosen = -1
	contents = ["truck", "money", "part"]
	contents.shuffle()

func claim(index: int, course: Course, career: CareerManager, money: EconomyState) -> void:
	if pending != course.key or index < 0 or index >= contents.size():
		return
	var master: Array = course.spec.crew[0]
	match contents[index]:
		"truck":
			var id := career.acquire(model, course.depot(), money, master[0], course.kit())
			if id.is_empty():
				return
			receipt = "№%s   %s «%s»    /    %s" % [id, TruckController.VEHICLES[model].name, master[0], DispatchUI.POI_NAMES[course.depot()]]
		"money":
			money.rubles += CASH
			receipt = "В кассу поступило %d ₽" % CASH
		"part":
			_supply(career, money)
	chosen = index
	history.get_or_add(pending, []).append(contents[index])
	pending = ""

func _supply(career: CareerManager, money: EconomyState) -> void:
	for slot in ["brakes", "wheels", "engine", "suspension", "body", "aux_tank"]:
		if career.part_cost(slot, 1) > 0:
			career.supply(slot, 1)
			receipt = "%s    /    Установка в мастерской бесплатно" % Parts.title(slot, 1)
			return
	money.rubles += Parts.price("brakes", 1)
	receipt = "Запасные тормоза сданы за %d ₽" % Parts.price("brakes", 1)

func snapshot() -> Dictionary:
	return {"model": model, "pending": pending, "history": history.duplicate(true), "contents": contents.duplicate()}

func restore(data: Dictionary) -> void:
	history.clear()
	pending = ""
	contents.clear()
	chosen = -1
	if data.get("history") is Dictionary:
		for key in Course.TABLE:
			if data.history.get(key) is Array:
				history[key] = data.history[key].duplicate()
	if Course.TABLE.has(data.get("pending")) and data.get("contents") is Array:
		var prizes: Array = data.contents
		if prizes.size() == 3 and "truck" in prizes and "money" in prizes and "part" in prizes:
			pending = data.pending
			model = Course.TABLE[pending].crew[0][1]
			var vehicle: Variant = data.get("model")
			if (vehicle is int or vehicle is float) and vehicle > 0 and vehicle < CareerManager.AD_MODEL and vehicle == int(vehicle):
				model = int(vehicle)
			contents = prizes.duplicate()
