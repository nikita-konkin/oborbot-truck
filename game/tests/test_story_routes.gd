extends SceneTree
## Проверяет доступность новых рейсов, классы машин и перенос старой кампании.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	for opened: bool in [true, false]:
		var path := planner.compute_route(world.poi_position("peterhof"), world.poi_position("sestroretsk_garage"), opened)
		var stop := world.poi_position("zsd_span" if opened else "dam_dps_post")
		var approach := planner.compute_route(world.poi_position("peterhof"), stop, opened)
		var gap := 0.0
		for i in range(1, approach.size()):
			gap = maxf(gap, approach[i - 1].distance_to(approach[i]))
		_check(gap < 200, "Route to the crossing jumps %d m off the road" % gap)
		_check(Array(path).any(func(p: Vector2): return p.x > 0 and absf(p.y - 5350) < 100) == opened, "Route ignored the pass")
	_check(StoryDirector.MISSIONS.size() == 12, "Two story deliveries are missing")
	var pattern := PackedVector2Array([Vector2.ZERO, Vector2(6,0), Vector2(6,0), Vector2(6,20)])
	_check(MapOverlay.dashes(pattern) == PackedVector2Array([Vector2.ZERO, Vector2(6,0), Vector2(6,0), Vector2(6,4), Vector2(6,10), Vector2(6,20)]), "Dashes restarted after a bend")
	var classes := {}
	for mission in StoryDirector.MISSIONS:
		if mission.has("truck_class"):
			classes[mission.truck_class] = true
	_check(classes.size() == 3, "The campaign does not require three classes")
	for town in ["pesochny", "sertolovo", "chernaya_rechka", "arfa"]:
		_check(world.pois.has(town), "Missing settlement " + town)
		var center := world.poi_position(town)
		var houses := world.placed_building_centers.filter(func(h: Vector4): return Vector2(h.x - center.x, h.z - center.z).length() < 160)
		_check(houses.size() >= 4, "Missing village houses in " + town)
		_check(world.forest_density_at(center) > 0.0, "No trees near " + town)
	_signal_route(world, planner)
	var career := CareerManager.new()
	_check(career.accept_contract("c_arfa"), "The northern stage has no repeatable delivery")
	var road := planner.compute_route(world.poi_position("sertolovo"), world.poi_position("arfa"))
	_check(Array(road).any(func(p: Vector2): return p.distance_to(CareerManager.HUB_XZ.chernaya_rechka) < 34), "The stage delivery skips Chyornaya Rechka")
	career.free()
	_classes(world)
	for tier in ["FREE", "PAID_500", "CLOSED"]:
		_crossing(world, tier, 500)
	_crossing(world, "PAID_500", 499)
	var story := StoryDirector.new()
	story.from_save_dict({"current_mission_idx":9, "mission_stage":"LOADED"})
	story.from_save_dict(story.to_save_dict())
	_check(story.active_target_poi() == "crystal_island" and story.active_mission.weight_kg == 4200 and not story.active_mission.has("truck_class"), "The old tree delivery was replaced")
	story.from_save_dict({"current_mission_idx":10, "mission_stage":"COMPLETE"})
	_check(story.active_target_poi() == "kpp_lakhta" and not story.choice_due(), "An old save skipped the invitation")
	story.free()
	world.queue_free()
	await process_frame
	print("Story route failures ", failures)
	quit(int(failures > 0))


func _signal_route(world: WorldBuilder, planner: RoutePlanner) -> void:
	var story := StoryDirector.new()
	var economy := EconomyState.new()
	story.from_save_dict({"campaign_version": 2, "current_mission_idx": 10, "mission_stage": "LOADED"})
	var initial := economy.rubles
	var last := "pesochny"
	for town in ["sertolovo", "chernaya_rechka", "arfa"]:
		story.from_save_dict(story.to_save_dict())
		_check(story.active_target_poi() == town, "Radio test lost the next stop at " + town)
		_check(economy.rubles == initial, "The radio run paid before the last signal check")
		var point := world.above_ground(world.poi_position(town), 0.6)
		var line := planner.compute_route(world.poi_position(last), point, false)
		var length := RoutePlanner.route_length_m(line)
		_check(length > 850 and length < 3600, "Radio route bypassed the northern road to %s (%d m)" % [town, length])
		for p in line:
			_check(world.distance_to_nearest_road(Vector3(p.x, 0, p.y)) < 35, "Route leaves the road at " + str(p))
		if town == "chernaya_rechka":
			story.step(0.1, world.above_ground(world.poi_position("arfa"), 0.5), 0, world, economy)
			story.step(0.1, point + Vector3.UP * 30, 0, world, economy)
			_check(story.active_target_poi() == town, "A skipped or airborne signal check counted")
		story.step(0.1, point, 0 if town == "sertolovo" else 61, world, economy)
		last = town
	_check(story.current_mission_idx == 11 and economy.rubles == initial + StoryDirector.MISSIONS[10].reward, "Radio run did not pay at Arfa")
	story.free()


