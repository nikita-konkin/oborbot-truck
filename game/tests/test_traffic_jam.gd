extends SceneTree
## Проверяет, что встречные грузовики на перекрёстке не стоят вечно.

var failures := 0


func _init() -> void:
	_ring_of_waiting_trucks_is_a_deadlock()
	_queue_behind_a_standing_truck_is_not()
	_tail_of_a_ring_waits_its_turn()
	print("Traffic jam failures ", failures)
	quit(1 if failures else 0)


func _ring_of_waiting_trucks_is_a_deadlock() -> void:
	var traffic := TrafficManager.new()
	var cars := _cars([1, 2, 0])
	_check(traffic._deadlocked(cars[0]), "Trucks waiting for each other stand forever")
	traffic.free()
	_part(cars)


func _queue_behind_a_standing_truck_is_not() -> void:
	var traffic := TrafficManager.new()
	var cars := _cars([1, 2, -1])
	_check(not traffic._deadlocked(cars[0]), "Queued truck drives through the one ahead")
	traffic.free()
	_part(cars)


func _tail_of_a_ring_waits_its_turn() -> void:
	var traffic := TrafficManager.new()
	var cars := _cars([1, 2, 1])
	_check(not traffic._deadlocked(cars[0]), "Truck outside the ring pushes into it")
	traffic.free()
	_part(cars)


func _cars(blockers: Array) -> Array:
	var cars := blockers.map(func(_blocker: int) -> TrafficManager.Vehicle: return TrafficManager.Vehicle.new())
	for i in blockers.size():
		cars[i].blocker = cars[blockers[i]] if blockers[i] >= 0 else null
	return cars


func _part(cars: Array) -> void:
	for car: TrafficManager.Vehicle in cars:
		car.blocker = null


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
