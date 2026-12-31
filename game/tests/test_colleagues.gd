extends SceneTree
## Проверяет, что коллега в беде не занят одновременно другими делами.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_stranded_friend_brings_no_fuel()
	_stranded_friend_tows_nobody()
	_another_friend_steps_in()
	_offended_colleague_brings_no_fuel()
	_stranded_colleague_keeps_off_the_air()
	_busy_colleague_sends_no_sos()
	_recovered_colleague_is_free_again()
	_empty_tank_cannot_help_with_fuel()
	_shared_fuel_leaves_the_tank()
	_first_sos_waits_four_minutes()
	_later_sos_delays_are_rare_and_seeded()
	_only_nearby_free_driver_calls()
	_sos_waits_for_clear_sky()
	_sos_expires_after_four_minutes()
	_sos_expires_past_four_thousand_metres()
	_sos_label_hides_past_120_metres()
	print("Colleague failures ", failures)
	quit(1 if failures else 0)


func _stranded_friend_brings_no_fuel() -> void:
	var story := _story("galina", {"galina": 43})
	_check(story.request_fuel_rescue(EconomyState.new()).rescuer != "Прекрасная Галина", "Stranded Galina brought the fuel")
	story.free()


func _stranded_friend_tows_nobody() -> void:
	var story := _story("karpyza", {"karpyza": 61})
	_check(story.friendly_rescuer_name() == "", "Stranded friend came to tow")
	story.free()


func _another_friend_steps_in() -> void:
	var story := _story("galina", {"galina": 71, "konkin": 27})
	_check(story.request_fuel_rescue(EconomyState.new()).rescuer == "Никита Конкин", "Free friend did not replace the stranded one")
	story.free()


func _offended_colleague_brings_no_fuel() -> void:
	var story := _story("", {"sharynin": -57, "karpyza": -44, "konkin": 7, "galina": -31})
	var career := CareerManager.new()
	career.player_rating = 0.97
	_check(story.request_fuel_rescue(EconomyState.new(), career).rescuer == "Никита Конкин", "Offended colleague brought free fuel")
	story.free()
	career.free()


func _stranded_colleague_keeps_off_the_air() -> void:
	var story := _story("galina", {})
	var voices: Array[String] = []
	story.transmission.connect(func(id: String, _clip: String, _name: String, _text: String): voices.append(id))
	for i in 9:
		story._chatter_left = 0.0
		story.step(0.1, Vector3.ZERO, 0.0, null, null)
	_check(voices.size() == 9 and "galina" not in voices, "Stranded colleague chatted on the air")
	story.free()


func _busy_colleague_sends_no_sos() -> void:
	var rivals := _rivals()
	rivals.busy = func() -> Array: return ["galina", "sharynin"]
	rivals._next_sos_idx = 3
	rivals.trigger_sos()
	_check(rivals.stranded_id() == "karpyza", "Busy colleague asked for help")
	rivals.free()


func _recovered_colleague_is_free_again() -> void:
	var rivals := _rivals()
	rivals.trigger_sos(2)
	rivals.recover("konkin")
	_check(rivals.stranded_id() == "", "Recovered colleague is still stranded")
	rivals.free()


func _empty_tank_cannot_help_with_fuel() -> void:
	var rivals := _rivals()
	var money := EconomyState.new()
	money.fuel_pct = 3.0
	rivals.trigger_sos(3)
	_check(rivals.try_help_nearest(Vector3.ZERO, money, null).is_empty(), "Empty tank shared its fuel")
	rivals.free()


func _shared_fuel_leaves_the_tank() -> void:
	var rivals := _rivals()
	var money := EconomyState.new()
	money.fuel_pct = 64.0
	rivals.trigger_sos(3)
	rivals.try_help_nearest(Vector3.ZERO, money, null)
	_check(money.fuel_pct < 64.0, "Shared fuel did not leave the tank")
	rivals.free()


func _first_sos_waits_four_minutes() -> void:
	var rivals := _rivals(_seeded(42))
	var player := _player()
	rivals.player = player
	rivals.step(RivalEvents.SOS_FIRST_S - 1.0, true)
	var early: bool = rivals.stranded_id() == ""
	rivals.step(2.0, true)
	_check(early and rivals.stranded_id() != "", "First SOS came before four minutes or never came")
	player.free()
	rivals.free()


func _later_sos_delays_are_rare_and_seeded() -> void:
	var first := _rivals(_seeded(12345))
	var second := _rivals(_seeded(12345))
	var delays: Array[float] = []
	var repeat: Array[float] = []
	for attempt in 200:
		first.trigger_sos(0)
		first.recover("sharynin")
		delays.append(first._sos_timer)
		second.trigger_sos(0)
		second.recover("sharynin")
		repeat.append(second._sos_timer)
	var bounded := delays.all(func(delay: float) -> bool: return delay >= 420.0 and delay <= 660.0)
	_check(bounded and delays == repeat and delays.min() != delays.max(), "Next SOS wait is not a seeded 7-11 minute range")
	first.free()
	second.free()


