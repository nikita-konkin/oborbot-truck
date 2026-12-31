extends SceneTree
## Проверяет покупки и перенос купленных машин из старых сохранений.

var failures := 0

func _init() -> void:
	var career := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 500000
	career.from_save_dict({"unlocked_vehicles": [0, 3, 6, 19, 22]})
	check(career.unlocked_vehicles == [0, 3, 6, 19], "Owned vehicle IDs changed after importing a save")
	check(career.vehicle_price(19) == 29800, "Volvo price changed")
	check(career.vehicle_price(20) == 5700, "Incorrect GAZ-3309 price")
	check(career.vehicle_price(21) == 7400, "Incorrect Chevrolet price")
	check(career.vehicle_price(22) == -1, "Unknown vehicle accepted")
	check(CareerManager.VEHICLE_PRICES.slice(0, 7) == [0, 3200, 6800, 12500, 18500, 5400, 8900], "Original price list changed")
	career.from_save_dict({"unlocked_vehicles": [0, 1, 2, 3, 4, 5, 6]})
	check(not career.buy_vehicle(21, money), "Advertised truck sold from the catalogue")
	for i in range(7, 21):
		var before := money.rubles
		check(career.buy_vehicle(i, money), "Cannot purchase vehicle %d" % i)
		check(before - money.rubles == career.vehicle_price(i), "Incorrect deduction for vehicle %d" % i)
		check(not career.buy_vehicle(i, money), "Duplicate purchase for vehicle %d" % i)
	career.tuning_vehicle = 20
	check(career.repaint({"cab": {"color": "097a78", "finish": "gloss"}}, money), "Cannot repaint the last vehicle")
	var restored := CareerManager.new()
	restored.from_save_dict(JSON.parse_string(JSON.stringify(career.to_save_dict())))
	check(restored.unlocked_vehicles == range(21), "Purchased vehicles missing on reload")
	restored.tuning_vehicle = 20
	check(restored.fitted().get("paint", {}).get("cab", {}).get("color") == "097a78", "Paint lost after reload")
	restored.tuning_vehicle = 6
	check(not restored.fitted().has("paint"), "Paint leaked to an older vehicle")
	restored.free()
	career.free()
	print("Price failures ", failures)
	quit(1 if failures else 0)


func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1
