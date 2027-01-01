extends Control
## Visor timing strip, direction pointer and race cards.

const Course := preload("res://scripts/race_course.gd")
const Touch := preload("res://scripts/touch_controls.gd")
const INK := Color("091722f4")
const AMBER := Color("ffbf5b")
const ICE := Color("73f3d9")
const PAPER := Color("edf5f2")
const MUTED := Color("9ab7c6")
const RED := Color("ff7968")

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var race := get_parent()
	if not race.visible:
		return
	if race.phase == "offer":
		_offer(race)
		return
	if race.phase == "cases":
		_cases(race)
		return
	if race.phase == "drive":
		_visor(race)
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.06, 0.38))
	draw_set_transform(size * 0.5)
	draw_rect(Rect2(-375, -214, 750, 428), INK)
	draw_rect(Rect2(-375, -214, 750, 4), AMBER)
	_text("НЕВСКАЯ  ГУБА    /    НОЧНОЙ  ЗАЧЁТ     •     2033", -160, 16, AMBER)
	_text(race.course.spec.title, -103, 34, PAPER)
	match race.phase:
		"quit":
			_text("Сойти с дистанции?", -30, 28, PAPER)
			_text("Машина вернётся на старт, взнос останется в кассе", 18, 19, MUTED)
			if not race.game.touch_mode:
				_text("E   Сойти                     Esc   Продолжить", 158, 21, AMBER)
		"result":
			_text("%d место     /     %s" % [race.heat.place(), _time(race.heat.elapsed)], -25, 38, ICE, preload("res://assets/fonts/digits.tres"))
			_text("Личный рекорд" if race.record else "Лучшее время   " + _time(race.best[race.course.key]), 19, 20, PAPER)
			_text("+%d ₽     •     Рейтинг начислен" % race.prize, 74, 22, AMBER)
			if race.game.touch_mode:
				if not race.saved:
					_text("Нет записи на диск", 102, 18, RED)
			elif not race.saved:
				_text("Нет записи на диск  ·  E   Повторить", 158, 21, RED)
			else:
				_text("E   На линию" if race.cases.pending.is_empty() else "E   К чемоданам", 158, 21, PAPER)

func _offer(race: Node) -> void:
	var track = race.course
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.06, 0.52))
	draw_set_transform(size * 0.5)
	draw_rect(Rect2(-580, -322, 1160, 644), INK)
	draw_rect(Rect2(-580, -322, 1160, 4), AMBER)
	_text("НЕВСКАЯ  ГУБА    /    НОЧНОЙ  ЗАЧЁТ     •     2033", -280, 16, AMBER)
	_text(track.spec.title, -233, 34, PAPER)
	_field(race)
	draw_set_transform(size * 0.5 + Vector2(-285, 0))
	var kind := "Спринт" if track.spec.laps == 1 else "Кольцо  •  %d круга" % track.spec.laps
	_text("%s    /    %.2f км    /    %s" % [kind, track.length() / 1000, ["Стажёр", "Водитель", "Мастер"][track.spec.level]], -158, 20, ICE)
	_text("%s   /   Без груза и прицепа" % ("Ночной лес" if track.spec.has("night") else track.surface.capitalize()), -128, 17, MUTED)
	_map(race, Rect2(size * 0.5 + Vector2(-547, -108), Vector2(525, 211)), true)
	draw_set_transform(size * 0.5 + Vector2(-285, 0))
	_text("Старт — бирюзовая точка   /   Финиш — флаг   /   Виражи — жёлтые точки", 126, 13, MUTED)
	draw_set_transform(size * 0.5 + Vector2(0, 124))
	draw_line(Vector2(-540, 17), Vector2(540, 17), Color("375362"), 1)
	_text("Взнос  %d ₽     /     Призы  %d  ·  %d  ·  %d ₽     /     Победа за вычетом взноса  %+d ₽" % [race.entry, track.prize, roundi(track.prize * 0.58), roundi(track.prize * 0.25), track.prize - race.entry], 58, 19, AMBER)
	if race.refusal.is_empty():
		if track.spec.has("bridge"):
			_text("ЗСД открыт на время гонки   ·   После финиша возврат на старт", 128, 15, MUTED)
		if race.entry > race.game.economy.rubles:
			var shortage := "Не хватает %d ₽" % ceili(race.entry - race.game.economy.rubles)
			_text(shortage if race.game.touch_mode else shortage + "   ·   Пробел   Снизить ставку", 102, 18, RED)
		elif race.cases.rematch(track):
			var stake := "Ставка повышена" if race.raised else "Реванш за документы  +%d ₽" % track.prize
			if not race.game.touch_mode:
				stake = "Пробел   Обычный заезд" if race.raised else "Пробел   " + stake
			_text(stake, 102, 18, ICE)
		elif not race.cases.history.has(track.key):
			_text("За победу   /   Шанс забрать " + TruckController.VEHICLES[race.heat.models[0]].name, 102, 18, ICE)
		elif race.best.has(track.key):
			_text("Рекорд  " + _time(race.best[track.key]), 102, 18, MUTED)
		if not race.game.touch_mode:
			_text("E   На старт                     Esc   Уехать", 163, 21, PAPER)
	else:
		_text(race.refusal, 107, 18, RED)
		if not race.game.touch_mode:
			_text("Esc   Уехать", 163, 21, PAPER)

