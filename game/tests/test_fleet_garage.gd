extends SceneTree
## Проверяет доступ к последней строке гаража и выбор без покупки в режиме F9.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var truck := TruckController.new()
	root.add_child(truck)
	truck.freeze = true
	truck.world = WorldBuilder.new()
	truck.world.load_data()
	var career := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 50000
	var ui := DispatchUI.new()
	ui.career = career
	ui.truck = truck
	ui.economy = money
	root.add_child(ui)
	ui._tab = 1
	ui.set_open(true)
	for i in 4:
		await process_frame
	var headings := ui._rows.find_children("*", "Label", true, false)
	_check(headings.any(func(label): return label.text == "АВТОПАРК · 21 МОДЕЛЬ"), "Garage heading omits the 21st model")
	var buttons := ui._rows.find_children("*", "Button", true, false)
	var last := buttons.back() as Button
	ui._scroll.ensure_control_visible(last)
	await process_frame
	_check(last.text == "КУПИТЬ" and not last.disabled, "Cannot buy the final model")
	_check(ui._scroll.get_global_rect().encloses(last.get_global_rect()), "Last button clipped by the garage viewport")
	last.pressed.emit()
	await process_frame
	_check(truck.current_vehicle_index == 20 and career.is_vehicle_unlocked(20) and money.rubles == 44300, "Last purchase did not reach the truck")
	_check(truck.vehicle_name == "ГАЗ-3309" and truck.drive_label == "4×2" and not truck.is_electric, "Incorrect GAZ-3309 powertrain")
	_check(truck.mass == 3350 and truck.max_speed_kmh == 95, "GAZ-3309 chassis differs from the specification")
	var cargo := CargoVisualizer.new()
	cargo.set_cargo("parts", 2000, truck)
	_check(cargo.visible and cargo.position.y >= 1.365 and truck.mass > 3350, "GAZ-3309 payload missing from flatbed")
	cargo.clear_cargo(truck)
	ui.debug_fleet_unlocked = true
	ui._refresh()
	await process_frame
	buttons = ui._rows.find_children("*", "Button", true, false)
	_check(buttons.back().text == "ВЫБРАТЬ" and buttons.size() >= 22, "Test mode hides the advertised truck")
	var demo := buttons[-3] as Button
	_check(demo.text == "ВЫБРАТЬ" and not demo.disabled, "Debug selection unavailable")
	demo.pressed.emit()
	await process_frame
	_check(truck.current_vehicle_index == 19 and not career.is_vehicle_unlocked(19) and money.rubles == 44300, "Debug vehicle charged or persisted")
	money.rubles = 41300
	ui._buy_upgrade("autopilot")
	_check("+8 ГБ" in ui._feedback.text, "Buyer of the autopilot is not told about the memory it needs")
	money.rubles = 41300
	career.owned_upgrades.assign(["ram_8gb"])
	ui._buy_upgrade("autopilot")
	_check(career.has_upgrade("autopilot") and "+8 ГБ" not in ui._feedback.text, "Owner of the memory is told to buy it again")
	career.oborbot_km = 7.4
	ui._refresh()
	var record := ui._rows.find_children("*", "Label", true, false).filter(func(label): return "стаж 7 из 20 км" in label.text)
	_check(not record.is_empty(), "Garage hides how far Oborbot has driven")
	await process_frame
	_check(record.all(func(label): return ui._scroll.get_global_rect().end.x >= label.get_global_rect().end.x), "Record of Oborbot is cut off by the garage edge")
	career.generated_contracts.assign([career._generate_job("trailer")])
	ui._select_tab(0)
	var labels := ui._rows.find_children("*", "Label", true, false)
	_check(labels.any(func(label): return "ТЯГАЧ" in label.text and "ПОЛУПРИЦЕП" in label.text), "Missing trailer requirement for alternative tractors")
	for online in [false, true]:
		var line := MikhaDialogue.new().pick_exchange("need_trailer", online).back() as Dictionary
		_check("полуприцеп" in line.text.to_lower(), "Cab advice omits the semi-trailer")
	ui.queue_free()
	truck.world.free()
	truck.queue_free()
	career.free()
	await process_frame
	print("Garage failures ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1
