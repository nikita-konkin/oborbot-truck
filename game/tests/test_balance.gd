extends SceneTree
## Проверяет сроки, рейтинг и бесплатную помощь с топливом.

const LIMIT_KMH := 60.0

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_every_road_deadline_is_reachable()
	_every_hub_has_a_fallback_distance()
	_story_alone_reaches_no_first_place_midway()
	_rivals_grow_every_day()
	_free_fuel_comes_once_a_day()
	_free_fuel_returns_next_day()
	_free_fuel_day_survives_a_save()
	_savings_include_both_trucks()
	_owned_vehicles_reduce_the_target()
	_completed_missions_need_no_more_trucks()
	_refill_matches_the_discounted_pump()
	_town_win_funds_a_full_refill()
	_garage_job_funds_a_full_refill()
	print("Balance failures ", failures)
	quit(1 if failures else 0)


func _refill_matches_the_discounted_pump() -> void:
	var account := EconomyState.new()
	account.hour = 3.2
	account.fuel_pct = 24.7
	account.tokens_pct = 42.6
	var quote := account.refill_cost(0.85)
	var cost := account.refuel_and_recharge(false, 0.85)
	_check(is_equal_approx(quote, cost) and is_equal_approx(cost, 132.7 * 4.92 * 0.85), "Discounted night refill differs from the quote")


func _day_cost() -> float:
	var account := EconomyState.new()
	account.hour = 14.2
	account.fuel_pct = 0.0
	account.tokens_pct = 0.0
	return account.refill_cost()


func _town_win_funds_a_full_refill() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	var course := preload("res://scripts/race_course.gd").new(world, "town")
	var reward: int = course.prize - course.fee
	world.free()
	_check(reward >= _day_cost(), "Town race win after the entry fee cannot fund a daytime refill")


func _garage_job_funds_a_full_refill() -> void:
	var affordable := CareerManager.CONTRACTS.any(func(job: Dictionary) -> bool:
		return job.from_poi == "sestroretsk_garage" and job.get("repeatable", false) and job.weight_kg <= 6000 and job.reward >= _day_cost())
	_check(affordable, "No repeatable job from the starting garage covers a full daytime refill")


func _savings_include_both_trucks() -> void:
	var career := CareerManager.new()
	var total: int = career.fleet_budget(0)
	career.free()
	_check(total == 17400, "Truck budget does not cover the cheapest light and heavy models")


func _owned_vehicles_reduce_the_target() -> void:
	var career := CareerManager.new()
	career.unlocked_vehicles.append(5)
	var total: int = career.fleet_budget(10)
	career.free()
	_check(total == 14200, "The budget charged for an already owned light truck")


func _completed_missions_need_no_more_trucks() -> void:
	var career := CareerManager.new()
	var total: int = career.fleet_budget(12)
	career.free()
	_check(total == 0, "The budget still demands trucks after the final mission")


func _every_road_deadline_is_reachable() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	var career := CareerManager.new()
	career.road_distance = func(a: String, b: String) -> float:
		return RoutePlanner.route_length_m(planner.compute_route(world.poi_position(a), world.poi_position(b)))
	var worst := 0.0
	for a: String in CareerManager.HUBS:
		for b: String in CareerManager.HUBS:
			if a != b:
				worst = maxf(worst, float(career.road_distance.call(a, b)) / career.shortest_deadline_s(a, b) * 3.6)
	print("Fastest required average %.1f km/h" % worst)
	_check(worst <= LIMIT_KMH, "Some deadline cannot be met by road")
	career.free()
	world.free()


func _every_hub_has_a_fallback_distance() -> void:
	_check(CareerManager.HUBS.all(func(id: String): return CareerManager.HUB_XZ.has(id)), "Some hub has no coordinates")


func _story_alone_reaches_no_first_place_midway() -> void:
	var career := CareerManager.new()
	for mission in StoryDirector.MISSIONS.slice(0, 5):
		career.earn_rating(mission.rating_gain)
	_check(career.get_player_rank() > 1, "Half of the story already gives the first place")
	career.free()


func _rivals_grow_every_day() -> void:
	var career := CareerManager.new()
	var before: int = career.rivals[2].deliveries
	career.day_number = 6
	career.update_clock(9.0, 0.1)
	_check(career.rivals[2].deliveries > before and career.rivals[2].rating > 0.87, "Rivals did not grow")
	career.free()


func _free_fuel_comes_once_a_day() -> void:
	_check(_second_cost(0) == 380, "Second free canister of the day was not charged")


func _free_fuel_returns_next_day() -> void:
	_check(_second_cost(1) == 0, "Free canister did not return next day")


func _free_fuel_day_survives_a_save() -> void:
	var story := StoryDirector.new()
	story.free_fuel_day = 9
	var loaded := StoryDirector.new()
	loaded.from_save_dict(story.to_save_dict())
	_check(loaded.free_fuel_day == 9, "Free canister day was lost on load")
	story.free()
	loaded.free()


func _second_cost(pause: int) -> int:
	var story := StoryDirector.new()
	var career := CareerManager.new()
	var money := EconomyState.new()
	story.add_reputation("galina", 60)
	career.day_number = 4
	story.request_fuel_rescue(money, career)
	career.day_number += pause
	var cost := int(story.request_fuel_rescue(money, career).cost)
	story.free()
	career.free()
	return cost


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
