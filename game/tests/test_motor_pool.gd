extends SceneTree
## Checks the instance ownership domain: acquiring, activating, selling and
## serialising multiple copies of one model with independent wear and mileage.

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func _init() -> void:
	_test_starter()
	_test_acquire()
	_test_activate()
	_test_sell_resale()
	_test_parts()
	_test_save_load()
	_test_migration()
	print("Motor pool failures ", failures)
	quit(1 if failures else 0)


func _test_starter() -> void:
	var c := CareerManager.new()
	check(c.active_id == "0", "Fresh career does not start on the starter id")
	check(c.vehicles.has("0") and c.vehicles["0"].model == 0, "Starter instance is missing")
	check(c.vehicles["0"].depot == "sestroretsk_garage", "Starter depot is not the default garage")
	check(c.vehicles["0"].fuel == -1.0 and c.vehicles["0"].hull == 100.0 and c.vehicles["0"].tires == 100.0, "Starter record fields are not fresh")
	c.free()


func _test_acquire() -> void:
	var c := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 100000.0
	check(c.acquire(0, "", money) == "", "Starter model accepted a duplicate copy")
	check(c.acquire(-1, "", money) == "" and c.acquire(99, "", money) == "", "Out-of-range model was accepted")
	check(c.acquire(4, "", null) == "", "Null economy accepted a purchase")
	var poor := EconomyState.new()
	poor.rubles = 100.0
	check(c.acquire(4, "", poor) == "" and poor.rubles == 100.0, "Insufficient funds still acquired a vehicle")
	var price: int = c.vehicle_price(4)
	var first: String = c.acquire(4, "", money)
	check(not first.is_empty(), "First purchase returned an empty id")
	check(is_equal_approx(money.rubles, 100000.0 - price), "First purchase did not deduct the full price")
	check(c.is_vehicle_unlocked(4), "First purchase did not unlock the model")
	check(c.active_id == "0" and c.tuning_vehicle == 0, "Acquire unexpectedly activated the vehicle")
	var rec: Dictionary = c.vehicles[first]
	check(rec.model == 4 and rec.depot == "sestroretsk_garage" and rec.km == 0.0 and rec.fuel == -1.0 and rec.hull == 100.0 and rec.tires == 100.0, "Acquired record is not fresh")
	var second: String = c.acquire(4, "gsk_u_deda", money)
	check(not second.is_empty() and second != first, "Duplicate copy of the same model was not allowed")
	check(c.vehicles[second].depot == "gsk_u_deda", "Explicit depot was not stored")
	check(c.vehicles.size() == 3, "Expected starter plus two copies, got %d" % c.vehicles.size())
	c.free()


func _test_activate() -> void:
	var c := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 100000.0
	var first: String = c.acquire(4, "", money)
	var second: String = c.acquire(4, "", money)
	c.activate("missing")
	check(c.active_id == "0", "Activating an unknown id changed the active vehicle")
	c.activate(first)
	check(c.active_id == first and c.tuning_vehicle == 4, "Activate did not switch the model index")
	check(c.vehicles[first].fuel == 100.0, "First switch did not fill the tank to capacity")
	c.hull_health_pct = 40.0
	c.tire_health_pct = 55.0
	c.vehicles[first].km = 1234.5
	c.activate(second)
	check(c.active_id == second and c.tuning_vehicle == 4, "Activate did not move to the second copy")
	check(c.vehicles[first].hull == 40.0 and c.vehicles[first].tires == 55.0, "Previous wear was not saved on switch")
	check(c.hull_health_pct == 100.0 and c.tire_health_pct == 100.0, "Second copy did not restore its fresh wear")
	check(c.vehicles[second].fuel == 100.0, "Second copy was not filled on its first switch")
	c.vehicles[first].fuel = 37.0
	c.activate(first)
	check(c.vehicles[first].fuel == 37.0, "Re-activating refilled a partially full tank")
	c.free()


