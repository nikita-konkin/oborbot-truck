extends RefCounted
## Паспортные цифры машины с данным оборудованием, по тем же коэффициентам, что и физика.

const Parts := preload("res://scripts/parts.gd")
const CLEARANCE_CM := [27, 17, 25, 40, 30, 22, 17, 26, 27, 20, 24, 18, 31, 33, 39, 36, 20, 29, 22, 22, 26, 23]

var _values: Dictionary


func _init(index: int, installed: Dictionary) -> void:
	var ratios := Parts.ratios(installed, index)
	_values = {
		"speed": TruckController.VEHICLES[index].max_kmh * ratios.speed,
		"pull": ratios.pull * 100.0,
		"brakes": ratios.brakes * 100.0,
		"springs": ratios.springs * 100.0,
		"clearance": CLEARANCE_CM[index] + ratios.lift * 100.0,
		"hull": (1.0 - ratios.hull) * 100.0,
		"cargo": (1.0 - ratios.cargo) * 100.0,
		"grip": ratios.grip * 100.0,
		"fuel": (1.0 - ratios.recovery / (EconomyState.IDLE_BURN + EconomyState.LOAD_BURN)) * 100.0,
	}


func value(key: String) -> float:
	return _values[key]


func values() -> Dictionary:
	return _values.duplicate()
