extends SceneTree
## Проверяет, что щит гаража и физика считают по одним числам.

const Stats := preload("res://scripts/vehicle_stats.gd")
const Board := preload("res://scripts/stats_panel.gd")
const Workshop := preload("res://scripts/workshop.gd")

var failures := 0
var truck: TruckController


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	truck = TruckController.new()
	root.add_child(truck)
	await process_frame
	_speed_on_the_board_is_the_speed_of_the_truck()
	_pull_on_the_board_is_the_force_of_the_engine()
	_brakes_on_the_board_are_the_brake_force()
	_springs_on_the_board_are_the_spring_stiffness()
	_grip_on_the_board_is_the_grip_on_ice()
	_auxiliary_tank_cuts_fuel_use()
	_paint_changes_no_number()
	_panel_writes_the_present_and_the_tried_value()
	_panel_paints_a_gain_green()
	_panel_paints_a_loss_red()
	_lower_fuel_use_counts_as_a_gain()
	await _workshop_compares_the_tried_part()
	print("Vehicle stats failures ", failures)
	quit(1 if failures else 0)


func _speed_on_the_board_is_the_speed_of_the_truck() -> void:
	truck.apply_tuning({"gearbox": 2, "wheels": 2})
	_check(is_equal_approx(Stats.new(0, {"gearbox": 2, "wheels": 2}).value("speed"), truck.max_speed_kmh), "Board speed does not match the truck")


func _pull_on_the_board_is_the_force_of_the_engine() -> void:
	truck.apply_tuning({})
	var stock := truck.engine_force
	truck.apply_tuning({"engine": 2, "gearbox": 1})
	_check(is_equal_approx(Stats.new(0, {"engine": 2, "gearbox": 1}).value("pull"), truck.engine_force / stock * 100.0), "Board pull does not match the engine")


func _brakes_on_the_board_are_the_brake_force() -> void:
	truck.apply_tuning({})
	var stock := truck.brake_force
	truck.apply_tuning({"brakes": 2})
	_check(is_equal_approx(Stats.new(0, {"brakes": 2}).value("brakes"), truck.brake_force / stock * 100.0), "Board brakes do not match the truck")


func _springs_on_the_board_are_the_spring_stiffness() -> void:
	truck.apply_tuning({})
	var stock := truck.suspension_stiffness
	truck.apply_tuning({"suspension": 1})
	_check(is_equal_approx(Stats.new(0, {"suspension": 1}).value("springs"), truck.suspension_stiffness / stock * 100.0), "Board stiffness does not match the springs")


func _grip_on_the_board_is_the_grip_on_ice() -> void:
	truck.surface = "OPEN_ICE"
	truck.apply_tuning({})
	var stock := float(truck._surface_params().grip)
	truck.apply_tuning({"wheels": 1})
	_check(is_equal_approx(Stats.new(0, {"wheels": 1}).value("grip"), float(truck._surface_params().grip) / stock * 100.0), "Board grip does not match the tyres")


func _auxiliary_tank_cuts_fuel_use() -> void:
	_check(Stats.new(0, {"aux_tank": 1}).value("fuel") < Stats.new(0, {}).value("fuel"), "Auxiliary tank does not cut fuel use")


func _paint_changes_no_number() -> void:
	_check(Stats.new(4, {"paint": {"cab": {"color": "ff0000", "finish": "gloss"}}}).values() == Stats.new(4, {}).values(), "Paint changes a number")


func _panel() -> Board:
	var panel := Board.new()
	root.add_child(panel)
	return panel


func _panel_writes_the_present_and_the_tried_value() -> void:
	var panel := _panel()
	panel.compare(0, {}, {"engine": 1})
	_check(panel.text("pull") == "100 % → 115 %  +15", "Board does not show the change of pull")
	panel.free()


func _panel_paints_a_gain_green() -> void:
	var panel := _panel()
	panel.compare(0, {}, {"engine": 1})
	_check(panel.tint("pull") == Board.GOOD, "Gain is not green")
	panel.free()


func _panel_paints_a_loss_red() -> void:
	var panel := _panel()
	panel.compare(0, {}, {"gearbox": 2})
	_check(panel.tint("pull") == Board.BAD, "Loss is not red")
	panel.free()


func _lower_fuel_use_counts_as_a_gain() -> void:
	var panel := _panel()
	panel.compare(0, {}, {"aux_tank": 1})
	_check(panel.tint("fuel") == Board.GOOD, "Saved fuel is not green")
	panel.free()


func _workshop_compares_the_tried_part() -> void:
	var career := CareerManager.new()
	var shop := Workshop.new(career, EconomyState.new())
	root.add_child(shop)
	await process_frame
	shop._select("engine")
	shop._preview(2)
	_check(shop._board.text("pull") == "100 % → 130 %  +30", "Workshop does not compare the tried part")
	shop.close()
	await process_frame
	career.free()


func _check(passed: bool, failure: String) -> void:
	if not passed:
		failures += 1
		push_error(failure)