func _field(race: Node) -> void:
	var heat = race.heat
	for axis in 4:
		draw_set_transform(size * 0.5 + Vector2(52 + axis * 142, -171))
		_text(["Скорость", "Разгон", "Торможение", "Управляемость"][axis], 0, 15, MUTED)
	for row in 3:
		var y := -134 + row * 96
		var figures: Vector4 = heat.player
		var title: String = "Миха   /   " + race.game.truck.vehicle_name
		var color := AMBER
		draw_set_transform(size * 0.5 + Vector2(265, y))
		if row > 0:
			var driver: String = heat.course.spec.crew[row - 1][0]
			figures = heat.paces[row - 1].figures
			title = driver + "   /   " + TruckController.VEHICLES[heat.models[row - 1]].name
			color = ICE
			_text(heat.DRIVERS[driver][3], 50, 15, MUTED)
		_text(title, 0, 19, PAPER)
		for axis in 4:
			var ratio: float = figures[axis] / maxf(heat.player[axis], 0.001)
			var x := -273 + axis * 142
			draw_rect(Rect2(x, 15, 88, 9), Color("304858"))
			draw_rect(Rect2(x, 15, 77 * ratio, 9), color)
			draw_line(Vector2(x + 77, 12), Vector2(x + 77, 27), PAPER, 1)
			var label := "%+d%%" % roundi((ratio - 1) * 100) if row > 0 else "100%"
			draw_string(ThemeDB.fallback_font, Vector2(x + 91, 24), label, HORIZONTAL_ALIGNMENT_CENTER, 39, 13, PAPER)

func _visor(race: Node) -> void:
	var heat = race.heat
	_map(race, Rect2(30, size.y - (251 + Touch.LIFT + race.game.hud.touch_bottom if race.game.touch_mode else 289.0), 322, 251), false)
	var truck: TruckController = race.game.truck
	var target: Vector3 = heat.course.pose(heat.course.gates[heat.gate]).origin
	var delta := truck.global_basis.inverse() * (target - truck.global_position)
	var gap: float = heat.progress - maxf(heat.distances[0], heat.distances[1])
	draw_set_transform(Vector2(size.x * 0.5, 0))
	draw_rect(Rect2(-387, 28, 774, 78), INK)
	draw_rect(Rect2(-387, 104, 774 * heat.progress / heat.course.length(), 3), ICE)
	_text("%d / 3       %s       %s       %+d м" % [heat.place(), heat.course.spec.title, _time(heat.elapsed), roundi(gap)], 61, 22, PAPER)
	var lap := "" if heat.course.spec.laps == 1 else "КРУГ  %d / %d      •      " % [heat.lap(), heat.course.spec.laps]
	_text("%sВОРОТА   %d / %d        •        %d м        •        %d км/ч" % [lap, heat.gate, heat.course.gates.size() - 1, roundi(delta.length()), roundi(truck.speed_kmh)], 89, 16, ICE)
	if not race.game.touch_mode:
		_text("R   К воротам  +6 с             Esc   Сойти", size.y - 36, 18, PAPER)
	if heat.countdown > 0:
		_text(str(ceili(heat.countdown)), size.y * 0.45, 98, AMBER, preload("res://assets/fonts/digits.tres"))
	elif heat.wrong:
		_text("ВСТРЕЧНОЕ НАПРАВЛЕНИЕ", 224, 29, RED)
	elif heat.elapsed < race.until:
		_text(race.notice, 224, 22, AMBER)
	draw_set_transform(Vector2(size.x * 0.5, 152), atan2(delta.x, -delta.z))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -27), Vector2(23, 18), Vector2(0, 7), Vector2(-23, 18)]), AMBER)