func _classes(world: WorldBuilder) -> void:
	var career := CareerManager.new()
	var story := StoryDirector.new()
	var economy := EconomyState.new()
	var models := {"Лёгкий": 1, "Средний": 0, "Тяжёлый": 15}
	var loads := {}
	var earnings := 0
	for mission in StoryDirector.MISSIONS:
		_check(mission.index == loads.size() + 1 and not loads.has(mission.cargo_kind), "Repeated cargo or broken order at " + mission.title)
		loads[mission.cargo_kind] = true
		var model: int = models[mission.get("truck_class", "Средний")]
		if mission.has("truck_class"):
			_check(earnings >= career.vehicle_price(model), "Story cannot fund " + mission.title)
			earnings -= career.vehicle_price(model)
			var wrong := (model + 1) % 3
			story.refusal = func(job: Dictionary) -> String: return career.refusal(job, wrong, true)
			_check(not story.start_next_mission(world.poi_position(mission.from_poi), world), "Wrong truck took " + mission.title)
		story.refusal = func(job: Dictionary) -> String: return career.refusal(job, model, false)
		_check(story.start_next_mission(world.poi_position(mission.from_poi), world), "Cannot accept " + mission.title)
		if mission.get("crossing", false):
			story.step(0.1, world.poi_position(mission.from_poi), 0.0, world, economy, career)
			story.step(0.1, world.above_ground(world.poi_position("dam_dps_post"), 0.5), 60.0, world, economy, career)
		story.step(0.1, world.above_ground(world.poi_position(mission.to_poi), 0.5), 0.0, world, economy, career)
		for stop in mission.get("checks", []):
			story.step(0.1, world.above_ground(world.poi_position(stop), 0.5), 40.0, world, economy, career)
		_check(story.current_mission_idx == mission.index, "Failed delivery of " + mission.title)
		earnings += mission.reward
	for index in TruckController.VEHICLES.size():
		_check(models.has(CareerManager.truck_class(index)), "Unclassified vehicle %d" % index)
	_check(story.active_target_poi() == "kpp_lakhta" and career.player_deliveries == 12, "Story did not reach the summons")
	story.free()
	career.free()


func _crossing(world: WorldBuilder, tier: String, cash: int) -> void:
	var career := CareerManager.new()
	career.zsd_pass_tier = tier
	var economy := EconomyState.new()
	economy.rubles = cash
	var story := StoryDirector.new()
	story.current_mission_idx = 9
	var garage := world.above_ground(world.poi_position("sestroretsk_garage"), 1.0)
	story.start_next_mission(world.poi_position("peterhof"), world)
	story.step(0.1, garage, 0, world, economy, career)
	var bridge := tier != "CLOSED" and cash >= 500
	var stop := "zsd_span" if bridge else "dam_dps_post"
	story.from_save_dict(story.to_save_dict())
	_check(story.active_target_poi() == stop, "Wrong crossing after reload for " + tier)
	var via := world.above_ground(world.poi_position(stop), 0.5)
	if bridge:
		story.step(0.1, via, 45, world, economy, career)
		_check(story.active_target_poi() == stop, "Driving under the bridge counted")
		via.y = world.viaduct.deck()
	story.step(0.1, via, 45, world, economy, career)
	story.from_save_dict(story.to_save_dict())
	story.step(0.1, garage, 0, world, economy, career)
	_check(story.current_mission_idx == 10, "Could not finish crossing for " + tier)
	story.free()
	career.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		failures += 1
