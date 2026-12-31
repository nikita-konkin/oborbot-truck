extends SceneTree
## Проверяет, что каждая реплика Оборбота стоит немного квоты.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_line_costs_six_tenths_of_a_point()
	_ram_upgrade_halves_the_cost()
	_base_drain_is_twelve_hundredths_per_second()
	_ram_upgrade_slows_the_base_drain()
	_visor_uses_oborbot_tokens()
	_switched_off_oborbot_spends_nothing()
	_stream_bank_pays_four_point_eight_per_thousand_hype()
	_drift_payouts_are_limited()
	_quota_does_not_drop_below_zero()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	_written_line_is_paid_for(game)
	_voiced_line_is_paid_for(game)
	_line_held_back_by_quiet_mode_is_free(game)
	_line_of_a_colleague_is_free(game)
	print("Token cost failures ", failures)
	quit(1 if failures else 0)


func _line_costs_six_tenths_of_a_point() -> void:
	var money := EconomyState.new()
	money.tokens_pct = randf_range(10.0, 90.0)
	var before := money.tokens_pct
	money.utter(false)
	_check(is_equal_approx(money.tokens_pct, before - 0.6), "Line did not cost six tenths")


func _ram_upgrade_halves_the_cost() -> void:
	var money := EconomyState.new()
	money.tokens_pct = randf_range(10.0, 90.0)
	var before := money.tokens_pct
	money.utter(true)
	_check(is_equal_approx(money.tokens_pct, before - 0.3), "Upgrade did not halve the cost")


func _base_drain_is_twelve_hundredths_per_second() -> void:
	var money := EconomyState.new()
	money.tokens_pct = randf_range(10.0, 90.0)
	var before := money.tokens_pct
	money.consume_tick(10.0, 0.0, true, false)
	_check(is_equal_approx(money.tokens_pct, before - 1.2), "Base drain was not twelve hundredths per second")


func _ram_upgrade_slows_the_base_drain() -> void:
	var money := EconomyState.new()
	money.tokens_pct = randf_range(10.0, 90.0)
	var before := money.tokens_pct
	money.consume_tick(10.0, 0.0, true, true)
	_check(is_equal_approx(money.tokens_pct, before - 0.7), "RAM upgrade did not slow the base drain")


func _visor_uses_oborbot_tokens() -> void:
	for ram in [false, true]:
		var money := EconomyState.new()
		money.tokens_pct = 51.0
		money.consume_tick(10, 0, true, ram, 1.0, true)
		_check(is_equal_approx(money.tokens_pct, 50.2 if ram else 49.6), "The visor did not charge the shared quota")
		money.tokens_pct = 51.0
		money.consume_tick(10, 0, false, ram, 1.0, true)
		_check(money.tokens_pct == 51.0, "The visor charged a powered-down Oborbot")


func _switched_off_oborbot_spends_nothing() -> void:
	var money := EconomyState.new()
	money.tokens_pct = randf_range(10.0, 90.0)
	var before := money.tokens_pct
	money.consume_tick(10.0, 0.0, false, false)
	_check(money.tokens_pct == before, "Switched off Oborbot spent tokens")


func _stream_bank_pays_four_point_eight_per_thousand_hype() -> void:
	var scorer := DriftScorer.new()
	scorer.live_points = 1000.0
	var earned: Array[float] = [0.0]
	scorer.stream_banked.connect(func(_points: int, _rubles: int, tokens: float, _combo: float, _record: bool, _viewers: int) -> void: earned[0] = tokens)
	scorer.bank_chain()
	_check(is_equal_approx(earned[0], 4.8), "Stream bank did not pay four point eight tokens per thousand hype")


func _drift_payouts_are_limited() -> void:
	for example in [[50, 0.1], [1000, 2.0], [10000, 6.0]]:
		var scorer := DriftScorer.new()
		scorer.step(0.1, true, 28.0, 56.0, "OPEN_ICE", 0.0)
		scorer.live_points = example[0]
		scorer.bank_chain()
		_check(is_equal_approx(scorer.total_tokens_earned, example[1]), "Drift payout was wrong for %d points" % example[0])


func _quota_does_not_drop_below_zero() -> void:
	var money := EconomyState.new()
	money.tokens_pct = randf_range(0.0, 0.5)
	money.utter(false)
	_check(money.tokens_pct == 0.0, "Quota did not stop at zero")


func _written_line_is_paid_for(game: Node) -> void:
	game.economy.tokens_pct = 50.0
	game._on_quote("Оборбот", "Проверка %d" % randi())
	_check(game.economy.tokens_pct < 50.0, "Written line was not paid for")


func _voiced_line_is_paid_for(game: Node) -> void:
	game.economy.tokens_pct = 50.0
	game._on_speech_started("Оборбот", "Проверка %d" % randi(), 1.0)
	_check(game.economy.tokens_pct < 50.0, "Voiced line was not paid for")


func _line_held_back_by_quiet_mode_is_free(game: Node) -> void:
	game._set_quiet(true)
	game.economy.tokens_pct = 50.0
	game._on_quote("Оборбот", "Проверка %d" % randi())
	_check(game.economy.tokens_pct == 50.0, "Silent text was not free")
	game._set_quiet(false)


func _line_of_a_colleague_is_free(game: Node) -> void:
	game.economy.tokens_pct = 50.0
	game._on_quote("Никита Конкин", "Проверка %d" % randi())
	_check(game.economy.tokens_pct == 50.0, "Colleague was not free")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
