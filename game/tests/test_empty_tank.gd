extends SceneTree
## Проверяет, что дополнительный бак экономит топливо, но не наполняет пустой бак на ходу.

var failures := 0


func _init() -> void:
	_check(_left(0.0) == 0.0, "Auxiliary tank does not leave an empty tank empty")
	_check(_left(41.7) > _left(41.7, false), "Auxiliary tank does not save fuel on the move")
	print("Empty tank failures %d" % failures)
	quit(1 if failures else 0)


func _left(fuel: float, spare: bool = true) -> float:
	var economy := EconomyState.new()
	var truck := TruckController.new()
	var weather := WeatherSystem.new()
	economy.fuel_pct = fuel
	truck.throttle_load = 0.93
	for tick in 60:
		economy.consume_tick(1.0 / 60.0, truck.throttle_load, false)
		weather.step(1.0 / 60.0, null, truck, economy, spare)
	truck.free()
	weather.free()
	return economy.fuel_pct


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		printerr("FAILED ", message)
