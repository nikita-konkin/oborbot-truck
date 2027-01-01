class_name MapOverlay
extends CanvasLayer
## MapOverlay renders an interactive retro-2033 tactical map of the full Neva
## Bay ring. All static layers (DEM, coastline, metric grid, 3,505 roads, 1,200
## buildings, ice hazards) are pre-baked ONCE into a crisp 1024x1024 texture so
## runtime redraws only draw 1 texture blit + dynamic POI/vehicle markers.

signal waypoint_changed(active: bool, pos: Vector3)
signal travel_requested(town: String)
signal teleport_requested(pos: Vector3)
signal layers_changed()
signal autopilot_requested()

const Touch := preload("res://scripts/touch_controls.gd")
const TOWNS := {
	"Песочный": "pesochny",
	"Сертолово": "sertolovo",
	"Сестрорецк": "sestroretsk_garage",
	"Зеленогорск": "zelenogorsk",
	"Кронштадт": "kronstadt",
	"Бронка": "bronka",
	"Петергоф": "peterhof",
	"Арфа": "arfa",
	"Чёрная Речка": "chernaya_rechka",
}

const Labels := preload("res://scripts/map_labels.gd")
const Legend := preload("res://scripts/map_legend.gd")
const Planner := preload("res://scripts/route_planner.gd")
const MAP_RES := 1024
const CRIMSON := Color("d13228")
const AMBER := Color("f0b84b")
const PHOSPHOR := Color("62de8c")
const CYAN := Color("efe4c6")
const DANGER := Color("e8453c")
const SINO_FONT_PATH := "res://assets/fonts/orbita_vr_sino.ttf"
const DAM_COLOR := Color(0.95, 0.42, 0.34)
const ZSD_COLOR := Color(0.32, 0.96, 0.56)
const TRAIL_COLOR := Color(0.42, 0.62, 0.40)
const LOCAL_COLOR := Color(0.76, 0.58, 0.30)
const HOUSE_COLOR := Color(0.76, 0.56, 0.26)
const DRIFT_COLOR := Color(0.75, 0.84, 0.94)
const DEEP_COLOR := Color(0.36, 0.45, 0.50)
const THIN_ICE_COLOR := Color(0.88, 0.25, 0.24)
const TRAFFIC_COLOR := Color(1.0, 0.90, 0.48, 0.88)
const ROVER_COLOR := Color(1.0, 0.48, 0.16)
const HELL_COLOR := Color("ff6c8c")
const CARGO_COLOR := Color(0.82, 0.62, 1.0)
const LEGEND := [
	["arrow", PHOSPHOR, "Вы"],
	["race", AMBER, "Старт гонки"],
	["place", PHOSPHOR, "Гараж"],
	["place", AMBER, "АЗС"],
	["place", CARGO_COLOR, "Точка погрузки, объект"],
	["place", DANGER, "Пост, КПП"],
	["line", AMBER, "Шоссе"],
	["thin", LOCAL_COLOR, "Местная дорога"],
	["thin", TRAIL_COLOR, "Лесная тропа"],
	["line", DAM_COLOR, "Дамба"],
	["line", DANGER, "Стена мегаполиса"],
	["line", PHOSPHOR, "ЗСД или маршрут к цели"],
	["line", CYAN, "Маршрут к вашей метке"],
	["cross", CYAN, "Ваша метка"],
	["area", DEEP_COLOR, "Глубокий снег"],
	["dot", DRIFT_COLOR, "Сугроб"],
	["dot", THIN_ICE_COLOR, "Тонкий лёд"],
	["dot", TRAFFIC_COLOR, "Попутные машины"],
	["dot", ROVER_COLOR, "Робот-ровер"],
	["crew", CYAN, "Водители других ТК"],
	["sos", Color("ff92d0"), "Водитель просит помощи"],
]

var starts := {}
var fresh := {}
var world: WorldBuilder = null
var truck: TruckController = null
var trailer: TrailerController = null
var traffic: TrafficManager = null
var rivals: RivalEvents = null
var hell_shortcut: HellShortcut = null

var travelling := false
var touch_mode := false
var _bar: HBoxContainer
var _travel_key: Button
var _test_key: Button
var testing_allowed := false
var test_teleport_mode := false
var _warning := ""
var restriction: Callable
var target_route: PackedVector2Array = PackedVector2Array()
var target_pos: Vector3 = Vector3.ZERO
var has_target: bool = false
var target_label: String = ""
var selected_route: PackedVector2Array = PackedVector2Array()
var has_waypoint: bool = false
var waypoint_pos: Vector3 = Vector3.ZERO

var _view: MapView = null
var _baked_tex: ImageTexture = null
var _plain: ImageTexture
var layers := preload("res://scripts/map_layers.gd").new()
var _zoom: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _hover_screen: Vector2 = Vector2(-1.0, -1.0)
var _redraw_accum: float = 0.0