func _only_nearby_free_driver_calls() -> void:
	var rivals := _rivals(_seeded(7))
	var player := _player()
	rivals.player = player
	for unit in rivals._units:
		unit.body.global_position = Vector3(9000.0, 0.0, 0.0)
	var calls: Array[String] = []
	rivals.sos_announced.connect(func(id: String, _driver: String, _company: String, _pos: Vector3, _prompt: String) -> void: calls.append(id))
	rivals._sos_timer = 0.0
	rivals.step(0.1, true)
	var silent: bool = rivals.stranded_id() == "" and calls.is_empty() and rivals._sos_timer > 0.0
	rivals._units[1].body.global_position = Vector3(2499.0, 0.0, 0.0)
	rivals._sos_timer = 0.0
	rivals.step(0.1, true)
	_check(silent and rivals.stranded_id() == "karpyza" and calls == ["karpyza"], "Far colleague was called or near one was missed")
	rivals.recover("karpyza")
	rivals._units[1].body.global_position = Vector3(2501.0, 0.0, 0.0)
	rivals._units[0].body.global_position = Vector3(2500.0, 0.0, 0.0)
	rivals._sos_timer = 0.0
	rivals.step(0.1, true)
	var edge: bool = rivals.stranded_id() == "sharynin"
	rivals.recover("sharynin")
	rivals.trigger_sos(2)
	_check(edge and rivals.stranded_id() == "konkin", "Distance boundary or direct trigger failed")
	player.free()
	rivals.free()


func _sos_waits_for_clear_sky() -> void:
	var rivals := _rivals(_seeded(9))
	var player := _player()
	rivals.player = player
	rivals.step(RivalEvents.SOS_FIRST_S * 2.0, false)
	var paused: bool = rivals.stranded_id() == "" and is_equal_approx(rivals._sos_timer, RivalEvents.SOS_FIRST_S)
	rivals.step(RivalEvents.SOS_FIRST_S - 0.5, true)
	var early: bool = rivals.stranded_id() == ""
	rivals.step(1.0, true)
	_check(paused and early and rivals.stranded_id() != "", "SOS was not deferred until a free moment")
	player.free()
	rivals.free()


func _sos_expires_after_four_minutes() -> void:
	var rivals := _rivals(_seeded(11))
	var player := _player()
	rivals.player = player
	var expired: Array[String] = []
	var helped: Array[String] = []
	rivals.sos_expired.connect(func(id: String) -> void: expired.append(id))
	rivals.sos_completed.connect(func(id: String, _driver: String, _rep: int, _reward: int) -> void: helped.append(id))
	rivals.trigger_sos(0)
	rivals.step(RivalEvents.SOS_LIFETIME_S - 1.0, true)
	var waiting: bool = rivals.stranded_id() == "sharynin" and expired.is_empty()
	rivals.step(2.0, true)
	var quiet: bool = rivals.stranded_id() == "" and expired == ["sharynin"] and helped.is_empty()
	var released: bool = not rivals._units[0].is_sos and rivals._sos_timer >= 420.0 and rivals._sos_timer <= 660.0
	_check(waiting and quiet and released, "SOS did not expire quietly after four minutes")
	player.free()
	rivals.free()


func _sos_expires_past_four_thousand_metres() -> void:
	var rivals := _rivals(_seeded(13))
	var player := _player()
	rivals.player = player
	var expired: Array[String] = []
	rivals.sos_expired.connect(func(id: String) -> void: expired.append(id))
	rivals.trigger_sos(0)
	player.global_position = Vector3(3900.0, 0.0, 0.0)
	rivals.step(1.0, true)
	var near: bool = rivals.stranded_id() == "sharynin"
	player.global_position = Vector3(4001.0, 0.0, 0.0)
	rivals.step(0.1, true)
	_check(near and rivals.stranded_id() == "" and expired == ["sharynin"], "SOS did not expire past 4000 m")
	player.free()
	rivals.free()


func _sos_label_hides_past_120_metres() -> void:
	var rivals := _rivals(_seeded(15))
	var label := Label3D.new()
	rivals.add_child(label)
	rivals._units[0].ar_label = label
	rivals.trigger_sos(0)
	var near: bool = label.visibility_range_end <= 120.0 and "[SOS]" in label.text
	rivals.recover("sharynin")
	_check(near and label.visibility_range_end > 120.0, "SOS label stayed visible farther than 120 m")
	rivals.free()


func _seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func _player() -> TruckController:
	var player := TruckController.new()
	root.add_child(player)
	player.freeze = true
	player.global_position = Vector3.ZERO
	return player


func _story(stranded: String, reputation: Dictionary) -> StoryDirector:
	var story := StoryDirector.new()
	for id: String in reputation:
		story.reputation[id] = reputation[id]
	story.stranded = func() -> String: return stranded
	return story


func _rivals(rng: RandomNumberGenerator = null) -> RivalEvents:
	var rivals := RivalEvents.new(rng)
	root.add_child(rivals)
	rivals.set_physics_process(false)
	for spec in RivalEvents.RIVAL_SPECS:
		var unit := RivalEvents.RivalUnit.new()
		unit.id = spec.id
		unit.driver = spec.driver
		unit.body = Node3D.new()
		rivals.add_child(unit.body)
		rivals._units.append(unit)
	return rivals


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