func _test_sell_resale() -> void:
	var c := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 100000.0
	check(c.resale("0") == 0, "Starter has a resale value")
	check(c.resale("missing") == 0, "Unknown id has a resale value")
	check(not c.sell("0", money), "Starter was sold")
	check(not c.sell("missing", money), "Unknown id was sold")
	var price: int = c.vehicle_price(4)
	var first: String = c.acquire(4, "", money)
	var second: String = c.acquire(4, "", money)
	check(c.resale(first) == roundi(price * 0.6), "Fresh copy resale is not 60%% of base price")
	c.activate(first)
	check(not c.sell(first, money), "Active vehicle was sold while driven")
	c.hull_health_pct = 50.0
	c.tire_health_pct = 50.0
	c.activate(second)
	check(c.vehicles[first].hull == 50.0, "Wear was not stored before the resale check")
	c.activate(first)
	check(c.resale(first) == roundi(price * 0.6 * (50.0 + 50.0) / 200.0), "Damaged copy resale did not adjust for condition")
	var before: float = money.rubles
	check(c.sell(second, money), "Parked copy was not sold")
	check(not c.vehicles.has(second), "Sold copy remained in the garage")
	check(is_equal_approx(money.rubles, before + c.vehicle_price(4) * 0.6), "Sale did not credit the resale value")
	c.free()


func _test_parts() -> void:
	var c := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 90000
	var first := c.acquire(4, "sestroretsk_garage", money)
	var second := c.acquire(4, "gsk_u_deda", money)
	c.activate(first)
	check(c.repaint({"cab": {"color": "097a78", "finish": "gloss"}}, money), "Paint purchase failed")
	c.activate(second)
	check(c.fitted().is_empty() and c.paint_cost({"cab": {"color": "097a78", "finish": "gloss"}}) > 0, "Copies share parts")
	check(c.parked_parts(first).get("paint", {}).has("cab"), "Parked paint missing")
	c.from_save_dict(JSON.parse_string(JSON.stringify(c.to_save_dict())))
	c.activate(first)
	check(c.fitted().get("paint", {}).has("cab"), "Paint lost after load")
	c.activate("0")
	c.sell(first, money)
	c.sell(second, money)
	check(not c.is_vehicle_unlocked(4), "Sold model still unlocked")
	c.free()


func _test_save_load() -> void:
	var c := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 100000.0
	var first: String = c.acquire(4, "", money)
	var second: String = c.acquire(3, "zelenogorsk", money)
	c.activate(first)
	c.hull_health_pct = 62.0
	c.tire_health_pct = 71.0
	c.vehicles[first].km = 2345.6
	c.vehicles[first].fuel = 42.0
	var saved: Dictionary = JSON.parse_string(JSON.stringify(c.to_save_dict()))
	var loaded := CareerManager.new()
	loaded.from_save_dict(saved)
	check(loaded.vehicles.has(first) and loaded.vehicles.has(second) and loaded.vehicles.has("0"), "Instances lost on round-trip")
	check(loaded.active_id == first and loaded.vehicles[first].model == 4, "Active instance lost on round-trip")
	check(is_equal_approx(loaded.hull_health_pct, 62.0) and is_equal_approx(loaded.tire_health_pct, 71.0), "Active wear lost on round-trip")
	check(is_equal_approx(loaded.vehicles[first].km, 2345.6) and is_equal_approx(loaded.vehicles[first].fuel, 42.0), "Mileage or fuel lost on round-trip")
	check(loaded.vehicles[second].depot == "zelenogorsk", "Depot lost on round-trip")
	c.free()
	loaded.free()


func _test_migration() -> void:
	var c := CareerManager.new()
	c.from_save_dict({"unlocked_vehicles": [0, 3, 6], "hull_health_pct": 60, "tire_health_pct": 45})
	check(c.vehicles.size() == 3, "Old save did not migrate one instance per unlocked model")
	check(c.vehicles["0"].model == 0 and c.vehicles["0"].hull == 60.0 and c.vehicles["0"].tires == 45.0, "Migrated starter lost the saved wear")
	check(c.active_id == "0" and c.tuning_vehicle == 0, "Migration did not default to the starter")
	var migrated_models := []
	for id in c.vehicles:
		if id != "0":
			migrated_models.append(c.vehicles[id].model)
	migrated_models.sort()
	check(migrated_models == [3, 6], "Migrated instances do not match unlocked models")
	check(c.is_vehicle_unlocked(3) and c.is_vehicle_unlocked(6), "Migration did not keep models unlocked")
	c.free()