const POI_LABELS := {
	"sestroretsk_garage": ["СЕСТРОРЕЦК · ГАРАЖ", PHOSPHOR],
	"sestroretsk_azs": ["АЗС №14 · 4.92 ₽", AMBER],
	"zelenogorsk_azs": ["АЗС №21", AMBER],
	"kronstadt_azs": ["АЗС №122", AMBER],
	"bronka_azs": ["АЗС №33", AMBER],
	"gorskaya_azs": ["АЗС №19", AMBER],
	"pesochny_azs": ["АЗС №41", AMBER],
	"arfa_azs": ["АЗС №42", AMBER],
	"kotlin_azs": ["АЗС №123", AMBER],
	"lakhta_azs": ["АЗС №20", AMBER],
	"forest_azs": ["АЗС №43", AMBER],
	"north_azs": ["АЗС №22", AMBER],
	"south_azs": ["АЗС №8", AMBER],
	"strelna_azs": ["АЗС №9", AMBER],
	"peterhof_azs": ["АЗС №7", AMBER],
	"gsk_u_deda": ["ГСК «У ДЕДА»", PHOSPHOR],
	"zelenogorsk": ["ЗЕЛЕНОГОРСК", CARGO_COLOR],
	"dam_dps_post": ["ДПС ДАМБА", DANGER],
	"kronstadt": [WorldBuilder.KRONSTADT_GARAGE_NAME, PHOSPHOR],
	"crystal_island": ["МЫС РИФ · ЕЛ-000007", CYAN],
	"tunnel_s1": ["ТОННЕЛЬ С-1", CARGO_COLOR],
	"bronka": ["БРОНКА", CARGO_COLOR],
	"peterhof": ["ПЕТЕРГОФ", CARGO_COLOR],
	"pesochny": ["ПЕСОЧНЫЙ", CARGO_COLOR],
	"sertolovo": ["СЕРТОЛОВО", CARGO_COLOR],
	"arfa": ["АРФА", CARGO_COLOR],
	"chernaya_rechka": ["ЧЁРНАЯ РЕЧКА", CARGO_COLOR],
	"kpp_lakhta": ["КПП ЛАХТА (6А)", DANGER],
	"kpp_strelna": ["КПП СТРЕЛЬНА (6Б)", DANGER],
}

