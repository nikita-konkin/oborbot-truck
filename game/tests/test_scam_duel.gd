extends SceneTree
## Проверяет пеленг скаммера: предложение, ловлю сигнала, выигрыш и проигрыш.

var failures := 0


func _init() -> void:
	_offer_waits_for_an_answer()
	_unanswered_offer_passes_without_a_verdict()
	_first_press_takes_the_fight()
	_press_inside_the_band_counts()
	_press_outside_the_band_spends_a_try()
	_band_narrows_after_a_catch()
	_band_leaves_the_marker_after_a_press()
	_three_catches_win()
	_three_misses_lose()
	_running_out_of_time_loses()
	_centred_catches_pay_the_most()
	_edge_catches_pay_the_least()
	_a_seasoned_hunter_earns_more()
	_first_scammer_takes_six_tokens()
	_tenth_scammer_takes_ten_tokens()
	_tenth_scammer_hides_in_a_narrower_band()
	_tokens_are_counted_in_russian()
	_blind_press_decides_at_once()
	_blind_odds_are_fair()
	_antiscam_press_starts_the_hunt()
	_blind_win_pays_the_floor()
	print("Scam duel failures ", failures)
	quit(1 if failures else 0)


func _offer_waits_for_an_answer() -> void:
	var duel := _duel()
	duel.step(ScamDuel.OFFER_S - 0.1)
	_check(duel.phase == ScamDuel.Phase.OFFER, "Offer did not wait for an answer")


func _unanswered_offer_passes_without_a_verdict() -> void:
	var duel := _duel()
	var verdicts: Array[bool] = []
	duel.settled.connect(func(victory: bool) -> void: verdicts.append(victory))
	duel.step(ScamDuel.OFFER_S + 0.1)
	_check(duel.over() and verdicts.is_empty(), "Unanswered offer did not pass quietly")


func _first_press_takes_the_fight() -> void:
	var duel := _duel()
	duel.press()
	_check(duel.phase == ScamDuel.Phase.PLAY and duel.tries == ScamDuel.TRIES, "Accepting did not start the fight with every try")


func _press_inside_the_band_counts() -> void:
	var duel := _playing()
	_catch(duel, 0.0)
	_check(duel.caught == 1, "Catch inside the band did not count")


func _press_outside_the_band_spends_a_try() -> void:
	var duel := _playing()
	duel.press()
	_check(duel.caught == 0 and duel.tries == ScamDuel.TRIES - 1, "Miss did not cost a try")


func _band_narrows_after_a_catch() -> void:
	var duel := _playing()
	var before := duel.band()
	_catch(duel, 0.0)
	_check(duel.band().y - duel.band().x < before.y - before.x, "Band did not narrow")


func _band_leaves_the_marker_after_a_press() -> void:
	var duel := _playing()
	var caught_in_place := 0
	for turn in 4:
		_catch(duel, 0.0)
		if duel.phase == ScamDuel.Phase.PLAY and duel.marker() >= duel.band().x and duel.marker() <= duel.band().y:
			caught_in_place += 1
	_check(caught_in_place == 0, "Band did not jump away from the marker")


func _three_catches_win() -> void:
	var duel := _playing()
	var verdicts: Array[bool] = []
	duel.settled.connect(func(victory: bool) -> void: verdicts.append(victory))
	for turn in 3:
		_catch(duel, 0.0)
	_check(verdicts == [true], "Three catches did not win")


func _three_misses_lose() -> void:
	var duel := _playing()
	var verdicts: Array[bool] = []
	duel.settled.connect(func(victory: bool) -> void: verdicts.append(victory))
	for turn in 3:
		duel.press()
	_check(verdicts == [false], "Hopeless fight did not end in a loss")


func _running_out_of_time_loses() -> void:
	var duel := _playing()
	duel.step(ScamDuel.PLAY_S + 0.1)
	_check(duel.phase == ScamDuel.Phase.LOST, "Silence did not lose the fight")


func _centred_catches_pay_the_most() -> void:
	var duel := _playing()
	for turn in 3:
		_catch(duel, 0.0)
	_check(duel.reward() >= 480 and duel.reward() <= 500, "Precise catches did not pay the top sum, got %d" % duel.reward())


func _edge_catches_pay_the_least() -> void:
	var duel := _playing()
	for turn in 3:
		_catch(duel, 0.9)
	_check(duel.reward() >= 250 and duel.reward() <= 290, "Sloppy catches did not pay the bottom sum, got %d" % duel.reward())


func _a_seasoned_hunter_earns_more() -> void:
	var duel := _playing(ScamDuel.LEVELS)
	for turn in 3:
		_catch(duel, 0.0)
	_check(duel.reward() >= 580 and duel.reward() <= 600, "Level did not raise the reward, got %d" % duel.reward())


func _first_scammer_takes_six_tokens() -> void:
	_check(_duel().penalty() == 6, "First scammer did not take six tokens")


func _tenth_scammer_takes_ten_tokens() -> void:
	_check(_duel(ScamDuel.LEVELS).penalty() == 10, "Tenth scammer did not take ten tokens")


func _tenth_scammer_hides_in_a_narrower_band() -> void:
	var novice := _playing().band()
	var veteran := _playing(ScamDuel.LEVELS).band()
	_check(veteran.y - veteran.x < novice.y - novice.x, "Band did not shrink with the level")


func _tokens_are_counted_in_russian() -> void:
	var words := [1, 3, 6, 11, 21].map(func(count: int) -> String: return _duel().tally(count))
	_check(words == ["1 токен", "3 токена", "6 токенов", "11 токенов", "21 токен"], "Tokens were not declined, got %s" % [words])


func _blind_press_decides_at_once() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234567
	for attempt in 20:
		var duel := ScamDuel.new(0, rng, "«Тест»", false)
		duel.press()
		_check(duel.phase in [ScamDuel.Phase.WON, ScamDuel.Phase.LOST], "Blind press did not settle at once")


func _blind_odds_are_fair() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 987654321
	var wins := 0
	for attempt in 2000:
		var duel := ScamDuel.new(0, rng, "«Тест»", false)
		duel.press()
		if duel.phase == ScamDuel.Phase.WON:
			wins += 1
	var share := float(wins) / 2000.0
	_check(share >= 0.45 and share <= 0.55, "Blind odds were not fair, won %.3f" % share)


func _antiscam_press_starts_the_hunt() -> void:
	var duel := _duel(0, true)
	duel.press()
	_check(duel.phase == ScamDuel.Phase.PLAY, "Antiscam did not open the direction hunt")


func _blind_win_pays_the_floor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	var winner: ScamDuel
	for attempt in 100:
		var duel := ScamDuel.new(0, rng, "«Тест»", false)
		duel.press()
		if duel.phase == ScamDuel.Phase.WON:
			winner = duel
			break
	_check(winner != null and winner.reward() == 250, "Blind win did not pay the minimum reward")


func _duel(level: int = 0, antiscam: bool = true) -> ScamDuel:
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	return ScamDuel.new(level, rng, "«Тест»", antiscam)


func _playing(level: int = 0) -> ScamDuel:
	var duel := _duel(level)
	duel.press()
	return duel


func _catch(duel: ScamDuel, offset: float) -> void:
	var half := (duel.band().y - duel.band().x) / 2.0
	var aim := (duel.band().x + duel.band().y) / 2.0 + half * offset
	for tick in 4000:
		if absf(duel.marker() - aim) < half * 0.05:
			break
		duel.step(0.001)
	duel.press()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
