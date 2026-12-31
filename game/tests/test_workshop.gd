extends SceneTree

var failed := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed += 1

func _init() -> void:
	var c := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 0
	check(not c.fit("engine", 1, money), "Cannot buy without money")
	money.rubles = 50000
	check(not c.fit("paint", -1, money) and not c.fit("invalid", 1, money), "Invalid part accepted")
	check(c.fit("engine", 2, money), "Engine purchase failed")
	var paid := money.rubles
	check(paid < 50000 and not c.fit("engine", 2, money), "Duplicate purchase accepted")
	check(c.fit("engine", 0, money) and c.fit("engine", 2, money) and money.rubles == paid, "Refit charged twice")
	c.tuning_vehicle = 1
	check(c.fitted().is_empty() and c.part_cost("engine", 2) > 0, "Equipment leaked to second vehicle")
	check(c.buy_upgrade("roof_lightbar", money), "Lightbar purchase failed")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(c.to_save_dict()))
	var loaded := CareerManager.new()
	loaded.from_save_dict(saved)
	check(loaded.fitted().get("engine") == 2 and not loaded.has_upgrade("roof_lightbar"), "Vehicle 0 loadout corrupted")
	loaded.tuning_vehicle = 1
	check(loaded.has_upgrade("roof_lightbar") and not loaded.fitted().has("engine"), "Vehicle 1 loadout corrupted")
	loaded.from_save_dict({"owned_upgrades":["studded_tires","ram_8gb","roof_lightbar"]})
	for index in TruckController.VEHICLES.size():
		loaded.tuning_vehicle = index
		check(loaded.has_upgrade("studded_tires") and loaded.has_upgrade("roof_lightbar") and loaded.has_upgrade("ram_8gb"), "Legacy upgrade lost")
	check(loaded.fit("wheels", 0, money) and not loaded.has_upgrade("studded_tires"), "Cannot remove legacy wheels")
	loaded.from_save_dict(JSON.parse_string(JSON.stringify(loaded.to_save_dict())))
	check(not loaded.has_upgrade("studded_tires") and loaded.part_cost("wheels", 1) == 0, "Removed wheels restored on load")
	c.free()
	loaded.free()
	print("Workshop failures ", failed)
	quit(failed)