class MapView:
	extends Control
	## Draws the map and turns pointer positions into map commands.

	const PAD_X := 64.0
	const PAD_TOP := 56.0
	const PAD_BOTTOM := 76.0
	const TITLES := ["★ КАРТА · КОЛЬЦО НЕВСКОЙ ГУБЫ · ГОСТ 2033  [导航]", "★ КАРТА · КОЛЬЦО НЕВСКОЙ ГУБЫ", "★ КАРТА"]

	var overlay: MapOverlay = null
	var font: Font = null
	var _legend := Legend.new(LEGEND)
	var _captions: Array = []
	var _markers: Array[Rect2] = []
	var _towns: Dictionary[Rect2, String] = {}
	var _finger := -1
	var _origin := Vector2.ZERO
	var _sliding := false

	func _ready() -> void:
		font = ThemeDB.fallback_font

	func _map_rect() -> Rect2:
		var beside := _fitted(Vector2(Legend.GAP + Legend.COLUMN_W, 0.0))
		var above := _fitted(Vector2(0.0, _legend.band(maxf(320.0, size.x - PAD_X * 2.0)).y))
		return beside if beside.size.x >= above.size.x else above

	func _fitted(reserved: Vector2) -> Rect2:
		var top := PAD_TOP + (Touch.ROW if overlay.touch_mode else 0.0)
		var room := (size - Vector2(PAD_X * 2.0, top + PAD_BOTTOM) - reserved).max(Vector2(320.0, 240.0))
		var span := Vector2(overlay.world.terrain_x_max - overlay.world.terrain_x_min, overlay.world.terrain_z_max - overlay.world.terrain_z_min).max(Vector2.ONE)
		var area := span * minf(room.x / span.x, room.y / span.y)
		return Rect2(Vector2((size.x - area.x - reserved.x) * 0.5, top + (room.y - area.y) * 0.5), area)

	func _legend_rect(rect: Rect2) -> Rect2:
		if rect.is_equal_approx(_fitted(Vector2(Legend.GAP + Legend.COLUMN_W, 0.0))):
			return Rect2(Vector2(rect.end.x + Legend.GAP, rect.position.y + 6.0), Vector2(Legend.COLUMN_W, rect.size.y - 6.0) if overlay.touch_mode else _legend.column())
		var width := size.x - PAD_X * 2.0
		return Rect2(Vector2(PAD_X, rect.end.y + PAD_BOTTOM - 8.0), _legend.band(width))

	func _world_to_screen(wx: float, wz: float, rect: Rect2) -> Vector2:
		var u := (wx - overlay.world.terrain_x_min) / maxf(1.0, overlay.world.terrain_x_max - overlay.world.terrain_x_min)
		var v := (wz - overlay.world.terrain_z_min) / maxf(1.0, overlay.world.terrain_z_max - overlay.world.terrain_z_min)
		var base := rect.position + Vector2(u * rect.size.x, v * rect.size.y)
		var center := rect.get_center()
		return center + (base - center) * overlay._zoom + overlay._pan_offset

	func _screen_to_world(screen_pos: Vector2, rect: Rect2) -> Vector3:
		var center := rect.get_center()
		var base := center + (screen_pos - center - overlay._pan_offset) / maxf(0.1, overlay._zoom)
		var u := clampf((base.x - rect.position.x) / maxf(1.0, rect.size.x), 0.0, 1.0)
		var v := clampf((base.y - rect.position.y) / maxf(1.0, rect.size.y), 0.0, 1.0)
		var wx := lerpf(overlay.world.terrain_x_min, overlay.world.terrain_x_max, u)
		var wz := lerpf(overlay.world.terrain_z_min, overlay.world.terrain_z_max, v)
		return Vector3(wx, overlay.world.sample_height(wx, wz), wz)

	func _mode_chip_rect(rect: Rect2) -> Rect2:
		return Rect2(_header_end(rect) - 325.0, rect.position.y - 36.0, 208.0, 26.0)

	func _test_rect(rect: Rect2) -> Rect2:
		return Rect2(_header_end(rect) - 511.0, rect.position.y - 36.0, 178.0, 26.0)

	func _header_end(rect: Rect2) -> float:
		return maxf(rect.end.x, _legend_rect(rect).end.x)

	func _title(title_f: Font, room: float) -> String:
		for title: String in TITLES:
			if title_f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17).x <= room:
				return title
		return TITLES[-1]

	func _gui_input(event: InputEvent) -> void:
		if overlay == null or overlay.world == null:
			return
		var rect := _map_rect()
		if overlay.shortcut(event):
			accept_event()
			return
		if overlay.touch_mode and _touch(event, rect):
			accept_event()
			return
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				zoom(1.22)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				zoom(1.0 / 1.22)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				if _tap(rect, event.position, event.shift_pressed):
					accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				if event.pressed and rect.has_point(event.position):
					overlay._dragging = true
					if not overlay.travelling:
						overlay.clear_waypoint()
					queue_redraw()
				elif not event.pressed:
					overlay._dragging = false
				accept_event()
			elif event.button_index == MOUSE_BUTTON_MIDDLE:
				overlay._dragging = event.pressed
				accept_event()
		elif event is InputEventMouseMotion:
			overlay._hover_screen = event.position
			if overlay._dragging:
				_pan(rect, event.relative)
				accept_event()
			queue_redraw()

	func zoom(factor: float) -> void:
		overlay._zoom = clampf(overlay._zoom * factor, 1.0, 6.0)
		if factor < 1.0 and overlay._zoom <= 1.01:
			overlay._pan_offset = Vector2.ZERO
		queue_redraw()

	func _pan(rect: Rect2, motion: Vector2) -> void:
		var limit := rect.size * 0.48 * (overlay._zoom - 1.0)
		overlay._pan_offset = (overlay._pan_offset + motion).clamp(-limit, limit)
		queue_redraw()

	func _tap(rect: Rect2, spot: Vector2, mark: bool) -> bool:
		if not overlay.travelling and overlay.layers.press(_legend_rect(rect), spot):
			overlay.layers_changed.emit()
		elif not overlay.touch_mode and overlay.testing_allowed and _test_rect(rect).has_point(spot):
			overlay.toggle_test()
		elif not overlay.touch_mode and _mode_chip_rect(rect).has_point(spot):
			overlay.toggle_travel()
		elif overlay.travelling:
			var town := _town(spot)
			if not town.is_empty():
				overlay.travel_requested.emit(town)
		elif rect.has_point(spot):
			var point := _screen_to_world(spot, rect)
			for start: Vector3 in overlay.starts.values() if overlay.layers.enabled("races") else []:
				if _world_to_screen(start.x, start.z, rect).distance_to(spot) <= (22 if overlay.touch_mode else 10):
					point = start
					break
			if overlay.test_teleport_mode and not mark:
				overlay.teleport_requested.emit(point)
			else:
				overlay.set_waypoint(point)
		else:
			return false
		queue_redraw()
		return true

	func _touch(event: InputEvent, rect: Rect2) -> bool:
		if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
			return true
		if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
			var index: int = event.index if event is InputEventScreenTouch else -2
			if event.pressed and _finger == -1:
				_finger = index
				_origin = event.position
				_sliding = false
			elif not event.pressed and _finger == index:
				_finger = -1
				if not _sliding and not event.canceled:
					_tap(rect, event.position, false)
			return true
		if event is InputEventScreenDrag or (event is InputEventMouseMotion and _finger == -2):
			var index: int = event.index if event is InputEventScreenDrag else -2
			if index == _finger and rect.has_point(_origin):
				if _sliding or _origin.distance_to(event.position) > 12:
					_sliding = true
					_pan(rect, event.relative)
			return true
		return false

	func _draw() -> void:
		if overlay == null or overlay.world == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.036, 0.024, 0.95))
		var rect := _map_rect()
		_captions.clear()
		_markers.clear()
		if not overlay.travelling:
			if overlay.layers.legend:
				_legend.draw(self, font, _legend_rect(rect).grow_side(SIDE_TOP, -30.0 if overlay.touch_mode else 0.0))
			overlay.layers.draw(self, font, _legend_rect(rect), overlay._hover_screen)

		var title_f: Font = ResourceLoader.load(SINO_FONT_PATH) as Font if ResourceLoader.exists(SINO_FONT_PATH) else font
		draw_line(Vector2(rect.position.x, rect.position.y - 6.0), Vector2(_header_end(rect), rect.position.y - 6.0), Color(CRIMSON, 0.85), 2.0)
		var test := _test_rect(rect)
		var room := (test.position.x if overlay.testing_allowed else _mode_chip_rect(rect).position.x) - rect.position.x - 14.0
		if overlay.touch_mode:
			room = _header_end(rect) - rect.position.x - 132.0
		if room > 110:
			draw_string(title_f, Vector2(rect.position.x, rect.position.y - 16.0), _title(title_f, room), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, AMBER)
		var testing := overlay.test_teleport_mode
		if overlay.testing_allowed and not overlay.touch_mode:
			var accent := AMBER if testing else CYAN
			draw_rect(test, Color(accent, 0.22 if testing or test.has_point(overlay._hover_screen) else 0.09))
			draw_line(Vector2(test.position.x, test.end.y), test.end, accent, 2.0)
			_text(test.position + Vector2(9, 18), "[T]  ТЕЛЕПОРТ · " + ("ВКЛ" if testing else "ТЕСТ"), accent, 14)

		var chip := _mode_chip_rect(rect)
		var reason := overlay.obstacle()
		var tint := AMBER if overlay.travelling else (PHOSPHOR if reason.is_empty() else CYAN)
		if not overlay.touch_mode:
			draw_rect(chip, Color(tint, 0.18 if chip.has_point(overlay._hover_screen) else 0.09))
			draw_line(Vector2(chip.position.x, chip.end.y), chip.end, tint, 2.0)
			var action := "[F]  ОБЫЧНАЯ КАРТА" if overlay.travelling else "[F]  БЫСТРАЯ ПОЕЗДКА"
			_text(chip.position + Vector2(11, 18), action, tint, 14)

		var zoom_label := "МАСШТАБ %.1f×" % overlay._zoom
		var zw := font.get_string_size(zoom_label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x
		_text(Vector2(_header_end(rect) - zw, rect.position.y - 16.0), zoom_label, PHOSPHOR, 14)

		# Draw clipped sub-region of the pre-baked static map texture (1 draw call!).
		if overlay._baked_tex != null:
			var tl := _world_to_screen(overlay.world.terrain_x_min, overlay.world.terrain_z_min, rect)
			var br := _world_to_screen(overlay.world.terrain_x_max, overlay.world.terrain_z_max, rect)
			var full_size := br - tl
			var u0 := clampf((rect.position.x - tl.x) / maxf(1.0, full_size.x), 0.0, 1.0)
			var v0 := clampf((rect.position.y - tl.y) / maxf(1.0, full_size.y), 0.0, 1.0)
			var u1 := clampf((rect.end.x - tl.x) / maxf(1.0, full_size.x), 0.0, 1.0)
			var v1 := clampf((rect.end.y - tl.y) / maxf(1.0, full_size.y), 0.0, 1.0)
			var src := Rect2(u0 * MAP_RES, v0 * MAP_RES, maxf(1.0, (u1 - u0) * MAP_RES), maxf(1.0, (v1 - v0) * MAP_RES))
			var dst_x0 := maxf(rect.position.x, tl.x)
			var dst_y0 := maxf(rect.position.y, tl.y)
			var dst_x1 := minf(rect.end.x, br.x)
			var dst_y1 := minf(rect.end.y, br.y)
			if dst_x1 > dst_x0 and dst_y1 > dst_y0:
				var texture := overlay._baked_tex if overlay.layers.enabled("hazards") else overlay._plain
				draw_texture_rect_region(texture, Rect2(dst_x0, dst_y0, dst_x1 - dst_x0, dst_y1 - dst_y0), src)

		var origin := _world_to_screen(0.0, 0.0, rect)
		var scale_xy := rect.size * overlay._zoom / Vector2(
			overlay.world.terrain_x_max - overlay.world.terrain_x_min,
			overlay.world.terrain_z_max - overlay.world.terrain_z_min
		).max(Vector2.ONE)
		if overlay.travelling:
			overlay._draw_perimeter(self, rect, origin, scale_xy)
			_destinations(rect)
			_footer(rect, "Выберите населённый пункт на карте или в списке", AMBER)
			return
		overlay.draw_routes(self, rect, origin, scale_xy)

		# Dynamic POIs.
		for pid in POI_LABELS:
			if not overlay.world.pois.has(pid):
				continue
			var pos: Vector3 = overlay.world.poi_position(pid)
			var sp := _world_to_screen(pos.x, pos.z, rect)
			if not rect.has_point(sp):
				continue
			var col: Color = POI_LABELS[pid][1]
			var group: String = {AMBER: "fuel", PHOSPHOR: "garages", DANGER: "posts"}.get(col, "places")
			if not overlay.layers.enabled(group):
				continue
			var label: String = POI_LABELS[pid][0]
			draw_circle(sp, 4.5, col)
			draw_arc(sp, 7.5, 0.0, TAU, 16, col, 1.5)
			_caption(sp, label, col, 3 if col == AMBER else 2, true, pid in TOWNS.values())

		for title: String in overlay.starts:
			if not overlay.layers.enabled("races"):
				break
			var start: Vector3 = overlay.starts[title]
			var flag := _world_to_screen(start.x, start.z, rect)
			if rect.has_point(flag):
				if overlay.fresh.has(title):
					var pulse := fmod(Time.get_ticks_msec() / 1550.0, 1.0)
					draw_arc(flag, 9.0 + 12.0 * pulse, 0, TAU, 30, Color(AMBER, 1.0 - pulse), 2.5, true)
				_legend.flag(self, flag, AMBER)
				_caption(flag, title, AMBER, 2)
		var mega := _world_to_screen(2250.0, 5200.0, rect)
		if overlay.layers.enabled("places") and rect.has_point(mega):
			_caption(mega, "МЕГАПОЛИС · ЗАКРЫТ", Color(1.0, 0.62, 0.22), 4, false)

		# Live rovers & AI traffic.
		for rover in overlay.world.get_rover_agents() if overlay.layers.enabled("traffic") else []:
			var rpos: Vector3 = rover.get_parent().global_position
			if not rover.is_stuck and (overlay.truck == null or overlay.truck.global_position.distance_squared_to(rpos) > 90000):
				continue
			var sp := _world_to_screen(rpos.x, rpos.z, rect)
			if rect.has_point(sp):
				draw_circle(sp, 3.0 if rover.is_stuck else 2.0, Color.ORANGE if rover.is_stuck else ROVER_COLOR)
		if overlay.traffic != null and overlay.layers.enabled("traffic"):
			for tpos: Vector3 in overlay.traffic.get_vehicle_positions():
				var sp := _world_to_screen(tpos.x, tpos.z, rect)
				if rect.has_point(sp):
					draw_circle(sp, 2.5, TRAFFIC_COLOR)
		if overlay.rivals != null and overlay.layers.enabled("drivers"):
			for m: Dictionary in overlay.rivals.get_rival_markers():
				var pos: Vector3 = m.pos
				var sp := _world_to_screen(pos.x, pos.z, rect)
				if not rect.has_point(sp):
					continue
				var col: Color = m.color
				draw_circle(sp, 4.5, col)
				if bool(m.is_sos):
					draw_arc(sp, 10.0, 0.0, TAU, 20, DANGER, 2.2)
					_caption(sp, "SOS · %s" % String(m.driver), DANGER, 1)
				elif not String(m.destination).is_empty():
					_caption(sp, "%s → %s" % [String(m.driver).get_slice(" ", 1), m.destination], col, 3)
		if overlay.hell_shortcut != null and overlay.layers.enabled("places"):
			var hs := overlay.hell_shortcut.get_center_position()
			if hs != Vector3.ZERO:
				var sp := _world_to_screen(hs.x, hs.z, rect)
				if rect.has_point(sp):
					draw_circle(sp, 4.0, HELL_COLOR)
					_caption(sp, "ФИЛИАЛ АДА", HELL_COLOR, 3)

		if overlay.has_target:
			var goal := _world_to_screen(overlay.target_pos.x, overlay.target_pos.z, rect)
			if rect.has_point(goal):
				var pulse := 11.0 + 2.0 * sin(Time.get_ticks_msec() * 0.005)
				draw_circle(goal, 5.0, PHOSPHOR)
				draw_arc(goal, pulse, 0.0, TAU, 32, PHOSPHOR, 2.0, true)
				var caption := "ЦЕЛЬ · %.1f км" % overlay.target_km()
				_caption(goal, caption, PHOSPHOR, 0)

		# Custom waypoint.
		if overlay.has_waypoint:
			var wp_s := _world_to_screen(overlay.waypoint_pos.x, overlay.waypoint_pos.z, rect)
			if rect.has_point(wp_s):
				draw_arc(wp_s, 9.0, 0.0, TAU, 24, CYAN, 2.0)
				draw_line(wp_s - Vector2(12.0, 0.0), wp_s + Vector2(12.0, 0.0), CYAN, 1.5)
				draw_line(wp_s - Vector2(0.0, 12.0), wp_s + Vector2(0.0, 12.0), CYAN, 1.5)
				_caption(wp_s, "МЕТКА · %.1f км" % overlay.selected_km(), CYAN, 0)

		# Live player arrow & coupled trailer.
		if overlay.truck != null:
			if overlay.trailer != null and overlay.trailer.is_coupled:
				var tp := _world_to_screen(overlay.trailer.global_position.x, overlay.trailer.global_position.z, rect)
				if rect.has_point(tp):
					draw_circle(tp, 4.0, Color(0.8, 0.85, 0.9))
			var pp := _world_to_screen(overlay.truck.global_position.x, overlay.truck.global_position.z, rect)
			if rect.has_point(pp):
				var heading := overlay.truck.global_rotation.y
				var fwd := Vector2(-sin(heading), -cos(heading)).normalized()
				var side := Vector2(-fwd.y, fwd.x)
				var tip := pp + fwd * 12.0
				var left := pp - fwd * 8.0 + side * 7.0
				var right := pp - fwd * 8.0 - side * 7.0
				draw_colored_polygon(PackedVector2Array([tip, left, right]), PHOSPHOR)
				draw_polyline(PackedVector2Array([tip, left, right, tip]), Color.BLACK, 1.5)

		if rect.has_point(overlay._hover_screen):
			var hs := overlay._hover_screen
			var hcol := AMBER if testing else CYAN
			draw_arc(hs, 10.0, 0.0, TAU, 24, Color(hcol, 0.85), 1.6, true)
			draw_line(hs - Vector2(15.0, 0.0), hs - Vector2(4.0, 0.0), Color(hcol, 0.85), 1.4)
			draw_line(hs + Vector2(4.0, 0.0), hs + Vector2(15.0, 0.0), Color(hcol, 0.85), 1.4)
			draw_line(hs - Vector2(0.0, 15.0), hs - Vector2(0.0, 4.0), Color(hcol, 0.85), 1.4)
			draw_line(hs + Vector2(0.0, 4.0), hs + Vector2(0.0, 15.0), Color(hcol, 0.85), 1.4)
			var hw := _screen_to_world(hs, rect)
			var htag := ("ТЕЛЕПОРТ · %d, %d м" if testing else "МЕТКА · %d, %d м") % [int(round(hw.x)), int(round(hw.z))]
			if testing or overlay.layers.caption(5, false, overlay._zoom, false):
				_caption(hs, htag, hcol.lightened(0.25), 5)

		_draw_captions(rect)
		if not overlay._warning.is_empty():
			_footer(rect, overlay._warning, AMBER)
		elif overlay.touch_mode:
			_footer(rect, reason if not overlay.travelling else "Выберите пункт назначения", PHOSPHOR)
		elif testing:
			_footer(rect, "ТЕСТ · ЛКМ — телепорт · Shift + ЛКМ — метка · T — выключить", AMBER)
		else:
			_footer(rect, "ЛКМ — метка · 0 — автопилот · " + ("F — быстрая поездка" if reason.is_empty() else reason), PHOSPHOR)

	func _town(cursor: Vector2) -> String:
		for box: Rect2 in _towns:
			if box.has_point(cursor):
				return _towns[box]
		return ""

	func _destinations(rect: Rect2) -> void:
		_towns.clear()
		var list := _legend_rect(rect)
		var beside := list.position.x >= rect.end.x
		var columns := 1 if beside else maxi(1, floori(list.size.x / 174.0))
		var height := 45 if beside else 23
		var width := list.size.x / columns
		var points := {}
		var index := 0
		if beside:
			_text(list.position + Vector2(0, 15), "КУДА ЕДЕМ?", AMBER, 16)
			list.position.y += 32
		for town: String in TOWNS:
			var hub := overlay.world.poi_position(TOWNS[town])
			var spot := _world_to_screen(hub.x, hub.z, rect)
			if rect.has_point(spot):
				points[town] = spot
				_markers.append(Rect2(spot - Vector2.ONE * 12, Vector2.ONE * 24))
				_towns[_markers[-1]] = town
			var offset := Vector2(index % columns * width, floori(float(index) / columns) * height)
			_towns[Rect2(list.position + offset, Vector2(width - 3, height - 3))] = town
			index += 1
		var labels := Labels.new(rect, _markers)
		for town: String in points:
			_towns[labels.place(points[town], font.get_string_size(town, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 12)] = town
		var selected := _town(overlay._hover_screen)
		for box: Rect2 in _towns:
			var town := _towns[box]
			var active := selected == town
			var color := AMBER if active else PHOSPHOR
			if box in _markers:
				draw_circle(box.get_center(), 11, Color("091b16"))
				draw_circle(box.get_center(), 5, color)
				draw_arc(box.get_center(), 10, 0, TAU, 28, color, 2, true)
			elif rect.has_point(box.get_center()):
				draw_rect(box, Color("081713f0"))
				_text(box.position + Vector2(6, 13), town, color, 13)
			else:
				draw_rect(box, Color(color, 0.2 if active else 0.07))
				draw_rect(Rect2(box.position, Vector2(3, box.size.y)), color)
				_text(box.position + Vector2(12, box.size.y * 0.5 + 5), town, color if active else CYAN, 16 if beside else 13)
		if overlay.truck != null:
			var at := overlay.truck.global_position
			var here := _world_to_screen(at.x, at.z, rect)
			if rect.has_point(here):
				draw_arc(here, 14, 0, TAU, 32, CYAN, 1.5, true)

	func _footer(rect: Rect2, routes: String, color: Color) -> void:
		draw_line(Vector2(rect.position.x, rect.end.y + 2.0), rect.end + Vector2(0, 2), Color(PHOSPHOR, 0.42), 1.2)
		var footer_y := rect.end.y + 22.0
		var rw := font.get_string_size(routes, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x
		_text(Vector2(rect.get_center().x - rw * 0.5, footer_y), routes, color, 13)
		var keys := "ПКМ — двигать · Колесо — масштаб · Tab / Esc — закрыть" if overlay.travelling else "ПКМ — убрать метку и двигать · Колесо — масштаб · Tab / Esc — закрыть"
		if overlay.touch_mode:
			keys = "Смахните, чтобы сдвинуть карту" if overlay.travelling else ("Коснитесь карты для телепорта" if overlay.test_teleport_mode else "Коснитесь карты, чтобы поставить метку · Смахните для сдвига")
		var lw := font.get_string_size(keys, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x
		_text(Vector2(rect.get_center().x - lw * 0.5, footer_y + 18.0), keys, Color(0.82, 0.86, 0.90), 13)
		draw_string(font, Vector2(rect.position.x, footer_y + 37.0), "© OpenStreetMap contributors · openstreetmap.org/copyright", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, PHOSPHOR)

	func _caption(spot: Vector2, text: String, color: Color, rank: int, marked: bool = true, town := false) -> void:
		var hover := spot.distance_squared_to(overlay._hover_screen) <= 14.0 * 14.0
		if rank == 5 or overlay.layers.caption(rank, hover, overlay._zoom, town):
			_captions.append({"spot": spot, "text": text, "color": color, "rank": rank})
		if marked:
			_markers.append(Rect2(spot - Vector2(8.0, 8.0), Vector2(16.0, 16.0)))

	func _draw_captions(rect: Rect2) -> void:
		var labels := Labels.new(rect, _markers)
		for rank in 6:
			for caption: Dictionary in _captions:
				if caption.rank == rank:
					var box := labels.place(caption.spot, font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x + 8.0)
					var near: Vector2 = caption.spot.clamp(box.position, box.end)
					if near.distance_to(caption.spot) > 16.0:
						draw_line(caption.spot, near, Color(caption.color, 0.6), 1.0, true)
					draw_rect(box, Color(0.02, 0.03, 0.025, 0.78))
					draw_string(font, box.position + Vector2(4.0, 12.0), caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, caption.color)

	func _text(pos: Vector2, text: String, color: Color, font_size: int) -> void:
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _ready() -> void:
	layer = 10
	visible = false
	_view = MapView.new()
	_view.overlay = self
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_view)
	if touch_mode:
		layers.finger = true
		_bar = HBoxContainer.new()
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_theme_constant_override("separation", 8)
		_view.add_child(_bar)
		_bar.add_child(Touch.button("−", _view.zoom.bind(1.0 / 1.22)))
		_bar.add_child(Touch.button("+", _view.zoom.bind(1.22)))
		_bar.add_child(Touch.button("Убрать метку", clear_waypoint))
		_bar.add_child(Touch.button("Автопилот", autopilot_requested.emit))
		_travel_key = Touch.button("Быстрая поездка", toggle_travel)
		_bar.add_child(_travel_key)
		_test_key = Touch.button("Телепорт", toggle_test)
		_bar.add_child(_test_key)
		_bar.add_child(Touch.button("Закрыть", set_open.bind(false)))
		_bar.minimum_size_changed.connect(_toolbar)
		_view.resized.connect(_toolbar)
		_toolbar()
	_bake_static_map()


func _toolbar() -> void:
	var area := Touch.safe(get_window())
	var width := _bar.get_combined_minimum_size().x
	_bar.position = Vector2(area.get_center().x - width * 0.5, area.position.y + 8)
	_bar.size.x = width


func _bake_static_map() -> void:
	if world == null or world.heights.is_empty():
		return
	var n := world.terrain_grid_size
	var base_img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var max_h := 1.0
	for h in world.heights:
		if h > max_h:
			max_h = h
	for row in n:
		for col in n:
			var h := world.heights[row * n + col]
			var color: Color
			if h <= 0.05:
				color = Color(0.06, 0.12, 0.21)
			else:
				var near_water := (row > 0 and world.heights[(row - 1) * n + col] <= 0.05) or \
					(row + 1 < n and world.heights[(row + 1) * n + col] <= 0.05) or \
					(col > 0 and world.heights[row * n + col - 1] <= 0.05) or \
					(col + 1 < n and world.heights[row * n + col + 1] <= 0.05)
				if near_water:
					color = Color(0.36, 0.49, 0.62)
				else:
					var t := clampf(h / max_h, 0.0, 1.0)
					color = Color(0.10, 0.16, 0.15).lerp(Color(0.24, 0.34, 0.29), t)
					var deep := world.open_field(lerpf(world.terrain_x_min, world.terrain_x_max, col / float(n - 1)), lerpf(world.terrain_z_min, world.terrain_z_max, row / float(n - 1)))
					color = color.lerp(DEEP_COLOR, 0.5 * smoothstep(0.35, 0.75, deep))
			base_img.set_pixel(col, row, color)
	base_img.resize(MAP_RES, MAP_RES, Image.INTERPOLATE_BILINEAR)

	var x_min := world.terrain_x_min
	var z_min := world.terrain_z_min
	var x_span := maxf(1.0, world.terrain_x_max - x_min)
	var z_span := maxf(1.0, world.terrain_z_max - z_min)

	# Subtle 1000 m grid lines baked into static image.
	var grid_col := Color(0.22, 0.32, 0.42)
	var gx := ceilf(x_min / 1000.0) * 1000.0
	while gx < world.terrain_x_max:
		var px := clampi(int((gx - x_min) / x_span * float(MAP_RES - 1)), 0, MAP_RES - 1)
		for py in range(0, MAP_RES, 2):
			base_img.set_pixel(px, py, base_img.get_pixel(px, py).lerp(grid_col, 0.35))
		gx += 1000.0
	var gz := ceilf(z_min / 1000.0) * 1000.0
	while gz < world.terrain_z_max:
		var py := clampi(int((gz - z_min) / z_span * float(MAP_RES - 1)), 0, MAP_RES - 1)
		for px in range(0, MAP_RES, 2):
			base_img.set_pixel(px, py, base_img.get_pixel(px, py).lerp(grid_col, 0.35))
		gz += 1000.0

	# Bake buildings.
	var b_col := HOUSE_COLOR
	for b: Dictionary in world.get_map_buildings():
		var px := int((float(b.get("x", 0.0)) - x_min) / x_span * float(MAP_RES - 1))
		var py := int((float(b.get("z", 0.0)) - z_min) / z_span * float(MAP_RES - 1))
		_draw_dot(base_img, px, py, 1, b_col)

	# Bake all 3,505 roads once (trails first, then secondary, highway, dam, ZSD on top).
	for pass_kind in ["forest_trail", "secondary", "highway", "dam", "zsd"]:
		var col := TRAIL_COLOR
		var thick := 0
		if pass_kind == "secondary":
			col = LOCAL_COLOR
		elif pass_kind == "highway":
			col = AMBER
			thick = 1
		elif pass_kind == "dam":
			col = DAM_COLOR
			thick = 1
		elif pass_kind == "zsd":
			col = ZSD_COLOR
			thick = 1
		for road_data: Dictionary in world.get_map_roads():
			if String(road_data.get("kind", "secondary")) != pass_kind:
				continue
			var pts: Array = road_data.get("pts", [])
			for i in range(pts.size() - 1):
				var x0 := int((float(pts[i][0]) - x_min) / x_span * float(MAP_RES - 1))
				var y0 := int((float(pts[i][2]) - z_min) / z_span * float(MAP_RES - 1))
				var x1 := int((float(pts[i + 1][0]) - x_min) / x_span * float(MAP_RES - 1))
				var y1 := int((float(pts[i + 1][2]) - z_min) / z_span * float(MAP_RES - 1))
				_draw_line_px(base_img, x0, y0, x1, y1, col, thick)

	_plain = ImageTexture.create_from_image(base_img)
	for c: Vector3 in world.snowdrift_centers:
		_draw_dot(base_img, int((c.x - x_min) / x_span * float(MAP_RES - 1)), int((c.z - z_min) / z_span * float(MAP_RES - 1)), 3, DRIFT_COLOR)
	for c: Vector3 in world.thin_ice_centers:
		_draw_dot(base_img, int((c.x - x_min) / x_span * float(MAP_RES - 1)), int((c.z - z_min) / z_span * float(MAP_RES - 1)), 3, THIN_ICE_COLOR)
	_baked_tex = ImageTexture.create_from_image(base_img)


func _draw_dot(img: Image, cx: int, cy: int, r: int, col: Color) -> void:
	for dy in range(-r, r + 1):
		var py := cy + dy
		if py < 0 or py >= MAP_RES:
			continue
		for dx in range(-r, r + 1):
			var px := cx + dx
			if px < 0 or px >= MAP_RES:
				continue
			if dx * dx + dy * dy <= r * r:
				img.set_pixel(px, py, col)


func _draw_line_px(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color, thick: int) -> void:
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var x := x0
	var y := y0
	while true:
		if x >= 0 and x < MAP_RES and y >= 0 and y < MAP_RES:
			img.set_pixel(x, y, col)
			if thick > 0 and x + 1 < MAP_RES:
				img.set_pixel(x + 1, y, col)
			if thick > 0 and y + 1 < MAP_RES:
				img.set_pixel(x, y + 1, col)
		if x == x1 and y == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy


func has_baked_texture() -> bool:
	return _baked_tex != null


func toggle() -> bool:
	set_open(not visible)
	return visible


func set_open(open: bool) -> void:
	travelling = false
	_warning = ""
	_dragging = false
	visible = open
	if open and _baked_tex == null:
		_bake_static_map()
	if _view != null and open:
		_view.queue_redraw()
	if _view != null:
		_view._finger = -1


func is_open() -> bool:
	return visible


func get_baked_texture() -> ImageTexture:
	return _baked_tex


func set_target_route(active: bool, pos: Vector3, route: PackedVector2Array, label: String = "") -> void:
	has_target = active
	target_pos = pos if active else Vector3.ZERO
	target_route = route if active else PackedVector2Array()
	target_label = label if active else ""
	if _view != null:
		_view.queue_redraw()


func set_selected_route(route: PackedVector2Array) -> void:
	selected_route = route
	if _view != null:
		_view.queue_redraw()


func target_km() -> float:
	return Planner.route_length_m(target_route) / 1000.0


func selected_km() -> float:
	return Planner.route_length_m(selected_route) / 1000.0


# Both views project XZ using their own screen origin and pixels per metre.
func draw_routes(canvas: CanvasItem, rect: Rect2, origin: Vector2, scale_xy: Vector2, minimap := false) -> void:
	_draw_perimeter(canvas, rect, origin, scale_xy)
	if has_target:
		_draw_route(canvas, rect, origin, scale_xy, target_route, PHOSPHOR, 3.2, 5.4, minimap)
	if has_waypoint:
		_draw_route(canvas, rect, origin, scale_xy, selected_route, CYAN, 2.8, 4.6)


func _draw_perimeter(canvas: CanvasItem, rect: Rect2, origin: Vector2, scale_xy: Vector2) -> void:
	if world == null:
		return
	var wall := PackedVector2Array()
	for i in range(1, world.city.LINE.size()):
		_clip_segment(origin + world.city.LINE[i - 1] * scale_xy, origin + world.city.LINE[i] * scale_xy, rect, wall)
	if not wall.is_empty():
		canvas.draw_multiline(wall, DANGER, 2.4, true)


func _draw_route(canvas: CanvasItem, rect: Rect2, origin: Vector2, scale_xy: Vector2,
		route: PackedVector2Array, color: Color, width: float, outline: float, dashed := false) -> void:
	if route.size() < 2:
		return
	var segments := PackedVector2Array()
	var bounds := rect.grow(-outline * 0.5 - 2.0)
	var a := origin + route[0] * scale_xy
	for i in range(1, route.size()):
		var b := origin + route[i] * scale_xy
		_clip_segment(a, b, bounds, segments)
		a = b
	if dashed:
		segments = dashes(segments)
	if not segments.is_empty():
		canvas.draw_multiline(segments, Color(color, 0.23), outline + 2.0, true)
		canvas.draw_multiline(segments, Color(0.01, 0.03, 0.05, 0.9), outline, true)
		canvas.draw_multiline(segments, color, width, true)


static func dashes(segments: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	var phase := 0.0
	for i in range(0, segments.size(), 2):
		var a := segments[i]
		var b := segments[i + 1]
		var length := a.distance_to(b)
		var direction := a.direction_to(b)
		var start := -phase
		while start < length:
			if start + 10.0 > 0.0:
				result.append(a + direction * maxf(start, 0.0))
				result.append(a + direction * minf(start + 10.0, length))
			start += 16.0
		phase = fposmod(phase + length, 16.0)
	return result


# Liang-Barsky in slab form. Keep independent pairs so re-entry never
# creates a false line along the frame or across the visible map.
static func _clip_segment(a: Vector2, b: Vector2, bounds: Rect2, out: PackedVector2Array) -> void:
	var delta := b - a
	var enter := 0.0
	var leave := 1.0
	for axis in 2:
		if delta[axis] == 0.0:
			if a[axis] < bounds.position[axis] or a[axis] > bounds.end[axis]:
				return
			continue
		var t0 := (bounds.position[axis] - a[axis]) / delta[axis]
		var t1 := (bounds.end[axis] - a[axis]) / delta[axis]
		enter = maxf(enter, minf(t0, t1))
		leave = minf(leave, maxf(t0, t1))
		if enter >= leave:
			return
	if a != b:
		out.append(a + delta * enter)
		out.append(a + delta * leave)


func _unhandled_input(event: InputEvent) -> void:
	if shortcut(event):
		get_viewport().set_input_as_handled()


func shortcut(event: InputEvent) -> bool:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return false
	match event.physical_keycode if event.physical_keycode else event.keycode:
		KEY_F:
			toggle_travel()
		KEY_T:
			if not testing_allowed:
				return false
			toggle_test()
		_:
			return false
	return true


func toggle_test() -> void:
	if not testing_allowed:
		return
	travelling = false
	test_teleport_mode = not test_teleport_mode
	_warning = ""
	_view.queue_redraw()


func reject(reason: String) -> void:
	_warning = reason
	_view.queue_redraw()


func obstacle() -> String:
	return restriction.call() if restriction.is_valid() else "Для быстрой поездки нужен автопилот"


func toggle_travel() -> void:
	test_teleport_mode = false
	_warning = obstacle()
	travelling = not travelling and _warning.is_empty()
	_view.queue_redraw()


func set_waypoint(pos: Vector3) -> void:
	if world and not world.interior.has_point(Vector2(pos.x, pos.z)):
		return
	_warning = ""
	selected_route = PackedVector2Array()
	has_waypoint = true
	waypoint_pos = pos
	waypoint_changed.emit(true, pos)


func clear_waypoint() -> void:
	selected_route = PackedVector2Array()
	has_waypoint = false
	waypoint_pos = Vector3.ZERO
	waypoint_changed.emit(false, Vector3.ZERO)


func _process(delta: float) -> void:
	if visible and touch_mode:
		_test_key.visible = testing_allowed
		_test_key.text = "Телепорт вкл" if test_teleport_mode else "Телепорт"
		_travel_key.text = "Обычная карта" if travelling else "Быстрая поездка"
	if not visible or _view == null:
		return
	_redraw_accum += delta
	if _redraw_accum >= 0.08:
		_redraw_accum = 0.0
		if travelling and not obstacle().is_empty():
			travelling = false
		_view.queue_redraw()
