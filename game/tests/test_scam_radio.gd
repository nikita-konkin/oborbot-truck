extends SceneTree
## Проверяет эфир скаммеров: когда они звонят, что бывает в итоге и что помнится.

var failures := 0


func _init() -> void:
	_scammer_calls_when_his_time_comes()
	_busy_driver_is_called_later()
	_closed_radio_lets_nobody_in()
	_closing_the_radio_drops_the_fight_without_a_verdict()
	_deferred_call_waits()
	_won_duel_bans_the_scammer()
	_lost_duel_bans_nobody()
	_ignored_offer_costs_nothing()
	_refused_offer_costs_nothing()
	_refusal_cannot_abandon_a_started_fight()
	_finished_duel_leaves_the_air()
	_calls_change_their_words()
	_banned_scammers_survive_a_save()
	_old_save_starts_from_zero()
	_damaged_save_starts_from_zero()
	_blind_call_decides_on_the_first_press()
	_antiscam_call_opens_the_hunt()
	_step_hands_the_flag_to_the_call()
	_running_call_keeps_its_flag()
	_blind_win_bans_and_pays_the_floor()
	print("Scam radio failures ", failures)
	quit(1 if failures else 0)


func _scammer_calls_when_his_time_comes() -> void:
	var radio := _radio()
	radio.step(radio.wait + 0.1, true, true)
	_check(radio.duel != null, "Scammer did not call")


func _busy_driver_is_called_later() -> void:
	var radio := _radio()
	radio.step(radio.wait + 0.1, true, false)
	radio.step(0.1, true, true)
	_check(radio.duel != null, "Postponed call was lost")


func _closed_radio_lets_nobody_in() -> void:
	var radio := _radio()
	radio.step(radio.wait + 0.1, false, true)
	_check(radio.duel == null, "Closed radio let the scammer in")


func _closing_the_radio_drops_the_fight_without_a_verdict() -> void:
	var radio := _fighting()
	var tokens: Array[int] = []
	radio.lost.connect(func(count: int) -> void: tokens.append(count))
	radio.step(0.1, false, true)
	_check(radio.duel == null and tokens.is_empty(), "Closed radio did not drop the fight")


func _deferred_call_waits() -> void:
	var radio := _radio()
	radio.wait = 0.0
	radio.defer(12.0)
	radio.step(11.0, true, true)
	_check(radio.duel == null, "Deferred call did not wait")


func _won_duel_bans_the_scammer() -> void:
	var radio := _fighting()
	_win(radio.duel)
	_check(radio.banned == 1, "Win did not ban the scammer")


func _lost_duel_bans_nobody() -> void:
	var radio := _fighting()
	var tokens: Array[int] = []
	radio.lost.connect(func(count: int) -> void: tokens.append(count))
	radio.step(ScamDuel.PLAY_S + 0.1, true, true)
	_check(tokens == [6] and radio.banned == 0, "Loss did not charge six tokens")


func _ignored_offer_costs_nothing() -> void:
	var radio := _calling()
	var tokens: Array[int] = []
	radio.lost.connect(func(count: int) -> void: tokens.append(count))
	radio.step(ScamDuel.OFFER_S + 0.1, true, true)
	_check(radio.duel == null and tokens.is_empty(), "Ignored offer was not free")


func _refused_offer_costs_nothing() -> void:
	var radio := _calling()
	radio.refuse()
	_check(radio.duel == null, "Refused offer stayed on the air")


func _refusal_cannot_abandon_a_started_fight() -> void:
	var radio := _fighting()
	radio.refuse()
	_check(radio.duel != null, "Refusal abandoned a started fight")


func _finished_duel_leaves_the_air() -> void:
	var radio := _fighting()
	_win(radio.duel)
	radio.step(ScamDuel.RESULT_S + 0.1, true, true)
	_check(radio.duel == null, "Result did not leave the screen")


func _calls_change_their_words() -> void:
	var radio := _calling()
	var first := radio.duel.prompt
	radio.refuse()
	radio.ring()
	_check(radio.duel.prompt != first, "Second call did not change the words")


func _banned_scammers_survive_a_save() -> void:
	var radio := _fighting()
	_win(radio.duel)
	var restored := _radio()
	restored.from_save_dict(JSON.parse_string(JSON.stringify(radio.to_save_dict())))
	_check(restored.banned == 1, "Ban count was not restored")


func _old_save_starts_from_zero() -> void:
	var radio := _radio()
	radio.banned = 7
	radio.from_save_dict(null)
	_check(radio.banned == 0, "Missing field did not fall back to zero")


func _damaged_save_starts_from_zero() -> void:
	var radio := _radio()
	radio.from_save_dict({"banned": "мусор"})
	_check(radio.banned == 0, "Damaged field did not fall back to zero")


func _blind_call_decides_on_the_first_press() -> void:
	var radio := _radio()
	var heard: Array[bool] = []
	radio.won.connect(func(_rubles: int) -> void: heard.append(true))
	radio.lost.connect(func(_tokens: int) -> void: heard.append(false))
	radio.ring()
	radio.duel.press()
	_check(radio.duel.phase in [ScamDuel.Phase.WON, ScamDuel.Phase.LOST] and heard.size() == 1, "Blind call did not settle on the first press")
	_check((radio.duel.phase == ScamDuel.Phase.WON) == (radio.banned == 1), "Blind verdict and ban count disagree")


func _antiscam_call_opens_the_hunt() -> void:
	var radio := _calling(true)
	radio.duel.press()
	_check(radio.duel.phase == ScamDuel.Phase.PLAY, "Antiscam call did not start the hunt")


func _step_hands_the_flag_to_the_call() -> void:
	var radio := _radio()
	radio.wait = 0.0
	radio.step(0.1, true, true, true)
	_check(radio.duel != null and radio.duel.phase == ScamDuel.Phase.OFFER and radio.duel.antiscam, "Step did not pass the antiscam flag to the call")


func _running_call_keeps_its_flag() -> void:
	var radio := _radio()
	radio.ring()
	var duel := radio.duel
	radio.step(0.1, true, true, true)
	_check(radio.duel == duel and not duel.antiscam, "Mid-call flag changed the running call")
	duel.press()
	_check(duel.phase in [ScamDuel.Phase.WON, ScamDuel.Phase.LOST], "Running blind call did not decide at once")


func _blind_win_bans_and_pays_the_floor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var radio := ScamRadio.new(rng)
	var paid: Array[int] = []
	radio.won.connect(func(rubles: int) -> void: paid.append(rubles))
	for attempt in 100:
		radio.cancel()
		radio.ring()
		radio.duel.press()
		if radio.duel.phase == ScamDuel.Phase.WON:
			break
	_check(paid == [250] and radio.banned == 1, "Blind win did not pay the floor and ban the scammer")


func _radio() -> ScamRadio:
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	return ScamRadio.new(rng)


func _calling(antiscam: bool = true) -> ScamRadio:
	var radio := _radio()
	radio.ring(antiscam)
	return radio


func _fighting() -> ScamRadio:
	var radio := _calling()
	radio.duel.press()
	return radio


func _win(duel: ScamDuel) -> void:
	for turn in 3:
		for tick in 4000:
			if duel.marker() >= duel.band().x and duel.marker() <= duel.band().y:
				break
			duel.step(0.001)
		duel.press()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
