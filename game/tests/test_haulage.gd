extends SceneTree
## Проверяет биржу заказов, на которой коллеги и водители возят настоящие грузы.

const Haulage := preload("res://scripts/haulage.gd")
const LanePath := preload("res://scripts/lane_path.gd")

var failures := 0


class Unit:
	var body := Node3D.new()
	var trip: LanePath = null
	var distance := 0.0
	var destination := ""


class Router:
	var deaf := 0.0

	func ask(from: Vector2, to: Vector2, heading: Vector2, offset: float, short: float, done: Callable, parking := LanePath.PARK_M) -> void:
		done.call(null if from.distance_to(to) < deaf else LanePath.new(PackedVector2Array([from, to]), heading, offset, short, false, parking))

	func step() -> void:
		pass


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_fresh_order_stays_on_the_board()
	_colleague_takes_an_old_order()
	_three_orders_stay_for_the_player()
	_accepted_order_is_never_taken()
	_race_order_is_never_taken()
	_viewer_order_is_never_taken()
	_heavy_order_stays_with_a_small_van()
	_taken_order_cannot_be_accepted()
	_board_names_who_took_the_order()
	_refresh_keeps_a_taken_order()
	_delivered_order_leaves_the_board()
	_delivery_counts_in_the_standings()
	_taken_order_survives_a_save()
	_order_of_an_unknown_driver_returns()
	_loaded_open_truck_shows_cargo()
	_unloaded_truck_rides_empty()
	_box_truck_hides_its_cargo()
	_truck_stopped_short_of_its_hub_loads_there()
	_order_without_a_route_is_not_taken_again()
	print("Haulage failures ", failures)
	quit(1 if failures else 0)


func _fresh_order_stays_on_the_board() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_wait(haulage, Haulage.AGE_S - 5.0)
	_check(career.taken_contracts().is_empty(), "Fresh order was snatched at once")
	_close(haulage)


func _colleague_takes_an_old_order() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	_check(career.taken_contracts().size() == 1, "Nobody took an old order")
	_close(haulage)


func _three_orders_stay_for_the_player() -> void:
	var career := _career(4)
	var haulage := _haulage(career, ["sharynin", "karpyza", "konkin"])
	_age(haulage)
	_check(career.generated_contracts.size() - career.taken_contracts().size() == 3, "Player is left with fewer than three orders")
	_close(haulage)


func _accepted_order_is_never_taken() -> void:
	var career := _career(1)
	career.accept_contract(career.generated_contracts[0].id)
	_offer(career, 4, "trailer")
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	_check(career.taken_contracts().is_empty(), "Colleague took the order the player accepted")
	_close(haulage)


func _race_order_is_never_taken() -> void:
	var career := _career(6, "race")
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	_check(career.taken_contracts().is_empty(), "Colleague hauled the player's race")
	_close(haulage)


func _viewer_order_is_never_taken() -> void:
	var career := _career(3, "trailer")
	career.offer_viewer_job("Заказ соседа")
	career.generated_contracts[-1].from_poi = "kronstadt"
	career.generated_contracts[-1].to_poi = "bronka"
	career.generated_contracts[-1].weight_kg = 700
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	_check(career.taken_contracts().is_empty(), "Colleague took a viewer's order from the player")
	_close(haulage)


func _heavy_order_stays_with_a_small_van() -> void:
	var career := _career(6, "heavy")
	var haulage := _haulage(career, ["galina"], 5)
	_age(haulage)
	_check(career.taken_contracts().is_empty(), "Small van took a load it cannot carry")
	_close(haulage)


func _taken_order_cannot_be_accepted() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	_check(not career.accept_contract(career.taken_contracts()[0].id), "Player accepted a taken order")
	_close(haulage)


func _board_names_who_took_the_order() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	_check(String(career.taken_contracts()[0].status).begins_with("Забрал Шарынин"), "Board does not say who took the order")
	_close(haulage)


func _refresh_keeps_a_taken_order() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	career.refresh_exchange()
	_check(career.taken_contracts().size() == 1, "Refreshing the board lost a taken order")
	_close(haulage)


func _delivered_order_leaves_the_board() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	var id: String = career.taken_contracts()[0].id
	_drive(haulage)
	_check(not career.generated_contracts.any(func(job: Dictionary) -> bool: return job.id == id), "Delivered order stays on the board")
	_close(haulage)


func _delivery_counts_in_the_standings() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	var before: int = career.rivals[0].deliveries
	_drive(haulage)
	career.update_clock(12.0, 0.1)
	_check(career.rivals[0].deliveries == before + 1, "Delivery is not counted for the colleague")
	_close(haulage)