func _map(race: Node, box: Rect2, offer: bool) -> void:
	var track: Course = race.course
	var heat = race.heat
	draw_set_transform(Vector2.ZERO)
	draw_rect(box, Color("0d2232f5"))
	draw_rect(box, Color("385667"), false, 1)
	var room := box.grow(-22 if offer else -32)
	if not offer:
		room.size.y -= 27
	var ratio := minf(room.size.x / maxf(1, track.bounds.size.x), room.size.y / maxf(1, track.bounds.size.y))
	var origin := room.get_center() - track.bounds.get_center() * ratio
	draw_set_transform(origin, 0, Vector2.ONE * ratio)
	draw_polyline(track.outline, Color("03101b"), 9 / ratio, true)
	draw_polyline(track.outline, PAPER, 4 / ratio, true)
	if not offer:
		var index := floori(track.distance(heat.progress) / Course.INTERVAL)
		if index > 0:
			draw_polyline(track.outline.slice(0, index + 1), Color("507080"), 4 / ratio, true)
	draw_set_transform(origin)
	if offer:
		for turn in track.turns:
			draw_circle(turn * ratio, 6, INK)
			draw_circle(turn * ratio, 4, AMBER)
	var start := track.outline[0] * ratio
	var finish := track.outline[-1] * ratio
	draw_circle(start, 8, INK)
	draw_circle(start, 5, ICE)
	draw_line(finish, finish + Vector2(0, -19), PAPER, 2)
	for x in 4:
		for y in 3:
			draw_rect(Rect2(finish + Vector2(x * 4, -20 + y * 4), Vector2(4, 4)), PAPER if (x + y) % 2 == 0 else INK)
	if offer:
		return
	var gate := track.lane.point(track.distance(track.gates[heat.gate])) * ratio
	draw_circle(gate, 15, ICE, false, 2.5, true)
	var pos: Vector3 = race.game.truck.global_position
	var arrow := Vector2(pos.x, pos.z) * ratio
	arrow = arrow.clamp(box.position - origin + Vector2.ONE * 16, box.end - origin - Vector2.ONE * 16)
	for index in heat.distances.size():
		var spot := track.lane.point(track.distance(heat.distances[index])) * ratio
		var color := Color(track.kit(index).paint.cab.color)
		var offset := Vector2(-23, -22) if index == 0 else Vector2(23, 22)
		var pin := (spot + offset).clamp(box.position - origin + Vector2.ONE * 15, box.end - origin - Vector2(15, 36))
		draw_line(spot, pin, PAPER, 1.5)
		draw_circle(pin, 14, PAPER)
		draw_circle(pin, 12, color)
		draw_set_transform(origin + pin)
		_text(track.spec.crew[index][0].left(1), 6, 16, PAPER)
		draw_set_transform(origin)
	var nose: Vector3 = -race.game.truck.global_basis.z
	draw_set_transform(origin + arrow, atan2(nose.x, -nose.z))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(10, 10), Vector2(0, 5), Vector2(-10, 10)]), AMBER)
	draw_set_transform(box.get_center())
	_text("КРУГ   %d / %d" % [heat.lap(), track.spec.laps] if track.spec.laps > 1 else "ДО ФИНИША   %.2f км" % [(track.length() - heat.progress) / 1000], box.size.y / 2 - 14, 16, ICE)

func _time(seconds: float) -> String:
	return "%02d:%05.2f" % [int(seconds / 60), fmod(seconds, 60)]

func _text(value: String, y: float, height: int, color: Color, font: Font = ThemeDB.fallback_font) -> void:
	var spot := Vector2(-font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x * 0.5, y)
	draw_string_outline(font, spot, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 5, Color("04101b"))
	draw_string(font, spot, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)

