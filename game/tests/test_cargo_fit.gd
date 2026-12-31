extends SceneTree
## Проверяет, что груз подходит машине, а премия зависит от скорости доставки.

const TRIKE := 1
const VAN := 5
const DUMP := 17
const TRACTOR := 19

var failures := 0
var world := WorldBuilder.new()


func _init() -> void:
	world.load_data()
	_check(not _refusal(2300, VAN, false).is_empty(), "Van accepted more than it can carry")
	_check(_refusal(13700, DUMP, false).is_empty(), "Dump truck refused a load within its limit")
	_check(_refusal(280, TRIKE, false).is_empty(), "Parcel did not fit the trike")
	_check(not _refusal(280, TRACTOR, false).is_empty(), "Tractor without a trailer accepted a box")
	_check(_refusal(9100, TRACTOR, true).is_empty(), "Tractor with a trailer refused a heavy load")
	_check(CareerManager.PAYLOAD_KG.size() == TruckController.VEHICLES.size(), "Some vehicle has no load limit")
	_check(_loading(DUMP) == "LOADED", "Suitable truck was not loaded")
	_check(_loading(VAN) == "TOO_HEAVY", "Overweight cargo was loaded into the van")
	_check(_payout(0.61) > _payout(0.22) and _payout(0.22) > _payout(0.03), "Faster delivery is not paid better")
	_check(_payout(0.03) > _payout(0.0), "Delivery in time is paid as a late one")
	_check(_every_board_has_a_parcel(), "Small vehicle has no work on the exchange")
	_story_waits_for_a_bigger_truck()
	print("Cargo fit failures ", failures)
	world.free()
	quit(1 if failures else 0)


func _refusal(weight: int, model: int, coupled: bool) -> String:
	var career := CareerManager.new()
	var reason := career.refusal({"weight_kg": weight}, model, coupled)
	career.free()
	return reason


func _loading(model: int) -> String:
	var career := _career(model, 7300, 0.0)
	var at := world.poi_position("bronka")
	at.y = world.sample_height(at.x, at.z)
	var result := career.check_progress(at, 0.0, "HIGHWAY", world, EconomyState.new())
	career.free()
	return result


func _payout(left: float) -> int:
	var career := _career(DUMP, 170, 640.0)
	career.contract_stage = "DELIVERY"
	career.contract_time_left = 640.0 * left
	var money := EconomyState.new()
	var before := money.rubles
	var at := world.poi_position("peterhof")
	at.y = world.sample_height(at.x, at.z)
	career.check_progress(at, 0.0, "HIGHWAY", world, money)
	career.free()
	return int(money.rubles - before)


func _career(model: int, weight: int, limit: float) -> CareerManager:
	var career := CareerManager.new()
	career.tuning_vehicle = model
	career.contract_stage = "PICKUP"
	career.active_contract = {
		"id": "exchange_77", "exchange_type": "parcel", "title": "Коробка", "from_poi": "bronka", "to_poi": "peterhof",
		"reward": 2100, "rating_gain": 0.03, "weight_kg": weight, "night_bonus_pct": 0.1, "ice_risk_bonus_pct": 0.1,
		"time_limit_s": limit, "cargo_kind": "parts", "fragile": false,
	}
	return career


func _every_board_has_a_parcel() -> bool:
	var career := CareerManager.new()
	var ok := true
	for i in 23:
		career.refresh_exchange(3)
		ok = ok and career.generated_contracts.any(func(job: Dictionary) -> bool: return job.weight_kg <= CareerManager.PAYLOAD_KG[TRIKE])
	career.free()
	return ok


func _story_waits_for_a_bigger_truck() -> void:
	var story := StoryDirector.new()
	var heard := []
	story.cargo_refused.connect(func(reason: String) -> void: heard.append(reason))
	story.refusal = func(_mission: Dictionary) -> String: return "Мала"
	story.active_mission = StoryDirector.MISSIONS[4]
	story.mission_stage = "TO_PICKUP"
	var at := world.poi_position(story.active_mission.from_poi)
	at.y = world.sample_height(at.x, at.z)
	for i in 3:
		story.step(0.1, at, 0.0, world, EconomyState.new())
	_check(story.mission_stage == "TO_PICKUP" and heard == ["Мала"], "Story loaded a truck that is too small")
	story.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