func _taken_order_survives_a_save() -> void:
	var career := _career(6)
	var haulage := _haulage(career, ["sharynin"])
	_age(haulage)
	var loaded := CareerManager.new()
	loaded.from_save_dict(JSON.parse_string(JSON.stringify(career.to_save_dict())))
	_check(loaded.taken_contracts().size() == 1, "Loaded save forgot the taken order")
	loaded.free()
	_close(haulage)


func _order_of_an_unknown_driver_returns() -> void:
	var career := _career(6)
	career.take_order(career.generated_contracts[0].id, "nobody", "Забрал никто")
	var haulage := _haulage(career, ["sharynin"])
	haulage.step(0.1)
	_check(career.taken_contracts().is_empty(), "Order of a vanished driver stays taken")
	_close(haulage)


func _loaded_open_truck_shows_cargo() -> void:
	var haulage := _haulage(_career(0), ["sharynin"], 3)
	_drive(haulage, 1)
	_check(_cargo(haulage) != null and _cargo(haulage).visible, "Loaded open truck rides with an empty bed")
	_close(haulage)


func _unloaded_truck_rides_empty() -> void:
	var haulage := _haulage(_career(0), ["sharynin"], 3)
	_drive(haulage)
	_check(not _cargo(haulage).visible, "Unloaded truck still carries the cargo")
	_close(haulage)


func _box_truck_hides_its_cargo() -> void:
	var haulage := _haulage(_career(0), ["sharynin"], 2)
	_check(not _cargo(haulage).visible, "Load sticks out of a box body")
	_close(haulage)


func _truck_stopped_short_of_its_hub_loads_there() -> void:
	var router := Router.new()
	router.deaf = 150.0
	var haulage := _haulage(_career(0), ["sharynin"], 2, router)
	_wait(haulage, 2.0)
	var carrier := haulage.carriers[0]
	var hub: Vector2 = CareerManager.HUB_XZ[carrier.to]
	carrier.unit.distance = carrier.unit.trip.length()
	carrier.unit.body.position = Vector3(hub.x + 100.0, 0.0, hub.y)
	_wait(haulage, Haulage.UNLOAD_S + Haulage.LOAD_S + 5.0)
	_check(carrier.loaded, "Truck waits forever for a route to where it stands")
	_close(haulage)


func _order_without_a_route_is_not_taken_again() -> void:
	var router := Router.new()
	var haulage := _haulage(_career(6), ["sharynin"], 2, router)
	_wait(haulage, Haulage.AGE_S + 5.0)
	router.deaf = INF
	_drive(haulage, 1)
	_wait(haulage, 120.0)
	_check(haulage.orders_taken == 1, "Unreachable order is taken over and over")
	_close(haulage)


func _career(count: int, kind := "normal") -> CareerManager:
	var career := CareerManager.new()
	_offer(career, count, kind)
	return career


func _offer(career: CareerManager, count: int, kind: String) -> void:
	for i in count:
		var job := career._generate_job(kind)
		job.from_poi = "kronstadt"
		job.to_poi = "bronka"
		job.weight_kg = 6000 if kind == "heavy" else 700
		career.generated_contracts.append(job)


func _haulage(career: CareerManager, ids: Array, model := 2, router := Router.new()) -> Haulage:
	var places := func(id: String) -> Vector3:
		var spot: Vector2 = CareerManager.HUB_XZ[id]
		return Vector3(spot.x, 0.0, spot.y)
	var haulage := Haulage.new(career, places, router)
	root.add_child(haulage)
	haulage.set_physics_process(false)
	for id: String in ids:
		var unit := Unit.new()
		unit.body.position = places.call("sestroretsk_garage")
		haulage.add_child(unit.body)
		haulage.enlist(id, unit, model, true)
	return haulage


func _age(haulage: Haulage) -> void:
	_wait(haulage, Haulage.AGE_S + 5.0)
	_drive(haulage, 2)


func _wait(haulage: Haulage, seconds: float) -> void:
	for i in int(seconds):
		haulage.step(1.0)


func _drive(haulage: Haulage, stops := 2) -> void:
	for stop in stops:
		for carrier in haulage.carriers:
			if carrier.unit.trip != null:
				carrier.unit.distance = carrier.unit.trip.length()
				var end: Vector2 = carrier.unit.trip.point(carrier.unit.distance)
				carrier.unit.body.position = Vector3(end.x, 0.0, end.y)
		_wait(haulage, Haulage.UNLOAD_S + 5.0)


func _cargo(haulage: Haulage) -> CargoVisualizer:
	for child in haulage.carriers[0].unit.body.get_children():
		if child is CargoVisualizer:
			return child
	return null


func _close(haulage: Haulage) -> void:
	haulage.career.free()
	haulage.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
