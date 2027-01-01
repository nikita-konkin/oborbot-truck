extends CanvasLayer
## Owns the invitation, live heat and return to normal haulage.

const Course := preload("res://scripts/race_course.gd")
const Heat := preload("res://scripts/race_heat.gd")
const Cases := preload("res://scripts/race_cases.gd")
const Grid := preload("res://scripts/race_grid.gd")
const RacePanel := preload("res://scripts/race_panel.gd")

const SEASON := [
	["town"], ["loop"], ["wall", "trail"], ["dam"], ["east", "park"],
	["ice"], ["forest", "pines"], ["port"], ["shift"], ["reef"], ["zsd", "north"]
]

const REPLIES := {
	"Шарынин": ["Пишите меня. На прямой разберёмся.", "Запишите меня. На прямой разберёмся."],
	"Галина": ["Я у старта. Чай в синем термосе.", "Я уже на месте. Чай в синем термосе."],
	"Лида": ["Беру левую дорожку. Я первая сказала.", "Левая дорожка моя. Я первая сказала."],
	"Конкин": ["Принял. Секундомер мой, если что.", "Принял. Секундомер привезу."],
	"Соня": ["Я за. Шипы с осени ждали.", "Я в деле. Шипы с осени ждали."],
	"Стёпа": ["Выезжаю. Лопату брать?", "Уже еду. Лопату брать?"],
	"Стас": ["Буду через пять минут. По моим часам.", "Буду минут через пять. По моим часам."],
	"Федя": ["Я с вами. Кузов пустой, совесть тоже.", "Я с вами. Кузов пустой, совесть чиста."],
	"Миха": ["А я думал, вы спите.", "А я думал, все уже спят."],
	"Оборбот": ["Записал. Премию пока не тратим.", "Отметил на карте. Премию пока не тратим."]
}

var replies: Array = []
var results: Array = []
var serial := 0
var silence := 7.0
var openings: Array = []
var visited := {}
var available: Array[Course] = []
var game: Node
var courses: Array[Course] = []
var grid := Grid.new()
var panel := RacePanel.new()
var phase := "":
	set(value):
		phase = value
		if game.touch != null:
			game.touch.sync()
var starts: Array[Vector3] = []
var course: Course
var heat: Heat
var refusal := ""
var prize := 0
var cases := Cases.new()
var selection := 1
var raised := false
var entry := 0
var saved := true
var best := {}
var record := false
var previous := {}
var notice := ""
var until := 0.0

func _init(scene: Node) -> void:
	game = scene
	layer = 8

func _ready() -> void:
	game.add_child(grid)
	add_child(panel)
	for key: String in Course.TABLE:
		courses.append(Course.new(game.world, key))
	refresh()
	hide()

func refresh() -> void:
	var overlay = game.map_overlay
	for track in courses:
		var open := track.key == cases.pending or cases.history.has(track.key)
		for index in game.story.current_mission_idx + 1:
			open = open or track.key in SEASON[index]
		if open and track not in available:
			available.append(track)
			starts.append(track.pose(0).origin)
			grid.build(track)
			openings.append(track.key)
			silence = 7.0
		elif not open and track in available:
			starts.remove_at(available.find(track))
			available.erase(track)
			grid.remove(track.key)
			openings.erase(track.key)
	overlay.starts.clear()
	overlay.fresh.clear()
	for index in available.size():
		var track := available[index]
		overlay.starts[track.spec.title] = starts[index]
		if not visited.has(track.key):
			overlay.fresh[track.spec.title] = true

func _process(delta: float) -> void:
	broadcast(delta)

