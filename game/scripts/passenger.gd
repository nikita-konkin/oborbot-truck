extends RefCounted
## Mikha while Oborbot drives. With nothing to do he falls asleep, and any key
## wakes him up. He also remembers whose hands moved the truck since the cargo
## was loaded, because a trip driven by Oborbot alone earns a medal.

const NAP_S := 45.0
const TRIP_M := 1000.0
const HANDS_M := 20.0

var _still := 0.0
var _ridden := 0.0
var _driven := INF


func depart() -> void:
	_ridden = 0.0
	_driven = 0.0


func ride(delta: float, metres: float, stirred: bool) -> void:
	_still = 0.0 if stirred else _still + delta
	_ridden += metres


func drive(metres: float) -> void:
	_still = 0.0
	_driven += metres


func asleep() -> bool:
	return _still > NAP_S


func rested() -> bool:
	return _ridden > TRIP_M and _driven < HANDS_M
