extends SceneTree
## Проверяет жителей Кольца: позывной и посёлок держатся за автором.

var failures := 0


func _init() -> void:
	_check(Resident.new("UC-misha", "Вася").label == Resident.new("UC-misha", "Вася").label, "Resident did not stay the same")
	var homes := {}
	for i in 60:
		homes[Resident.new("UC-%d" % i, "").label] = true
	_check(homes.size() > 50, "Different authors did not get different residents")
	_check(Resident.new("UC-a", "Константинопольский Василий").label.ends_with(" · Константиноп…"), "Long name was not shortened")
	_check(Resident.new("UC-a", "п1здюк").label == Resident.new("UC-a", "").label, "Rude name was not hidden")
	_check(Resident.new("UC-a", "Миха").label == Resident.new("UC-a", "").label, "Story name was not hidden")
	_check(Resident.new("UC-a", "Донат 500").label == Resident.new("UC-a", "").label, "Donation lookalike was not hidden")
	print("Resident failures ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