func broadcast(delta: float) -> void:
	silence = maxf(0, silence - delta)
	if silence > 0 or (openings.is_empty() and replies.is_empty() and results.is_empty()):
		return
	if phase != "" or game.is_modal_open() or game._capture_mode or game.scam.duel != null:
		return
	if not game.rivals.stranded_id().is_empty() or game.hud.occupied() or (game.audio != null and game.audio.speaking()):
		return
	if game.ending != null and game.ending.pending():
		return
	silence = 4.0
	var stream: bool = game.story.stream_mode
	var cold: bool = game.story.get_reputation("karpyza") < 0
	if not results.is_empty():
		_result(results.pop_front(), cold, stream)
	elif not replies.is_empty():
		var driver: String = replies.pop_front()
		if driver != "Оборбот" or not game._quiet():
			game.hud.add_chat_message(driver, REPLIES[driver][int(stream)])
	else:
		var key: String = openings.pop_front()
		if key == "summary":
			game.hud.show_notice("НОЧНОЙ ЗАЧЁТ", ("Открыто стартов на карте — %d" if game.touch_mode else "Открыто стартов на карте — %d  ·  N") % available.size(), 7)
		else:
			_announce(courses[Course.TABLE.keys().find(key)], cold, stream)

func _announce(track: Course, cold: bool, stream: bool) -> void:
	var call := "Всем, кто на канале. " if not stream else "Всем водителям на канале. "
	if cold:
		call += "Условия для всех одни. "
	var kind := "спринт" if track.spec.laps == 1 else "кольцо, %d круга" % track.spec.laps
	var line := "%s%s, %s. Взнос %d ₽, первому %d ₽." % [call, track.spec.title, kind, track.fee, track.prize]
	for driver: Array in track.spec.crew:
		if driver[0] == "Карпыза":
			line += " Еду сам."
		else:
			replies.append(driver[0])
	if track.key in ["town", "forest", "north"]:
		replies.append("Миха" if track.key == "town" else "Оборбот")
	game.hud.show_notice("НОВЫЙ СТАРТ", track.spec.title, 7)
	game.hud.add_chat_message("Максим Карпыза", line, 22)

func _result(result: Array, cold: bool, stream: bool) -> void:
	var place: int = result[1]
	var title: String = Course.TABLE[result[0]].title
	var wins := ["Первым пришёл Миха.", "Лучшее время у Михи.", "Миха взял заезд."]
	var losses := ["Миха на %d-м месте.", "У Михи %d-е место.", "Миха пришёл %d-м."]
	var line: String = wins[serial % 3] if place == 1 else losses[serial % 3] % place
	if cold:
		line = "Место Михи в протоколе — %d." % place
	serial += 1
	game.hud.add_chat_message("Максим Карпыза", ("Всем на канале. " if stream else "Всем на частоте. ") + title + ". " + line)

func nearby(pos: Vector3) -> Dictionary:
	for index in starts.size():
		if starts[index].distance_to(pos) < 26:
			var track := available[index]
			visited[track.key] = true
			game.map_overlay.fresh.erase(track.spec.title)
			return {"kind": "race", "course": track, "hint": "%s  ·  %s" % [track.spec.title, "Остановитесь у старта" if game.truck.speed_kmh > 2 else "E  ·  Условия заезда"]}
	return {}

func offer(track: Course) -> void:
	if phase != "" or track not in available or game.truck.speed_kmh > 2:
		return
	course = track
	heat = Heat.new(track, game.truck.figures(track.spec.has("ice")))
	raised = false
	entry = course.fee
	refusal = course.refusal(game.cargo.is_loaded() or game.story.mission_stage == "LOADED", game.truck.trailer_coupled, not game.career.active_contract.is_empty() or game.story.mission_stage in ["TO_PICKUP", "SIGNAL", "TO_LAKHTA"], game.economy.rubles)
	game.autopilot.release()
	phase = "offer"
	game.truck.controls_enabled = false
	game.truck.clear_inputs()
	game.hud.hide()
	show()
	panel.queue_redraw()

