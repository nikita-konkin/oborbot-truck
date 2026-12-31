extends SceneTree
## Проверяет, что испорченные отношения с перевозчиками мешают игроку.

const HOSTILE := -35
const FRIENDLY := 45

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_reputation_stops_at_minus_hundred()
	_hostile_galina_raises_repair_price()
	_hostile_galina_raises_part_price()
	_friendly_galina_lowers_part_price()
	_hostile_karpyza_contests_an_ordinary_job()
	_neutral_karpyza_leaves_an_ordinary_job_alone()
	_lost_contest_halves_the_payout()
	_contest_survives_a_save()
	_jammer_filter_is_bought_not_free()
	_hostile_konkin_widens_the_inspection()
	_hostile_sharynin_raises_the_fine()
	_dethroned_leader_is_announced()
	print("Reputation failures ", failures)
	quit(1 if failures else 0)


func _reputation_stops_at_minus_hundred() -> void:
	var story := StoryDirector.new()
	story.add_reputation("karpyza", -340)
	_check(story.get_reputation("karpyza") == -100, "Reputation fell below the limit")
	story.free()


func _hostile_galina_raises_repair_price() -> void:
	var career := CareerManager.new()
	career.hull_health_pct = 40.0
	_check(career.repair_cost(HOSTILE) == 1350, "Hostile Galina did not raise the repair price")
	career.free()


func _hostile_galina_raises_part_price() -> void:
	var career := CareerManager.new()
	_check(career.part_cost("engine", 1, HOSTILE) == 2625, "Hostile Galina did not raise the part price")
	career.free()


func _friendly_galina_lowers_part_price() -> void:
	var career := CareerManager.new()
	_check(career.part_cost("engine", 1, FRIENDLY) == 1680, "Friendly Galina gave no part discount")
	career.free()


func _hostile_karpyza_contests_an_ordinary_job() -> void:
	var career := _accepted(HOSTILE)
	_check(career.active_contract.rival_race_id == "karpyza" and career.rival_eta_left > 0.0, "Hostile Karpyza did not contest the job")
	career.free()


func _neutral_karpyza_leaves_an_ordinary_job_alone() -> void:
	var career := _accepted(-3)
	_check(career.active_contract.rival_race_id == "", "Neutral Karpyza contested the job")
	career.free()


func _lost_contest_halves_the_payout() -> void:
	_check(is_equal_approx(_payout(true) * 2.0, _payout(false)), "Lost contest did not halve the payout")


func _contest_survives_a_save() -> void:
	var career := _accepted(HOSTILE)
	var loaded := CareerManager.new()
	loaded.from_save_dict(JSON.parse_string(JSON.stringify(career.to_save_dict())))
	_check(loaded.active_contract.get("contested") == true, "Contest was lost on load")
	career.free()
	loaded.free()


func _jammer_filter_is_bought_not_free() -> void:
	var career := CareerManager.new()
	_check(not career.has_rf_antijammer(), "Reputation or mission still filters the jammer for free")
	var money := EconomyState.new()
	money.rubles = 3000.0
	_check(career.buy_upgrade("gnss_filter", money, "bronka") and career.has_rf_antijammer(), "Bought GPS/ГЛОНАСС filter does not filter the jammer")
	career.free()


func _hostile_konkin_widens_the_inspection() -> void:
	var dps := DpsPatrol.new()
	dps.konkin_rep = HOSTILE
	_check(is_equal_approx(dps.scan_radius(), 90.0), "Hostile Konkin did not widen the inspection")
	dps.free()


func _hostile_sharynin_raises_the_fine() -> void:
	var dps := DpsPatrol.new()
	dps.sharynin_rep = HOSTILE
	_check(dps.contraband_fine() == 1350, "Hostile Sharynin did not raise the fine")
	dps.free()


func _dethroned_leader_is_announced() -> void:
	var career := CareerManager.new()
	var losers := []
	career.leader_dethroned.connect(func(id: String): losers.append(id))
	career.player_rating = 1.7
	career.run_daily_tally()
	career.run_daily_tally()
	_check(losers == ["sharynin"], "Dethroned leader was not announced exactly once")
	career.free()


func _accepted(rep: int) -> CareerManager:
	var career := CareerManager.new()
	career.generated_contracts.assign([career._generate_job("normal")])
	career.accept_contract(career.generated_contracts[0].id, rep)
	return career


func _payout(contested: bool) -> float:
	var world := WorldBuilder.new()
	world.load_data()
	var career := _accepted(HOSTILE if contested else 0)
	var money := EconomyState.new()
	money.rubles = 0.0
	money.hour = 13.0
	career.active_contract.reward = 4000
	career.contract_stage = "DELIVERY"
	career.rival_eta_left = 0.0
	var spot := world.poi_position(career.active_contract.to_poi)
	spot.y = world.sample_height(spot.x, spot.z)
	career.check_progress(spot, 0.0, "HIGHWAY", world, money)
	career.free()
	world.free()
	return money.rubles


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