func _cases(race: Node) -> void:
	var opened: bool = race.cases.chosen != -1
	var center := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.025, 0.05, 0.58))
	draw_set_transform(center)
	draw_rect(Rect2(-510, -278, 1020, 546), INK)
	draw_rect(Rect2(-510, -278, 1020, 4), AMBER)
	_text("ГАРАЖНЫЙ ПРОТОКОЛ    /    " + race.course.spec.crew[0][0].to_upper(), -222, 17, AMBER)
	_text("Пломбы сняты" if opened else "Один чемодан на выбор", -172, 32, PAPER)
	_text("Что взял, то и твоё" if opened else "Документы, наличные и запчасти  ·  Угадать придётся без Оборбота", -133, 18, MUTED)
	draw_colored_polygon(PackedVector2Array([Vector2(-395,-90), Vector2(395,-90), Vector2(485,155), Vector2(-485,155)]), Color("254553"))
	for side in [-1, 1]:
		draw_line(Vector2(366 * side, -89), Vector2(434 * side, 155), Color("577584"), 4)
		draw_line(Vector2(363 * side, -89), Vector2(431 * side, 155), INK, 4)
	draw_rect(Rect2(-485, 155, 970, 8), Color("91acb7"))
	for index in 3:
		var selected: bool = index == (race.cases.chosen if opened else race.selection)
		draw_set_transform(center + Vector2((index - 1) * 276, 35))
		_case(index, selected, race.cases.contents[index] if opened else "")
	draw_set_transform(center)
	if opened:
		_text(race.cases.receipt, 207, 21, ICE)
		if not race.game.touch_mode:
			_text("E   На линию" if race.saved else "Нет записи на диск   /   E   Повторить", 243, 17, PAPER)
	elif not race.game.touch_mode:
		_text("1    2    3     Выбрать сразу           /           A   D     Листать           /           E     Вскрыть", 226, 19, PAPER)

func _case(index: int, selected: bool, prize: String) -> void:
	var tint := AMBER if selected else Color("92a6af")
	draw_rect(Rect2(-115, -43, 230, 129), Color("0d2028"))
	draw_rect(Rect2(-115, -54, 230, 124), tint)
	draw_rect(Rect2(-111, -50, 222, 116), Color("152533"))
	draw_rect(Rect2(-30, 82, 60, 12), tint, false, 5)
	for side in [-1, 1]:
		draw_rect(Rect2(side * 68 - 9, 68, 18, 19), Color("c49f65"))
	if prize.is_empty():
		draw_rect(Rect2(-105, -44, 210, 104), Color("394b59"))
		for side in [-1, 1]:
			draw_rect(Rect2(side * 68 - 7, -47, 14, 111), Color("92806c"))
		draw_circle(Vector2(0, 6), 32, Color("b23628"))
		draw_arc(Vector2(0, 6), 27, 0, TAU, 48, Color("f49063"), 2, true)
		_text("%02d" % (index + 1), 16, 26, PAPER)
		return
	draw_rect(Rect2(-115, -131, 230, 73), tint)
	draw_rect(Rect2(-110, -126, 220, 64), Color("243542"))
	_text("ВЫБРАН" if selected else "№ %d" % (index + 1), -87, 17, tint)
	match prize:
		"truck":
			draw_rect(Rect2(-23, -38, 46, 55), PAPER)
			for line in 4:
				draw_line(Vector2(-17, -29 + line * 6), Vector2(14, -29 + line * 6), INK, 2)
			draw_circle(Vector2(10, 5), 8, RED)
			_text("Документы", 49, 18, tint)
		"money":
			for note in 4:
				draw_rect(Rect2(-41 + note * 3, -33 + note * 3, 73, 34), Color("589980"))
				draw_rect(Rect2(-41 + note * 3, -33 + note * 3, 73, 34), ICE, false, 2)
			draw_rect(Rect2(-8, -33, 15, 43), PAPER)
			_text("900 ₽", 49, 18, tint)
		"part":
			draw_arc(Vector2(0,-11), 20, 0, TAU, 48, MUTED, 11, true)
			draw_arc(Vector2(0,-11), 23, -1.0, 1.0, 20, RED, 12, true)
			_text("Запчасти", 49, 18, tint)