func start() -> void:
	if phase != "offer" or not refusal.is_empty():
		return
	if game.economy.rubles < entry:
		return
	game.economy.rubles -= entry
	for courier: RoverAgent in game.world.couriers:
		var body := courier.get_parent() as Node3D
		previous[body] = body.process_mode
		body.process_mode = Node.PROCESS_MODE_DISABLED
		body.hide()
	for node: Node in [game.traffic, game.rivals, game.haulage, game.dps]:
		previous[node] = node.process_mode
		node.process_mode = Node.PROCESS_MODE_DISABLED
	game.traffic.hide()
	game.rivals.hide()
	game.truck.continuous_cd = true
	phase = "drive"
	heat = Heat.new(course, game.truck.figures(course.spec.has("ice")))
	if course.spec.has("bridge"):
		game.world.set_zsd_open(true)
		game.landmarks.set_zsd_gates_open(true)
	if course.spec.has("night"):
		game.world.update_time_of_day(1.4)
	grid.start(heat)
	_move(course.pose(0))

func _move(pose: Transform3D) -> void:
	game.relocate_truck(pose.origin + Vector3.UP * 0.35, pose.basis.get_euler().y)

func reset() -> void:
	if phase == "drive" and heat.countdown == 0:
		_move(heat.reset())
		_message("Возврат к воротам  +6 с")

func step(delta: float) -> void:
	panel.queue_redraw()
	if Input.is_action_just_pressed("quick_save"):
		_message("Старт и взнос сохранены" if game.save_progress() else "Сохранить не удалось")
	var accept := Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept")
	if phase == "cases":
		_choose(accept)
		return
	if phase == "result" and (not saved or not cases.pending.is_empty()):
		if accept:
			command(&"ui_accept")
		return
	if phase == "offer" and cases.rematch(course) and Input.is_action_just_pressed("handbrake"):
		command(&"raise")
		return
	if Input.is_action_just_pressed("ui_cancel"):
		command(&"ui_cancel")
		return
	if phase != "drive":
		game.truck.controls_enabled = false
		if accept:
			command(&"ui_accept")
		return
	if Input.is_action_just_pressed("toggle_autopilot"):
		_message("Автопилот вне зачёта")
	heat.advance(delta, game.truck.global_position, game.truck.linear_velocity)
	game.truck.controls_enabled = heat.countdown <= 0
	grid.update(heat)
	if heat.finished():
		finish()

func command(action: StringName) -> void:
	match action:
		&"ui_cancel":
			if phase == "drive":
				phase = "quit"
				game.truck.freeze = true
			elif phase == "quit":
				game.truck.freeze = false
				phase = "drive"
			elif phase == "cases":
				if cases.chosen != -1:
					_accept()
			elif phase != "result" or (saved and cases.pending.is_empty()):
				close()
		&"ui_accept":
			_accept()
		&"raise":
			if phase == "offer" and cases.rematch(course):
				raised = not raised
				entry = course.fee + (course.prize if raised else 0)
		&"race_reset":
			reset()
		&"case_0", &"case_1", &"case_2":
			if phase == "cases" and cases.chosen == -1:
				pick(int(String(action).right(1)))
	panel.queue_redraw()

func _accept() -> void:
	match phase:
		"offer":
			if refusal.is_empty():
				start()
			else:
				close()
		"quit":
			_move(course.pose(0))
			close()
		"result":
			if not saved or not cases.pending.is_empty():
				saved = game.save_progress()
			if saved:
				if cases.pending.is_empty():
					close()
				else:
					phase = "cases"
		"cases":
			if cases.chosen == -1:
				pick(selection)
			else:
				if not saved:
					saved = game.save_progress()
				if saved:
					close()

func finish() -> void:
	if phase != "drive" or not heat.finished():
		return
	phase = "result"
	prize = heat.reward()
	game.economy.rubles += prize
	game.career.earn_rating([0.025, 0.012, 0.004][heat.place() - 1])
	record = heat.elapsed < best.get(course.key, INF)
	if record:
		best[course.key] = heat.elapsed
	game.truck.controls_enabled = false
	game.truck.freeze = true
	game.truck.linear_velocity = Vector3.ZERO
	game.truck.angular_velocity = Vector3.ZERO
	if course.spec.has("bridge"):
		_move(course.pose(0))
	if heat.place() == 1:
		cases.seal(course, raised, heat.models[0])
	results.append([course.key, heat.place()])
	selection = 1
	saved = game.save_progress()

