extends SceneTree
## Проверяет маршрут автопилота до Лахты. STRICT=1 останавливает проверку при первом вмешательстве.
## Из кювета машину на дорогу возвращает «игрок», фильтр от глушилки у него уже есть, а пост ДПС он проезжает спящим. Печатает каждый рейс и всё, что помешало машине. RACE=3 проверяет один рейс.

const STEP := 1.0 / 60.0
const RACE_LIMIT_S := 3600.0

var game: Node
var clock := 0.0
var troubles := 0
var rescues := 0
var station := ""
var slept := false
var stranded := false
var helps := 0
var strict := OS.get_environment("STRICT") == "1"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	seed(int(OS.get_environment("SEED")) + 1)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	game.career.owned_upgrades.append("autopilot")
	game.career.owned_upgrades.append("gnss_filter")
	if OS.get_environment("RAM") == "1":
		game.career.owned_upgrades.append("ram_8gb")
	if OS.get_environment("ZSD") == "1":
		game.career.earn_rating(1.0)
		game.career.run_daily_tally()
	game.autopilot.released.connect(func(reason: String) -> void: print("  RELEASED t=%.0f at %s %s: %s" % [clock, game.truck.global_position.snapped(Vector3.ONE), game.truck.surface, reason]))
	game.autopilot.released.connect(func(reason: String) -> void: stranded = reason in ["ditch", "lost"] or strict and reason not in ["arrived", "driver"])
	game.dps.sleeper_ticket.connect(func(post: String, fine: int) -> void: print("  SLEEPER t=%.0f %s, fine %d" % [clock, post, fine]))
	var story: StoryDirector = game.story
	story.add_reputation("konkin", CareerManager.PERK_REP_THRESHOLD * 3)
	var only := OS.get_environment("RACE")
	var first := int(only) - 1 if not only.is_empty() else 0
	var last := first + 1 if not only.is_empty() else StoryDirector.MISSIONS.size()
	if OS.has_environment("THROUGH"):
		last = int(OS.get_environment("THROUGH"))
	if first < 0 or first >= last or last > StoryDirector.MISSIONS.size():
		quit(2)
		return
	story.mission_stage = "IDLE"
	story.active_mission = {}
	story.current_mission_idx = first
	if first > 0:
		var previous: Dictionary = StoryDirector.MISSIONS[first - 1]
		_park(previous.checks.back() if previous.has("checks") else previous.to_poi)
		await physics_frame
	for index in range(first, last):
		if not await _race(index):
			quit(1)
			return
	print("CAMPAIGN DONE troubles=%d rescues=%d helps=%d time=%.0f min" % [troubles, rescues, helps, clock / 60.0])
	quit(0)


func _race(index: int) -> bool:
	var story: StoryDirector = game.story
	var job: Dictionary = StoryDirector.MISSIONS[index]
	var model: int = {"Лёгкий": 1, "Тяжёлый": 15}.get(job.get("truck_class", ""), 0)
	if game.truck.current_vehicle_index != model:
		game.truck.setup_vehicle(model)
	game._apply_upgrades()
	if not story.start_next_mission(game.truck.global_position, game.world, 1):
		printerr("Cannot start " + job.title)
		return false
	var start := clock
	var from := clock
	var lowest: float = game.economy.fuel_pct
	var travelled := 0.0
	var last: Vector3 = game.truck.global_position
	var delivered := false
	while story.current_mission_idx == index or story.mission_stage == "TO_LAKHTA":
		if story.mission_stage == "TO_LAKHTA" and not delivered:
			print("DELIVERED at Reef, driving to Lakhta")
			delivered = true
			from = clock
		if strict and (stranded or game.economy.tokens_pct <= 0.0 or game.economy.fuel_pct <= 1.0):
			printerr("R%d intervention at %s, fuel %.1f, tokens %.1f" % [index + 1, last, game.economy.fuel_pct, game.economy.tokens_pct])
			return false
		if clock - from > RACE_LIMIT_S:
			print("R%d FAILED at %s fuel=%.1f" % [index + 1, last, game.economy.fuel_pct])
			return false
		_supply()
		_drive()
		await physics_frame
		clock += STEP
		var now: Vector3 = game.truck.global_position
		travelled += Vector2(now.x - last.x, now.z - last.z).length()
		last = now
		lowest = minf(lowest, game.economy.fuel_pct)
	if index == StoryDirector.MISSIONS.size() - 1 and not story.choice_due():
		printerr("Lakhta did not offer the final choice")
		return false
	print("R%d ARRIVED %.0f s, %.1f km, lowest fuel %.0f, hull %.0f, rubles %.0f" % [index + 1, clock - start, travelled / 1000.0, lowest, game.career.hull_health_pct, game.economy.rubles])
	return true


func _supply() -> void:
	var economy: EconomyState = game.economy
	if game.fuel_stop.station != station:
		print("  %s t=%.0f %s, fuel %.0f, tokens %.0f, rubles %.0f" % ["LEAVES" if station else "TURNS TO", clock, station if station else game.fuel_stop.station, economy.fuel_pct, economy.tokens_pct, economy.rubles])
		station = game.fuel_stop.station
	if game.truck.oborbot.is_q4() != slept:
		slept = not slept
		print("  Q4 %s t=%.0f at %s" % [slept, clock, game.truck.global_position.snapped(Vector3.ONE)])
	if economy.tokens_pct <= 0.0:
		rescues += 1
		economy.tokens_pct = 100.0
		print("  ASLEEP t=%.0f at %s" % [clock, game.truck.global_position.snapped(Vector3.ONE)])
	if economy.fuel_pct <= 1.0:
		rescues += 1
		print("  RESCUE t=%.0f at %s" % [clock, game.truck.global_position.snapped(Vector3.ONE)])
		game.story.request_fuel_rescue(economy, game.career, false)


func _park(id: String) -> void:
	var goal: Vector3 = game.world.poi_position(id)
	var road: Vector3 = game.world.nearest_road_point(goal)
	game.relocate_truck(road + Vector3.UP * 0.6, 0.0)


func _drive() -> void:
	if game.autopilot.troubles != troubles:
		troubles = game.autopilot.troubles
		var hits: Array = game.truck.get_colliding_bodies().map(func(body: Node) -> String: return String(body.get_path()).trim_prefix("/root/Main/"))
		print("  TROUBLE t=%.0f at %s %s: %s" % [clock, game.truck.global_position.snapped(Vector3.ONE), game.truck.surface, hits])
	if stranded:
		stranded = false
		helps += 1
		game.relocate_truck(game.world.nearest_road_point(game.truck.global_position) + Vector3.UP * 0.6, game.truck.rotation.y)
	if not game.autopilot.engaged and game._route_goal() != Vector3.INF:
		game.autopilot.engage(game._route_goal(), game._route_access())
