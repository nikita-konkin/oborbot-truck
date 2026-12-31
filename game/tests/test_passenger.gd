extends SceneTree
## Проверяет, что Миха засыпает без дела, просыпается от любой клавиши, а медаль за рейс без рук даётся только за честный рейс.

const Passenger := preload("res://scripts/passenger.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_dozes_off_without_a_key()
	_wakes_up_from_a_key()
	_earns_nothing_for_a_short_trip()
	_earns_nothing_with_hands_on_the_wheel()
	_earns_nothing_for_a_trip_from_a_saved_game()
	await _gets_the_medal_for_a_trip_without_hands()
	print("Passenger failures %d" % failures)
	quit(1 if failures else 0)


func _dozes_off_without_a_key() -> void:
	var passenger := Passenger.new()
	passenger.ride(73.0, 910.0, false)
	_check(passenger.asleep(), "Mikha does not fall asleep with nothing to do")


func _wakes_up_from_a_key() -> void:
	var passenger := Passenger.new()
	passenger.ride(73.0, 910.0, false)
	passenger.ride(0.1, 1.0, true)
	_check(not passenger.asleep(), "Mikha does not wake up from a key")


func _earns_nothing_for_a_short_trip() -> void:
	var passenger := Passenger.new()
	passenger.depart()
	passenger.ride(31.0, 370.0, false)
	_check(not passenger.rested(), "Mikha did not ride far enough for a medal")


func _earns_nothing_with_hands_on_the_wheel() -> void:
	var passenger := Passenger.new()
	passenger.depart()
	passenger.ride(170.0, 2300.0, false)
	passenger.drive(85.0)
	_check(not passenger.rested(), "Mikha did not keep his hands off the wheel")


func _earns_nothing_for_a_trip_from_a_saved_game() -> void:
	var passenger := Passenger.new()
	passenger.ride(170.0, 2300.0, false)
	_check(not passenger.rested(), "Mikha did not start the trip in this game")


func _gets_the_medal_for_a_trip_without_hands() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	game._on_story_stage_changed({"title": "Рейс с кефиром", "cargo_kind": "parts", "weight_kg": 730}, "LOADED")
	game.passenger.ride(170.0, 2300.0, false)
	game._on_story_completed({"title": "Рейс с кефиром", "index": 3}, 370)
	_check(game.achievements.is_unlocked("hands_off"), "Trip without hands on the wheel brings no medal")


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
