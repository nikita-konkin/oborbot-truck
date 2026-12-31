extends SceneTree
## Проверяет знакомых по рации: Саню, Владимира, Сергея и Алексея.

const PEOPLE := {"sanya": "Саня", "vladimir": "Владимир", "sergey": "Сергей", "alexey": "Алексей"}

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	for id: String in PEOPLE:
		_check(game.hud.get_speaker_avatar(PEOPLE[id]) != null, "%s has no portrait beside the words" % id)
		_check(CareerManager.INITIAL_RIVALS.all(func(rival: Dictionary) -> bool: return rival.id != id), "%s is not kept out of the rivals" % id)
	_every_line_is_voiced()
	_vladimir_waits_for_oborbot()
	_sanya_gets_no_answer_from_a_switched_off_oborbot()
	_every_client_can_be_served_twice()
	_scratch_does_not_ruin_the_delivery()
	print("Radio contact failures ", failures)
	quit(1 if failures else 0)


func _every_line_is_voiced() -> void:
	var takes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LineDeck.PATH))
	for key: String in game.radio_contacts._data.events:
		for number in range(1, takes[key].size() + 2):
			var clip := key.get_slice("/", 1) + ("" if number == 1 else ".%d" % number)
			_check(game.audio.get_voice_stream(key.get_slice("/", 0), clip, false) != null, "%s is not voiced in take %d" % [key, number])


func _vladimir_waits_for_oborbot() -> void:
	game.story.mission_stage = "IDLE"
	game.truck.speed_kmh = 40.0
	game.audio.last_voice_speaker = ""
	game._vladimir_radio_timer = 0.0
	game.truck.oborbot.is_powered = false
	game._step_radio_contacts(0.1)
	_check(game.audio.last_voice_speaker != "vladimir", "Vladimir does not wait for Oborbot to be on")
	game.truck.oborbot.is_powered = true
	game.audio._voice_queue.clear()
	game._step_radio_contacts(0.1)
	_check(game.audio.last_voice_speaker == "vladimir", "Vladimir does not call Oborbot")


func _sanya_gets_no_answer_from_a_switched_off_oborbot() -> void:
	game.truck.oborbot.is_powered = false
	game._answer_sanya()
	_check(not game._sanya_reply_done, "Switched off Oborbot does not stay silent")
	game.truck.oborbot.is_powered = true


func _every_client_can_be_served_twice() -> void:
	for id: String in ["c_sanya_lab", "c_alexey_electronics"]:
		game.career.abandon_contract()
		_check(_deliver(id, 0.0) == "intact" and game.career.available_contracts().any(func(job: Dictionary) -> bool: return job.id == id), "%s is not offered again" % id)


func _scratch_does_not_ruin_the_delivery() -> void:
	_check(_deliver("c_sanya_lab", 10.0) == "intact", "A scratch does not pass for an intact delivery")
	_check(_deliver("c_sanya_lab", 30.0) == "damaged", "A wreck does not count as damaged")


func _deliver(id: String, jolt: float) -> String:
	game.career.accept_contract(id)
	game.career.contract_stage = "DELIVERY"
	game.career.apply_wear_and_impact(0.0, 0.0, "HIGHWAY", jolt)
	game.audio._voice_cooldowns.clear()
	game.audio._voice_queue.clear()
	var goal: Vector3 = game.world.above_ground(game.world.poi_position(game.career.active_contract.to_poi), 0.0)
	var client: String = game.career.active_contract.client_id
	game.career.check_progress(goal, 0.0, "HIGHWAY", game.world, game.economy, true)
	for event: String in ["intact", "damaged"]:
		if game.audio._voice_cooldowns.has(client + "/" + event):
			return event
	return ""


func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		printerr(message)
