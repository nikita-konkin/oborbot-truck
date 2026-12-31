extends SceneTree
## Проверяет, что защита бампера и экспедиционный обвес смягчают удары.

const Stats := preload("res://scripts/vehicle_stats.gd")
const JOLT := 29.0

var failures := 0


func _init() -> void:
	_bare_truck_takes_the_whole_blow()
	_bumper_guard_takes_a_fifth_off_hull_damage()
	_expedition_kit_takes_two_fifths_off_hull_damage()
	_bumper_guard_spares_the_cargo()
	_expedition_kit_spares_more_cargo()
	_fragile_cargo_is_spared_in_the_same_share()
	_board_shows_hull_protection()
	_board_shows_cargo_protection()
	print("Guard failures ", failures)
	quit(1 if failures else 0)


func _career(body: int, fragile := false) -> CareerManager:
	var career := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 50000
	career.fit("body", body, money)
	career.contract_stage = "DELIVERY"
	career.active_contract = {"fragile": fragile}
	career.apply_wear_and_impact(0.0, 0.0, "HIGHWAY", JOLT)
	return career


func _hull_lost(body: int) -> float:
	var career := _career(body)
	var lost := 100.0 - career.hull_health_pct
	career.free()
	return lost


func _cargo_lost(body: int, fragile := false) -> float:
	var career := _career(body, fragile)
	var lost := 100.0 - career.cargo_integrity
	career.free()
	return lost


func _bare_truck_takes_the_whole_blow() -> void:
	_check(is_equal_approx(_hull_lost(0), 20.0), "Bare truck does not take the whole blow")


func _bumper_guard_takes_a_fifth_off_hull_damage() -> void:
	_check(is_equal_approx(_hull_lost(1), 16.0), "Bumper guard does not take a fifth off hull damage")


func _expedition_kit_takes_two_fifths_off_hull_damage() -> void:
	_check(is_equal_approx(_hull_lost(2), 12.0), "Expedition kit does not take two fifths off hull damage")


func _bumper_guard_spares_the_cargo() -> void:
	_check(is_equal_approx(_cargo_lost(1), 30.0 * 0.85), "Bumper guard does not spare the cargo")


func _expedition_kit_spares_more_cargo() -> void:
	_check(is_equal_approx(_cargo_lost(2), 30.0 * 0.70), "Expedition kit does not spare the cargo")


func _fragile_cargo_is_spared_in_the_same_share() -> void:
	_check(is_equal_approx(_cargo_lost(2, true), 48.0 * 0.70), "Fragile cargo is not spared in the same share")


func _board_shows_hull_protection() -> void:
	_check(is_equal_approx(Stats.new(0, {"body": 2}).value("hull"), 40.0), "Board does not show hull protection")


func _board_shows_cargo_protection() -> void:
	_check(is_equal_approx(Stats.new(0, {"body": 1}).value("cargo"), 15.0), "Board does not show cargo protection")


func _check(passed: bool, failure: String) -> void:
	if not passed:
		failures += 1
		push_error(failure)