func _choose(accept: bool) -> void:
	if cases.chosen != -1:
		if accept or Input.is_action_just_pressed("ui_cancel"):
			_accept()
		return
	for index in 3:
		if Input.is_action_just_pressed("vehicle_" + str(index + 1)):
			pick(index)
			return
	if Input.is_action_just_pressed("steer_left") or Input.is_action_just_pressed("ui_left"):
		selection = wrapi(selection - 1, 0, 3)
	if Input.is_action_just_pressed("steer_right") or Input.is_action_just_pressed("ui_right"):
		selection = wrapi(selection + 1, 0, 3)
	if accept:
		pick(selection)

func pick(index: int) -> void:
	if phase != "cases" or cases.pending.is_empty():
		return
	cases.claim(index, course, game.career, game.economy)
	if game._yard != null:
		game._yard.refresh()
	saved = game.save_progress()
	panel.queue_redraw()

func close() -> void:
	if phase == "":
		return
	if phase == "quit":
		game._queue_save()
	if course.spec.has("bridge"):
		game.world.set_zsd_open(game.career.can_use_zsd())
		game.landmarks.set_zsd_gates_open(game.career.zsd_pass_tier == "FREE" or game.career.zsd_crossing_active)
	if course.spec.has("night"):
		game.world.update_time_of_day(game.economy.hour)
	grid.clear()
	for node: Node in previous:
		node.process_mode = previous[node]
	for courier: RoverAgent in game.world.couriers:
		if previous.has(courier.get_parent()):
			courier.get_parent().show()
	previous.clear()
	game.traffic.show()
	game.rivals.show()
	game.hud.show()
	game.truck.freeze = false
	game.truck.continuous_cd = false
	game.truck.controls_enabled = true
	phase = ""
	notice = ""
	hide()

func snapshot(payload: Dictionary) -> void:
	payload.races = {"serial": serial, "results": results.duplicate(true), "replies": replies.duplicate(), "visited": visited.keys(), "openings": openings.duplicate(), "best": best.duplicate(), "cases": cases.snapshot()}
	if phase in ["drive", "quit"]:
		var pose := course.pose(0)
		payload.economy.rubles += entry
		payload.truck_pos = [pose.origin.x, pose.origin.y + 0.35, pose.origin.z]
		payload.truck_yaw = pose.basis.get_euler().y

func restore(data: Dictionary) -> void:
	close()
	var state: Dictionary = data.races if data.get("races") is Dictionary else {}
	best.clear()
	if state.get("best") is Dictionary:
		for key in Course.TABLE:
			var value: Variant = state.best.get(key)
			if (value is float or value is int) and value > 0:
				best[key] = value
	cases.restore(state.cases if state.get("cases") is Dictionary else {})
	silence = 7.0
	replies.clear()
	results.clear()
	serial = int(state.serial) if state.get("serial") is float or state.get("serial") is int else 0
	if state.get("replies") is Array:
		for driver in state.replies:
			if REPLIES.has(driver):
				replies.append(driver)
	if state.get("results") is Array:
		for result in state.results:
			if result is Array and result.size() == 2 and Course.TABLE.has(result[0]) and result[1] in [1, 2, 3]:
				results.append(result)
	visited.clear()
	if state.get("visited") is Array:
		for key in state.visited:
			if Course.TABLE.has(key):
				visited[key] = true
	for key in cases.history:
		visited[key] = true
	if not cases.pending.is_empty():
		visited[cases.pending] = true
	refresh()
	openings.clear()
	if state.get("openings") is Array:
		for key in state.openings:
			if (key == "summary" or Course.TABLE.has(key)) and key not in openings:
				openings.append(key)
	else:
		openings.append("summary")
	if not cases.pending.is_empty():
		course = courses[Course.TABLE.keys().find(cases.pending)]
		phase = "cases"
		game.truck.controls_enabled = false
		game.truck.freeze = true
		game.hud.hide()
		selection = 1
		show()
		panel.queue_redraw()

func _message(text: String) -> void:
	notice = text
	until = heat.elapsed + 3 if phase == "drive" else 0.0
